import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_nsd/flutter_nsd.dart';
import 'package:network_info_plus/network_info_plus.dart';
import 'package:connectivity_plus/connectivity_plus.dart'; 

import '../../shared/models/remote_player.dart';

class DiscoveryService {
  final FlutterNsd _flutterNsd = FlutterNsd();
  final _networkInfo = NetworkInfo();
  final Connectivity _connectivity = Connectivity();

  bool _started = false;

  StreamSubscription? _nsdSubscription;
  StreamSubscription? _connectivitySubscription;

  final Map<String, RemotePlayer> _players = {};

  final _added = StreamController<RemotePlayer>.broadcast();
  final _removed = StreamController<RemotePlayer>.broadcast();
  final _updated = StreamController<RemotePlayer>.broadcast();

  final _isWifiConnected = StreamController<bool>.broadcast();
  Stream<bool> get onWifiStateChanged => _isWifiConnected.stream;

  Stream<RemotePlayer> get onAdded => _added.stream;
  Stream<RemotePlayer> get onRemoved => _removed.stream;
  Stream<RemotePlayer> get onUpdated => _updated.stream;

  List<RemotePlayer> get currentPlayers => _players.values.toList();

  Future<void> init() async {
    // Listen for cellular/wifi shifts
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen((List<ConnectivityResult> results) async {
      final hasWifi = results.contains(ConnectivityResult.wifi);
      _isWifiConnected.add(hasWifi);

      if (hasWifi) {
        debugPrint('[NSD] Network Strategy: WiFi detected. (Re)starting NSD...');
        await restart();
      } else {
        debugPrint('[NSD] Network Strategy: WiFi lost. Shutting down NSD...');
        await _clearAndStopNsdOnly();
      }
    });
  }

  Future<void> start() async {
    if (_started) return;
    _started = true;

    _nsdSubscription = _flutterNsd.stream.listen(
      _handleNsdEvent,
      onError: (e) => debugPrint('[NSD] Plugin stream error: ${e.toString()}'),
    );

    try {
      await _flutterNsd.discoverServices('_pulseplayer._tcp.');
    } catch (e) {
      debugPrint('[NSD] Failed to call discoverServices: ${e.toString()}');
    }
  }

  Future<void> stop() async {
    if (!_started) return;

    await _connectivitySubscription?.cancel(); 
    await _clearAndStopNsdOnly();

    await _nsdSubscription?.cancel();
    await _flutterNsd.stopDiscovery();

    _players.clear();
    _started = false;
  }

  Future<void> _clearAndStopNsdOnly() async {
    if (!_started) return;
    
    await _nsdSubscription?.cancel();
    try {
      await _flutterNsd.stopDiscovery();
    } catch (e) {
      debugPrint('[NSD] Error during stopDiscovery: ${e.toString()}');
    }
    
    // Clear out cache instantly since old IPs are unreachable
    final playersToClean = List<RemotePlayer>.from(_players.values);
    _players.clear();
    for (final player in playersToClean) {
      _removed.add(player);
    }
    
    _started = false;
  }

  Future<void> restart() async {
    await _clearAndStopNsdOnly();
    // Allow standard hardware socket settling delays
    await Future.delayed(const Duration(milliseconds: 500));
    await start();
  }

  void _handleNsdEvent(NsdServiceInfo service) async {
    final name = service.name ?? 'Pulse Player';
    //final username = service.username;

    // service.dump();
    
    if (service.hostname == '__LOST__') {
      _removePlayer(name);
      return;
    }


    // 1. Gather all potential host IP configurations reported by the plugin
    final candidates = <String>[];
    if (service.hostname != null) candidates.add(service.hostname!);
    if (service.hostAddresses != null) {
      candidates.addAll(service.hostAddresses!.where((addr) => addr.isNotEmpty));
    }

    // 2. Fetch the phone's active local Wi-Fi IP address
    String? phoneIp;
    try {
      phoneIp = await _networkInfo.getWifiIP(); // e.g., "192.168.8.42"
    } catch (_) {}

    // 3. Match subnets or fallback safely
    String chosenHost = '0.0.0.0';

    if (phoneIp != null && phoneIp.contains('.')) {
      // Extract the network prefix (e.g., "192.168.8.")
      final phoneOctets = phoneIp.split('.');
      if (phoneOctets.length == 4) {
        final subnetPrefix = '${phoneOctets[0]}.${phoneOctets[1]}.${phoneOctets[2]}.';

        // Search for a laptop interface that shares the same prefix
        for (final candidate in candidates) {
          if (candidate.startsWith(subnetPrefix)) {
            chosenHost = candidate; // Exact match found (e.g., 192.168.8.69)
            break;
          }
        }
      }
    }

    // Fallback: If no subnet match is found, filter out IPv6/Hostnames and grab the first private IPv4
    if (chosenHost == '0.0.0.0') {
      final ipv4Regex = RegExp(r'^(?:192\.168\.|10\.|172\.(?:1[6-9]|2\d|3[0-1]))');
      chosenHost = candidates.firstWhere(
        (c) => ipv4Regex.hasMatch(c) && !c.contains(':'),
        orElse: () => service.hostname ?? '0.0.0.0',
      );
    }

    final port = service.port ?? 4321;
    // final instanceId = 'id_${name}_${chosenHost}_$port'.replaceAll('.', '_');
    final instanceId = name;

    final info = _decodeTxt(service.txt);

    final player = RemotePlayer(
      name: info['hostname'] ?? name,
      host: chosenHost,
      port: port,
      username: info['username'] ?? 'User',
      version: info['version'] ?? '1.0.0',
      instanceId: instanceId,
      lastSeen: DateTime.now(),
    );

    _upsertPlayer(player);
  }

  void _upsertPlayer(RemotePlayer player) {
    final existing = _players[player.instanceId];
    _players[player.instanceId] = player;

    debugPrint('[NSD] add remote: name=${player.name}, host=${player.host}, id=${player.instanceId}');

    if (existing == null) {
      _added.add(player);
    } else if (existing.host != player.host || existing.port != player.port) {
      _updated.add(player);
    }
  }

  void _removePlayer(String instanceId) {

    debugPrint('[NSD] remote remove: $instanceId');

    final removed = _players.remove(instanceId);
    if (removed != null) {
      debugPrint('[NSD] remote removed: $removed.name');

      _removed.add(removed);
    }
  }

  void _removePlayerByName(String name) {

    debugPrint('[NSD] remote removed: $name');

    final toRemove = <String>[];
    _players.forEach((key, player) {
      if (player.name == name) {
        toRemove.add(key);
      }
    });

    for (final key in toRemove) {
      final removed = _players.remove(key);
      if (removed != null) {
        _removed.add(removed);
      }
    }
  }

  Map<String, String> _decodeTxt(Map<String, Uint8List>? txtData) {
    final Map<String, String> data = {};
      
    if (txtData != null) {
      debugPrint('[NSD] decode txt: ${txtData.length}');

      txtData.forEach((String key, dynamic val) {
        if (val == null) {
          data[key] = '';
        } else if (val is String) {
          data[key] = val;
        } else if (val is List<int>) {
          try {
            data[key] = utf8.decode(val);
          } catch (_) {
            data[key] = String.fromCharCodes(val);
          }
        } else {
          data[key] = val.toString();
        }
      });
    }

    debugPrint(data.entries.map((e) => '${e.key}: ${e.value}').join('\n'));

    return data;
  }
}
