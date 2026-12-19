import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'power_manager.dart';

class AndroidPowerManager implements PowerManager {
  static const _channel = MethodChannel('io.sipme.pulse_player/multicast');

  @override
  Future<void> lockWifi() async {
    try {
      await _channel.invokeMethod('acquireWifiLock');
      debugPrint('[POWER MANAGER] Native: Wi-Fi Multicast Lock Acquired.');
    } catch (e) {
      debugPrint('Failed to lock wifi: $e');
    }
  }

  @override
  Future<void> unlockWifi() async {
    try {
      await _channel.invokeMethod('releaseWifiLock');
      debugPrint('[POWER MANAGER] Native: Wi-Fi Multicast Lock Released.');
    } catch (e) {
      debugPrint('Failed to unlock wifi: $e');
    }
  }
}
