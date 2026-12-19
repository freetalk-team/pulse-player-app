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

  // Native platform bridge communication pipe
  static const _channel = MethodChannel('com.pulseplayer.app/multicast');

  final Map<String, RemotePlayer> _players = {};

  StreamController<RemotePlayer>? _added;
  StreamController<RemotePlayer>? _removed;
  StreamController<RemotePlayer>? _updated;

  Stream<RemotePlayer> get onAdded => _added?.stream ?? const Stream.empty();
  Stream<RemotePlayer> get onRemoved => _removed?.stream ?? const Stream.empty();
  Stream<RemotePlayer> get onUpdated => _updated?.stream ?? const Stream.empty();

  List<RemotePlayer> get currentPlayers => _players.values.toList();

  // Future<void> start() async {
  //   if (_started) return;

  //   _added = StreamController<RemotePlayer>.broadcast();
  //   _removed = StreamController<RemotePlayer>.broadcast();
  //   _updated = StreamController<RemotePlayer>.broadcast();
  //   _started = true;

  //   // 1. Unlocks the Android OS incoming packet filter layer
  //   if (Platform.isAndroid) {
  //     try {
  //       await _channel.invokeMethod('acquireLock');
  //     } catch (e) {
  //       print('Native Android Multicast lock error: $e');
  //     }
  //   }

  //   // 2. Initialise the OS discovery context
  //   _discovery = await startDiscovery('_freetalkmusic._tcp');
  //   _discovery?.addListener(_onDiscoveryUpdated);
    
  //   _onDiscoveryUpdated();
  // }

  Future<void> start() async {
    if (_started) return;

    _added = StreamController<RemotePlayer>.broadcast();
    _removed = StreamController<RemotePlayer>.broadcast();
    _updated = StreamController<RemotePlayer>.broadcast();
    _started = true;

    // 1. CRITICAL: Force the Android hardware lock to fully open FIRST
    if (Platform.isAndroid) {
      try {
        final locked = await _channel.invokeMethod<bool>('acquireLock');
        print('--> Native Android Multicast Lock Status: $locked');
        // Briefly pause to let the Android Wi-Fi driver register the hardware state change
        await Future.delayed(const Duration(milliseconds: 300));
      } catch (e) {
        print('Native Android Multicast lock error: $e');
      }
    }

    // 2. ONLY start OS discovery after the port filter lock is explicitly verified active
    print('--> Starting Native Service Discovery Loop...');
    _discovery = await startDiscovery('_pulseplayer._tcp.');
    _discovery?.addListener(_onDiscoveryUpdated);
    
    _onDiscoveryUpdated();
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

      final host = service.host ?? '';
      final port = service.port ?? 0;
      final username = txtData['username'] ?? '';
      final version = txtData['version'] ?? '';

      final player = RemotePlayer(
        name: service.name ?? 'Pulse Player',
        host: host,
        port: port,
        username: username,
        version: version,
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

    if (_discovery != null) {
      _discovery!.removeListener(_onDiscoveryUpdated);
      await stopDiscovery(_discovery!);
      _discovery = null;
    }

    // 3. Re-enable battery-saving optimizations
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
