import 'package:flutter/material.dart';

import 'package:permission_handler/permission_handler.dart';

import 'home/view.dart';
import 'remote/view.dart';
import 'radio/view.dart';

import 'player/mini_player.dart'; // Import your player widget
import '../shared/widgets/app_bottom_nav.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int index = 0;

  final pages = const [
    HomeView(),
    RadioView(),
    RemoteView(),
  ];

  @override
  void initState() {
    super.initState();
    // [NEW] Trigger background capability verification when main dashboard loads
    // _initBackgroundPermissions();
  }

  Future<void> _initBackgroundPermissions() async {
    // 1. Request Battery Exemption to keep network operations awake
    if (await Permission.ignoreBatteryOptimizations.isDenied) {
      await Permission.ignoreBatteryOptimizations.request();
    }

    // 2. Request System Alert Window (Draw over other apps)
    // This allows foreground audio service transitions while the device is locked
    // if (await Permission.systemAlertWindow.isDenied) {
    //   await Permission.systemAlertWindow.request();
    // }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Column(
        children: [
          // 1. ACTIVE MAIN CONTENT
          Expanded(
            child: IndexedStack(
              index: index,
              children: pages,
            ),
          ),

          // 2. GLOBAL MINI PLAYER (Sits securely ABOVE your custom nav bar)
          const MiniPlayer(),
        ],
      ),

      // 3. APP BOTTOM NAVIGATION BAR
      bottomNavigationBar: AppBottomNav(
        currentIndex: index,
        onTap: (i) => setState(() => index = i),
      ),
    );
  }
}
