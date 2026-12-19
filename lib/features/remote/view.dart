import 'package:flutter/material.dart';

import '../../core/network/discovery_service.dart';
import '../../shared/models/remote_player.dart';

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

  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();

    _notifier = RemotePlayersNotifier(_discoveryService);
    // Fires up native platform discovery engine instantly on view boot
    //_discoveryService.start();

    _discoveryService.init();
  }

  @override
  void dispose() {
    _notifier.dispose();
    _discoveryService.stop(); 

    super.dispose();
  }

  Future<void> _handleManualRefresh() async {
    if (_isRefreshing) return;

    setState(() {
      _isRefreshing = true;
    });

    // Invoke the clean teardown and boot cycle inside the service layers
    await _discoveryService.restart();

    // Keep active visual rotation feedback engaged for 800ms minimum 
    await Future.delayed(const Duration(milliseconds: 800));

    if (mounted) {
      setState(() {
        _isRefreshing = false;
      });
    }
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
          // Stream monitors real-time hardware Wi-Fi access links
          StreamBuilder<bool>(
            stream: _discoveryService.onWifiStateChanged,
            initialData: true,
            builder: (context, snapshot) {
              final isConnected = snapshot.data ?? false;

              // Only render the manual execution anchor if Wi-Fi hardware lines are up
              if (!isConnected) return const SizedBox.shrink();

              return _isRefreshing
                  ? const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12.0),
                      child: Center(
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.blueAccent,
                          ),
                        ),
                      ),
                    )
                  : IconButton(
                      icon: const Icon(Icons.refresh, color: Colors.blueAccent),
                      tooltip: 'Rescan Network',
                      onPressed: _handleManualRefresh,
                    );
            },
          ),
          Padding(
            padding: const EdgeInsets.only(right: 16.0, left: 4.0),
            child: StreamBuilder<bool>(
              stream: _discoveryService.onWifiStateChanged,
              initialData: true,
              builder: (context, snapshot) {
                final isConnected = snapshot.data ?? false;
                return Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: isConnected ? Colors.blueAccent : Colors.redAccent,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isConnected ? 'LAN SCANNING' : 'WIFI DISCONNECTED',
                      style: TextStyle(
                        color: isConnected ? Colors.grey : Colors.redAccent,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
      body: ValueListenableBuilder<List<RemotePlayer>>(
        valueListenable: _notifier,
        builder: (context, players, child) {
          if (players.isEmpty) {
            return StreamBuilder<bool>(
              stream: _discoveryService.onWifiStateChanged,
              initialData: true,
              builder: (context, snapshot) {
                final isConnected = snapshot.data ?? false;
                if (!isConnected) {
                  return const Center(
                    child: Text(
                      'Please connect to a Wi-Fi network.',
                      style: TextStyle(color: Colors.grey, fontSize: 16),
                    ),
                  );
                }
                return const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(strokeWidth: 2, color: Colors.blueAccent),
                      SizedBox(height: 16),
                      Text(
                        'Searching local network via NSD...',
                        style: TextStyle(color: Colors.grey),
                      ),
                    ],
                  ),
                );
              },
            );
          }

          return PlayersList(players: players, discoveryService: _discoveryService);
        },
      ),
    );
  }
}
