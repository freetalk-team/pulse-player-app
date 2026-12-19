// lib/core/network/discovery_service.dart
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:nsd/nsd.dart';
import '../../features/remote/models/remote_player.dart';

class DiscoveryService {
  Discovery? _discovery;
  bool _started = false;
  Timer? _cycleTimer; // Android 2.4GHz packet flush timer

  static const _channel = MethodChannel('com.pulseplayer.app/multicast');
  final Map<String, RemotePlayer> _players = {};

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

    if (Platform.isAndroid) {
      try {
        await _channel.invokeMethod('acquireLock');
        await Future.delayed(const Duration(milliseconds: 200));
      } catch (e) {
        print('Native Multicast Lock acquire error: $e');
      }
    }

    // Initialize the primary discovery engine
    await _initializeDiscovery();

    // On restrictive 2.4GHz routers, Android drops background multicast packets.
    // Toggling the discovery engine every 6 seconds forces Android to clear its cache 
    // and process active packets.
    if (Platform.isAndroid) {
      _cycleTimer = Timer.periodic(const Duration(seconds: 6), (timer) async {
        if (!_started) return;
        if (_players.isEmpty) { 
          print('--> 2.4GHz Flush: Re-initializing Android network discovery stack...');
          if (_discovery != null) {
            _discovery!.removeListener(_onDiscoveryUpdated);
            await stopDiscovery(_discovery!);
            _discovery = null;
          }
          await _initializeDiscovery();
        } else {
          // Keep the timer alive but sleep if devices are successfully found
          timer.cancel();
        }
      });
    }
  }

  Future<void> _initializeDiscovery() async {
    try {
      _discovery = await startDiscovery('_pulseplayer._tcp');
      _discovery?.addListener(_onDiscoveryUpdated);
      _onDiscoveryUpdated();
    } catch (e) {
      print('Failed to spin up native discovery engine: $e');
    }
  }

  void _onDiscoveryUpdated() {
    if (_discovery == null) return;

    final nativeServices = _discovery!.services;
    final incomingIds = <String>{};

    for (final service in nativeServices) {
      final Map<String, String> txtData = {};
      
      if (service.txt != null) {
        service.txt!.forEach((String key, dynamic val) {
          if (val == null) {
            txtData[key] = '';
          } else if (val is String) {
            txtData[key] = val;
          } else if (val is List<int>) {
            try {
              txtData[key] = utf8.decode(val);
            } catch (_) {
              txtData[key] = String.fromCharCodes(val);
            }
          } else {
            txtData[key] = val.toString();
          }
        });
      }

      final instanceId = txtData['instanceId'] ?? '';
      if (instanceId.isEmpty) continue; 

      incomingIds.add(instanceId);

      // Extract and format the fallback IP address directly if host name string parsing is delayed
      String resolvedHost = service.host ?? '';
      if (resolvedHost.isEmpty && service.addresses != null && service.addresses!.isNotEmpty) {
        resolvedHost = service.addresses!.first.address;
      }

      final player = RemotePlayer(
        name: service.name ?? 'Pulse Player',
        host: resolvedHost,
        port: service.port ?? 4321,
        username: txtData['username'] ?? 'User',
        version: txtData['version'] ?? '1.0.0',
        instanceId: instanceId,
        lastSeen: DateTime.now(),
      );

      _upsert(player);
    }

    final currentIds = _players.keys.toList();
    for (final id in currentIds) {
      if (!incomingIds.contains(id)) {
        final removedPlayer = _players.remove(id);
        if (removedPlayer != null) {
          _removed?.add(removedPlayer);
        }
      }
    }
  }

  void _upsert(RemotePlayer player) {
    final existing = _players[player.instanceId];
    _players[player.instanceId] = player;

    if (existing == null) {
      _added?.add(player);
    } else if (existing.host != player.host || existing.port != player.port || existing.name != player.name) {
      _updated?.add(player);
    }
  }

  Future<void> stop() async {
    if (!_started) return;
    _cycleTimer?.cancel();

    if (_discovery != null) {
      _discovery!.removeListener(_onDiscoveryUpdated);
      await stopDiscovery(_discovery!);
      _discovery = null;
    }

    if (Platform.isAndroid) {
      try {
        await _channel.invokeMethod('releaseLock');
      } catch (_) {}
    }

    await _added?.close();
    await _removed?.close();
    await _updated?.close();

    _players.clear();
    _started = false;
  }
}
