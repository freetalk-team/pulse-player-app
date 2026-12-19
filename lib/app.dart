// lib/app.dart or lib/main.dart
import 'package:flutter/material.dart';
import 'features/main_screen.dart';

class PulseApp extends StatelessWidget {
  const PulseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pulse Player',
      themeMode: ThemeMode.dark,
      debugShowCheckedModeBanner: false,
      darkTheme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0A0A0A),
        primaryColor: Colors.blueAccent,
      ),
      home: const MainScreen(),
      // REMOVED: MaterialApp.builder logic is gone
    );
  }
}
