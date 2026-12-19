import 'dart:async';

import 'package:multicast_dns/multicast_dns.dart';

import '../../features/remote/models/remote_player.dart';
import 'discovery_service_referesh.dart';

class MdnsDiscoveryService implements DiscoveryService {

  final _controller =
      StreamController<List<RemotePlayer>>.broadcast();

  final MDnsClient _client = MDnsClient();

  Timer? _timer;

  List<RemotePlayer> _players = [];

  @override
  Stream<List<RemotePlayer>> get players =>
      _controller.stream;

  @override
  Future<void> start() async {
    await _client.start();

    await scan();

    _timer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => scan(),
    );
  }

  @override
  Future<void> stop() async {
    _timer?.cancel();

    _client.stop();

    await _controller.close();
  }

  @override
  Future<void> scan() async {
    final discovered = await _performDiscovery();

    if (!_isSameList(_players, discovered)) {
      _players = discovered;

      _controller.add(
        List.unmodifiable(_players),
      );
    }
  }

  Future<List<RemotePlayer>> _performDiscovery() async {

    List<RemotePlayer> players = [];
    
    await for (final ptr
        in _client.lookup<PtrResourceRecord>(
      ResourceRecordQuery.serverPointer(
        '_freetalkmusic._tcp.local',
      ),
    )) {

      RemotePlayer player = await _handlePtr(ptr);

      players.add(player);
    }

    return players;
  }

  Future<RemotePlayer> _handlePtr(PtrResourceRecord ptr) async {

    print('DISCOVERED: ${ptr.domainName}');

    String host = '';
    String username = '';
    String version = '';
    String instanceId = '';
    int port = 4321;

    await for (final srv 
        in _client.lookup<SrvResourceRecord>(
          ResourceRecordQuery.service(
          ptr.domainName,
        ),
    )) {

      port = srv.port;

      await for (final ip in _client.lookup<IPAddressResourceRecord>(ResourceRecordQuery.addressIPv4(srv.target))) 
      {
        host = ip.address.address;
        break;
      }


      await for (final txt in _client.lookup<TxtResourceRecord>(ResourceRecordQuery.text(ptr.domainName))) 
      {
        final data = _parseTxtRecord(txt.text);

        username = data['username'] ?? '';
        version = data['version'] ?? '';
        instanceId = data['instanceId'] ?? '';

        break;
      }
    }

    return RemotePlayer(
          name: ptr.domainName,
          host: host,
          port: port,
          username: username,
          version: version,
          instanceId: instanceId,
          lastSeen: DateTime.now(),
        );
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


  bool _isSameList(
    List<RemotePlayer> a,
    List<RemotePlayer> b,
  ) {
    if (a.length != b.length) {
      return false;
    }

    final idsA = a
        .map((p) => p.instanceId)
        .toSet();

    final idsB = b
        .map((p) => p.instanceId)
        .toSet();

    return idsA.containsAll(idsB);
  }
}
