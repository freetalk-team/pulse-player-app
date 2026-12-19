import 'power_manager.dart';

class StubPowerManager implements PowerManager {
  @override
  Future<void> lockWifi() async {}

  @override
  Future<void> unlockWifi() async {}
}

PowerManager getPowerManager() => StubPowerManager();
