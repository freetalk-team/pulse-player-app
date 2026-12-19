// lib/features/home/main_shell_navigation.dart
import 'package:flutter/material.dart';
import 'home_view.dart';
import '../player/mini_player.dart';

class MainShellNavigation extends StatelessWidget {
  const MainShellNavigation({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: HomeView(), // Root view viewport remains safe
      bottomNavigationBar: SafeArea(
        top: false,
        child: MiniPlayer(), // This is now the ONLY global player instance running
      ),
    );
  }
}
