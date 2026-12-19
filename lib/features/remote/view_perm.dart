// lib/features/remote/view.dart
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/network/discovery_service.dart';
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
  bool _isPermissionGranted = true;
  bool _isCheckingPermission = true;

  @override
  void initState() {
    super.initState();
    _notifier = RemotePlayersNotifier(_discoveryService);
    _checkAndRequestPermissions();
  }

  Future<void> _checkAndRequestPermissions() async {
    // Android requires Nearby Devices permission for mDNS/mDNS discovery on newer OS versions
    final status = await Permission.nearbyWifiDevices.request();
    
    if (mounted) {
      setState(() {
        _isPermissionGranted = status.isGranted;
        _isCheckingPermission = false;
      });

      if (status.isGranted) {
        _discoveryService.start();
      }
    }
  }

  @override
  void dispose() {
    _notifier.dispose();
    _discoveryService.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Remote Players', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20)),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isCheckingPermission) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2, color: Colors.blueAccent));
    }

    if (!_isPermissionGranted) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.network_check_rounded, size: 64, color: Colors.amber),
              const SizedBox(height: 16),
              const Text(
                'Local Network Access Required',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
              ),
              const SizedBox(height: 8),
              const Text(
                'Pulse Player needs nearby device communication permission to look up the desktop music player over Wi-Fi.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _checkAndRequestPermissions,
                child: const Text('Grant Permission'),
              ),
            ],
          ),
        ),
      );
    }

    return ValueListenableBuilder<List<RemotePlayer>>(
      valueListenable: _notifier,
      builder: (context, players, child) {
        if (players.isEmpty) {
          return const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircularProgressIndicator(strokeWidth: 2, color: Colors.blueAccent),
                SizedBox(height: 16),
                Text('Scanning local network for Pulse Player...', style: TextStyle(color: Colors.grey)),
              ],
            ),
          );
        }
        return PlayersList(players: players);
      },
    );
  }
}
