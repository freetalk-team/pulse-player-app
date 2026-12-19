import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/network/discovery_service_referesh.dart';
import 'models/remote_player.dart';

class RemotePlayersView extends StatefulWidget {
  final DiscoveryService discovery;

  const RemotePlayersView({
    super.key,
    required this.discovery,
  });

  @override
  State<RemotePlayersView> createState() =>
      _RemotePlayersViewState();
}

class _RemotePlayersViewState
    extends State<RemotePlayersView> {

  final List<RemotePlayer> _players = [];

  StreamSubscription? _addedSub;
  StreamSubscription? _removedSub;

  bool _loading = true;

  @override
  void initState() {
    super.initState();

    _startDiscovery();
  }

  Future<void> _startDiscovery() async {

    _addedSub =
        widget.discovery.onAdded.listen((player) {

      setState(() {

        _loading = false;

        if (_players.any(
          (p) => p.instanceId == player.instanceId,
        )) {
          return;
        }

        _players.add(player);
      });
    });

    _removedSub =
        widget.discovery.onRemoved.listen((player) {

      setState(() {

        _players.removeWhere(
          (p) => p.instanceId == player.instanceId,
        );
      });
    });

    await widget.discovery.start();

    // Stop spinner if scan completed and nothing found.
    Future.delayed(
      const Duration(seconds: 3),
      () {
        if (!mounted) return;

        if (_players.isEmpty) {
          setState(() {
            _loading = false;
          });
        }
      },
    );
  }

  @override
  void dispose() {

    _addedSub?.cancel();
    _removedSub?.cancel();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {

    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (_players.isEmpty) {
      return const Center(
        child: Text('No players found'),
      );
    }

    return ListView.builder(
      itemCount: _players.length,
      itemBuilder: (context, index) {

        final player = _players[index];

        return ListTile(
          title: Text(player.username),
          subtitle: Text(
            '${player.host}:${player.port}',
          ),
          trailing: Text(player.version),

          onTap: () {
            // open RemotePlayerView
          },
        );
      },
    );
  }
}