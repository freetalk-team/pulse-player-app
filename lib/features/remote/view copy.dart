// lib/features/remote/view.dart
import 'package:flutter/material.dart';

import '../../core/network/discovery_service_referesh.dart';

import 'player_notifier.dart';

import 'models/remote_player.dart';
import 'widgets/players_list.dart';

class RemoteView extends StatefulWidget {
  const RemoteView({super.key});

  @override
  State<RemoteView> createState() => _RemoteViewState();
}

class _RemoteViewState extends State<RemoteView> {
  final DiscoveryService _discoveryService = DiscoveryService();
  late final RemotePlayersNotifier _notifier;

  @override
  void initState() {
    super.initState();
    _notifier = RemotePlayersNotifier(_discoveryService);
    // Fires up native platform discovery engine
    _discoveryService.start();
  }

  @override
  void dispose() {
    _notifier.dispose();
    _discoveryService.stop(); // Safe teardown avoids background network/battery leaks
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Remote Players',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          // Visual status indicator
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: Colors.greenAccent,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                const Text(
                  'LAN SCANNING',
                  style: TextStyle(color: Colors.grey, fontSize: 10, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ],
      ),
      body: ValueListenableBuilder<List<RemotePlayer>>(
        valueListenable: _notifier,
        builder: (context, players, child) {
          if (players.isEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(strokeWidth: 2, color: Colors.blueAccent),
                  SizedBox(height: 16),
                  Text(
                    'Searching for Pulse Player instances...',
                    style: TextStyle(color: Colors.grey),
                  ),
                ],
              ),
            );
          }

          return PlayersList(players: players);
        },
      ),
    );
  }
}
