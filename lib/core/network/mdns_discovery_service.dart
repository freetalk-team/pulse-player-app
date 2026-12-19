// lib/core/network/discovery_service.dart
import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:multicast_dns/multicast_dns.dart';
import '../../features/remote/models/remote_player.dart';

class DiscoveryService {
  final MDnsClient _client = MDnsClient();
  bool _started = false;
  Timer? _refreshTimer;

  // Native Kotlin channel for the Android multicast hardware filter lock
  static const _channel = MethodChannel('com.pulseplayer.app/multicast');

  final Map<String, RemotePlayer> _players = {};
  final Map<String, DateTime> _lastSeen = {};

  StreamController<RemotePlayer>? _added;
  StreamController<RemotePlayer>? _removed;
  StreamController<RemotePlayer>? _updated;

  Stream<RemotePlayer> get onAdded => _added?.stream ?? const Stream.empty();
  Stream<RemotePlayer> get onRemoved => _removed?.stream ?? const Stream.empty();
  Stream<RemotePlayer> get onUpdated => _updated?.stream ?? const Stream.empty();

  List<RemotePlayer> get currentPlayers => _players.values.toList();

  Future<void> start() async {
    if (_started) return;

    _added = StreamController<RemotePlayer>.broadcast();
    _removed = StreamController<RemotePlayer>.broadcast();
    _updated = StreamController<RemotePlayer>.broadcast();
    _started = true;

    // 1. Acquire the Android hardware lock to allow multicast packets through
    if (Platform.isAndroid) {
      try {
        await _channel.invokeMethod('acquireLock');
        await Future.delayed(const Duration(milliseconds: 200));
      } catch (e) {
        print('Android Multicast hardware lock error: $e');
      }
    }

    // 2. Start the pure Dart client socket binding
    await _client.start();

    // 3. Trigger an immediate scan on launch
    _pollNetworkCache();

    // 4. Periodically query the network cache to capture active additions/removals
    _refreshTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      _pollNetworkCache();
      _cleanupStalePlayers();
    });
  }

  void _pollNetworkCache() async {
    try {
      // By continuously invoking lookup, multicast_dns updates its internal cache 
      // with fresh packets and yields new events immediately
      await for (final ptr in _client.lookup<PtrResourceRecord>(
        ResourceRecordQuery.serverPointer('_freetalkmusic._tcp.local'),
      )) {
        _resolvePlayerDetails(ptr);
      }
    } catch (_) {
      // Gracefully catch socket drops during network handoffs
    }
  }

  Future<void> _resolvePlayerDetails(PtrResourceRecord ptr) async {
    String host = '';
    int port = 4321;
    String username = '';
    String version = '';
    String instanceId = '';

    try {
      await for (final srv in _client.lookup<SrvResourceRecord>(
        ResourceRecordQuery.service(ptr.domainName),
      )) {
        port = srv.port;

        await for (final ip in _client.lookup<IPAddressResourceRecord>(
          ResourceRecordQuery.addressIPv4(srv.target),
        )) {
          host = ip.address.address;
          break;
        }

        await for (final txt in _client.lookup<TxtResourceRecord>(
          ResourceRecordQuery.text(ptr.domainName),
        )) {
          final data = _parseTxtPayload(txt.text);
          username = data['username'] ?? '';
          version = data['version'] ?? '';
          instanceId = data['instanceId'] ?? '';
          break;
        }
      }

      if (instanceId.isEmpty) return;

      final player = RemotePlayer(
        name: ptr.domainName.replaceAll('._freetalkmusic._tcp.local', ''),
        host: host,
        port: port,
        username: username,
        version: version,
        instanceId: instanceId,
        lastSeen: DateTime.now(),
      );

      _upsertPlayer(player);
    } catch (_) {}
  }

  void _upsertPlayer(RemotePlayer player) {
    final existing = _players[player.instanceId];
    _players[player.instanceId] = player;
    _lastSeen[player.instanceId] = DateTime.now();

    if (existing == null) {
      _added?.add(player);
    } else if (existing.host != player.host || existing.port != player.port) {
      _updated?.add(player);
    }
  }

  void _cleanupStalePlayers() {
    final now = DateTime.now();
    final toRemove = <String>[];

    // If a device fails to respond to cache updates for 12 seconds, mark it offline
    _lastSeen.forEach((id, lastSeenTime) {
      if (now.difference(lastSeenTime).inSeconds > 12) {
        toRemove.add(id);
      }
    });

    for (final id in toRemove) {
      final removedPlayer = _players.remove(id);
      _lastSeen.remove(id);
      if (removedPlayer != null) {
        _removed?.add(removedPlayer);
      }
    }
  }

  Map<String, String> _parseTxtPayload(String txt) {
    final result = <String, String>{};
    if (txt.isEmpty) return result;

    final parts = txt.contains('\n') ? txt.split('\n') : txt.split(RegExp(r'[\x00-\x1F]'));
    for (final part in parts) {
      final clean = part.trim();
      if (clean.isEmpty) continue;
      final idx = clean.indexOf('=');
      if (idx == -1) continue;
      result[clean.substring(0, idx).trim()] = clean.substring(idx + 1).trim();
    }
    return result;
  }

  Future<void> stop() async {
    if (!_started) return;
    _refreshTimer?.cancel();
    _client.stop();

    if (Platform.isAndroid) {
      try {
        await _channel.invokeMethod('releaseLock');
      } catch (_) {}
    }

    await _added?.close();
    await _removed?.close();
    await _updated?.close();
    
    _players.clear();
    _lastSeen.clear();
    _started = false;
  }
}
