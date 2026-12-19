import 'dart:io';

import 'power_manager.dart';
import 'power_manager_stub.dart';
import 'power_manager_android.dart';

PowerManager getPowerManager() {
  if (Platform.isAndroid) {
    return AndroidPowerManager();
  }

  return StubPowerManager();
}
