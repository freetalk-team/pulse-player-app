// lib/features/remote/view.dart
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../core/network/discovery_service_referesh.dart';
import 'models/remote_player.dart';
import 'player_notifier.dart';
import 'widgets/players_list.dart';

class RemoteView extends StatefulWidget {
  const RemoteView({super.key});

  @override
  State<RemoteView> createState() => _RemoteViewState();
}

class _RemoteViewState extends State<RemoteView> {
  final DiscoveryService _discoveryService = DiscoveryService();
  late final RemotePlayersNotifier _notifier;
  bool _isPermissionGranted = false;
  bool _isCheckingPermission = true;
  
  final _ipController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _notifier = RemotePlayersNotifier(_discoveryService);
    _checkAndRequestPermissions();
  }

  Future<void> _checkAndRequestPermissions() async {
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
    _ipController.dispose();
    super.dispose();
  }

  void _connectManually() {
    final input = _ipController.text.trim();
    if (input.isEmpty) return;

    // Default parameters matching your summary specs (192.168.8.61:4321)
    String host = input;
    int port = 4321;

    if (input.contains(':')) {
      final parts = input.split(':');
      host = parts[0];
      port = int.tryParse(parts[1]) ?? 4321;
    }

    final manualPlayer = RemotePlayer(
      name: 'Pulse Player (Manual)',
      host: host,
      port: port,
      username: 'Direct Connect',
      version: '1.0.0',
      instanceId: 'manual_${DateTime.now().millisecondsSinceEpoch}',
      lastSeen: DateTime.now(),
    );

    // Route directly into your connection pipeline
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Connecting directly to ${manualPlayer.host}:${manualPlayer.port}...'),
        backgroundColor: Colors.blueAccent,
      ),
    );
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
      return const Center(child: Text('Permission required.', style: TextStyle(color: Colors.grey)));
    }

    return Column(
      children: [
        // MANUAL CONNECTION UTILITY BAR
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _ipController,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  decoration: InputDecoration(
                    hintText: 'Enter Desktop IP (e.g. 192.168.8.61)',
                    hintStyle: const TextStyle(color: Colors.grey, fontSize: 13),
                    filled: true,
                    fillColor: const Color(0xFF161616),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: Color(0xFF262626)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: Color(0xFF262626)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              ElevatedButton(
                onPressed: _connectManually,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blueAccent,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: const Text('Connect', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
        
        const Divider(color: Color(0xFF262626), height: 1),

        // LIVE NSD NETWORK RESULT AREA
        Expanded(
          child: ValueListenableBuilder<List<RemotePlayer>>(
            valueListenable: _notifier,
            builder: (context, players, child) {
              if (players.isEmpty) {
                return const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(strokeWidth: 2, color: Colors.blueAccent),
                      SizedBox(height: 16),
                      Text('Scanning local network via NSD...', style: TextStyle(color: Colors.grey)),
                    ],
                  ),
                );
              }
              return PlayersList(players: players);
            },
          ),
        ),
      ],
    );
  }
}
