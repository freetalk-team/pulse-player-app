import 'package:flutter/material.dart';

import '../../../core/network/discovery_service.dart';
import '../../../shared/models/remote_player.dart';

import 'player_card.dart';

class PlayersList extends StatelessWidget {
  final List<RemotePlayer> players;
  final DiscoveryService discoveryService;

  const PlayersList({
    super.key, 
    required this.players,
    required this.discoveryService
  });

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      itemCount: players.length,
      itemBuilder: (context, index) {
        final player = players[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 12.0),
          child: PlayerCard(
            player: player,
            discoveryService: discoveryService,
          ),
        );
      },
    );
  }
}
