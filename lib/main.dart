import 'dart:io';

import 'package:flutter/material.dart';

import 'package:nsd/nsd.dart';

import 'package:media_kit/media_kit.dart';
import 'package:window_manager/window_manager.dart';
//import 'package:just_audio_media_kit/just_audio_media_kit.dart';

import 'app.dart';

import 'core/storage.dart';
import 'core/database/local_database.dart';
// import 'core/network/download_notifier.dart';
import 'core/audio/player_notifier.dart';



void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  MediaKit.ensureInitialized();

  // Fix Linux layout sizing budget constraints
  if (Platform.isLinux || Platform.isWindows || Platform.isMacOS) {
    await setupDesktop();
  }

  await Storage.instance.init();
  await Database.instance.init();
  // await DownloadNotifier.instance.init();

  await PlayerNotifier.instance.init();

  // JustAudioMediaKit.ensureInitialized(
  //   linux: true,
  // );

  // Disables the plugin's internal RFC validation rules entirely
  disableServiceTypeValidation(true); 

  runApp(const PulseApp());
}

Future<void> setupDesktop() async {

  final Size size = const Size(450, 950);
  final Size minSize = const Size(400, 700);

  await windowManager.ensureInitialized();

  WindowOptions windowOptions = WindowOptions(
    size: size, // Standard simulated phone viewport aspect ratio
    minimumSize: minSize,
    center: true,
    title: "Pulse Player - Linux Test Environment",
  );
  
  windowManager.waitUntilReadyToShow(windowOptions, () async {
    await windowManager.setSize(size); 
    await windowManager.center();

    await windowManager.show();
    await windowManager.focus();
  });
}
