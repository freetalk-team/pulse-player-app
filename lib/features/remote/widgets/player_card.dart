import 'package:flutter/material.dart';

import '../../../core/network/discovery_service.dart';
import '../../../shared/models/remote_player.dart';

import '../player_view.dart';

class PlayerCard extends StatelessWidget {
  final RemotePlayer player;
  final DiscoveryService discoveryService;

  const PlayerCard({
    super.key, 
    required this.player,
    required this.discoveryService
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      color: const Color(0xFF161616), // Dark slate texture surface
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFF262626), width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          _connectToPlayer(context, player);
        },
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            children: [
              // Device representation avatar box
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: Colors.blueAccent.withAlpha(25),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.computer_rounded,
                  color: Colors.blueAccent,
                  size: 28,
                ),
              ),
              const SizedBox(width: 16),
              
              // Device configuration parameters metadata
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      player.name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'User: ${player.username.isNotEmpty ? player.username : "Unknown"}',
                      style: const TextStyle(color: Colors.grey, fontSize: 13),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${player.host}:${player.port}',
                      style: const TextStyle(
                        color: Colors.grey,
                        fontSize: 11,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ],
                ),
              ),

              // Navigation arrow
              const Icon(
                Icons.chevron_right_rounded,
                color: Colors.grey,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _connectToPlayer(BuildContext context, RemotePlayer player) {
    // Smoothly drives a sliding right-to-left animation sequence
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => PlayerDetailView(player: player, discoveryService: discoveryService),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final tween = Tween(begin: const Offset(1.0, 0.0), end: Offset.zero)
              .chain(CurveTween(curve: Curves.easeOutCubic));
          
          return SlideTransition(
            position: animation.drive(tween),
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 300),
      ),
    );
  }
}
