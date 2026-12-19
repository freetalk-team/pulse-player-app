import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/network/mdns_discovery_service.dart';

import 'models/remote_player.dart';

import 'player_view.dart';
import 'widgets/players_list.dart';

class RemoteView extends StatefulWidget {
  const RemoteView({super.key});

  @override
  State<RemoteView> createState() => _RemoteViewState();
}

class _RemoteViewState extends State<RemoteView> {
  final discovery = MdnsDiscoveryService();

  StreamSubscription<List<RemotePlayer>>? _sub;

  List<RemotePlayer> players = [];

  RemotePlayer? selectedPlayer;

  @override
  void initState() {
    super.initState();

    discovery.start();

    _sub = discovery.players.listen(
      (newPlayers) {
        if (!mounted) return;

        // active remote player disappeared
        if (selectedPlayer != null) {
          final exists = newPlayers.any(
            (p) =>
                p.instanceId ==
                selectedPlayer!.instanceId,
          );

          if (!exists) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Remote player disconnected',
                ),
              ),
            );

            setState(() {
              selectedPlayer = null;
            });

          }
        }

        setState(() {
          players = newPlayers;
        });
      },
    );
  }

  @override
  void dispose() {
    _sub?.cancel();

    discovery.stop();

    super.dispose();
  }

  Future<void> _refresh() async {
    await discovery.scan();
  }

  @override
  Widget build(BuildContext context) {
    if (selectedPlayer != null) {
      return RemotePlayerView(
        player: selectedPlayer!,
        onBack: () async {
          await discovery.scan();

          setState(() {
            selectedPlayer = null;
          });
        },
      );
    }

    return RefreshIndicator(
      onRefresh: _refresh,
      child: PlayersList(
        players: players,
        onSelected: (player) {
          setState(() {
            selectedPlayer = player;
          });
        },
      ),
    );
  }
}