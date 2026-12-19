import 'dart:async';
import 'dart:convert';

import 'package:multicast_dns/multicast_dns.dart';

import '../../features/remote/models/remote_player.dart';

class MdnsService {
  final MDnsClient _client = MDnsClient();

  final _controller =
      StreamController<List<RemotePlayer>>.broadcast();

  final Map<String, RemotePlayer> _players = {};

  Timer? _cleanupTimer;

  bool _running = false;

  Stream<List<RemotePlayer>> get stream =>
      _controller.stream;

  Future<void> start() async {
    if (_running) return;

    _running = true;

    await _client.start();

    _cleanupTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _removeExpiredPlayers(),
    );

    _discover();
  }

  Future<void> stop() async {
    _running = false;

    _client.stop();
    _cleanupTimer?.cancel();

    await _controller.close();
  }

  Future<void> _discover() async {
    await for (final ptr
        in _client.lookup<PtrResourceRecord>(
      ResourceRecordQuery.serverPointer(
        '_freetalkmusic._tcp.local',
      ),
    )) {
      if (!_running) break;

      await _handlePtr(ptr);
    }
  }

  Future<void> _handlePtr(
    PtrResourceRecord ptr,
  ) async {

    print('DISCOVERED: ${ptr.domainName}');

    await for (final srv 
        in _client.lookup<SrvResourceRecord>(
          ResourceRecordQuery.service(
          ptr.domainName,
        ),
    )) {
      String host = '';

      await for (final ip
          in _client.lookup<IPAddressResourceRecord>(
        ResourceRecordQuery.addressIPv4(
          srv.target,
        ),
      )) {
        host = ip.address.address;
        break;
      }

      String username = '';
      String version = '';
      String instanceId = '';

      await for (final txt
          in _client.lookup<TxtResourceRecord>(
        ResourceRecordQuery.text(ptr.domainName),
      )) {
        final data = _parseTxtRecord(txt.text);

        username = data['username'] ?? '';
        version = data['version'] ?? '';
        instanceId = data['instanceId'] ?? '';

        break;
      }

      final existing = _players[instanceId];

      if (existing != null) {
        existing.lastSeen = DateTime.now();
      } else {
        _players[instanceId] = RemotePlayer(
          name: ptr.domainName,
          host: host,
          port: srv.port,
          username: username,
          version: version,
          instanceId: instanceId,
          lastSeen: DateTime.now(),
        );
      }

      _controller.add(
        _players.values.toList(),
      );

      break;
    }
  }

  Map<String, String> _parseTxtRecord(String txt) {
    final result = <String, String>{};

    for (final line in txt.split('\n')) {
      final index = line.indexOf('=');

      if (index == -1) continue;

      final key = line.substring(0, index).trim();
      final value = line.substring(index + 1).trim();

      result[key] = value;
    }

    return result;
  }

  void _removeExpiredPlayers() {
    final now = DateTime.now();

    _players.removeWhere(
      (_, player) =>
          now.difference(player.lastSeen) >
          const Duration(seconds: 15),
    );

    _controller.add(
      _players.values.toList(),
    );
  }
}