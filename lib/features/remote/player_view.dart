import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/network/discovery_service.dart';
import '../../shared/models/remote_player.dart';

import '../library/media_library_view.dart';
import '../player/mini_player.dart'; // Import your player widget


class PlayerDetailView extends StatefulWidget {
  final RemotePlayer player;
  final DiscoveryService discoveryService;

  const PlayerDetailView({
    super.key,
    required this.player,
    required this.discoveryService,
  });

  String get hostName => player.name;
  String get hostAddress => '${player.host}:${player.port}';

  @override
  State<PlayerDetailView> createState() => _PlayerDetailViewState();
}

class _PlayerDetailViewState extends State<PlayerDetailView> {
  StreamSubscription<RemotePlayer>? _removedSubscription;

  @override
  void initState() {
    super.initState();
    
    // Listen to network removals in real time
    _removedSubscription = widget.discoveryService.onRemoved.listen((removedPlayer) {

      debugPrint('Remote player removed: ${removedPlayer.host}, id=${removedPlayer.instanceId}');

      // Check if the player that left matches the current view target's unique instanceId
      if (removedPlayer.instanceId == widget.player.instanceId) {
        _handlePlayerOffline();
      }
    });
  }

  @override
  void dispose() {
    // Always cancel subscriptions to prevent memory leaks when leaving the page
    _removedSubscription?.cancel();
    super.dispose();
  }

  void _handlePlayerOffline() {
    if (!mounted) return;

    // Optional: Alert the user with a temporary overlay banner before closing
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${widget.player.name} went offline.'),
        duration: const Duration(seconds: 2),
        backgroundColor: Colors.redAccent,
      ),
    );

    // Pop the current route immediately to return safely back to the master list
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: const Color(0xFF121212),
        elevation: 0,
        leading: IconButton(
          // icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          icon: const Icon(Icons.chevron_left_rounded, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.hostName, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
            Text(widget.hostAddress, style: const TextStyle(color: Colors.grey, fontSize: 11, fontFamily: 'monospace')),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            
            child: MediaLibraryView(
              source: LibrarySource.remote,
              player: widget.player,
            ),
          ),
          
          // 2. GLOBAL MINI PLAYER (Sits securely ABOVE your custom nav bar)
          SafeArea(
            top: false,
            child: const MiniPlayer(),
          ),
        ],
      ),
     
    );
  }
}
