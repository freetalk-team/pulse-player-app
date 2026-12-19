import 'power_manager_stub.dart'
    if (dart.library.io) 'power_manager_io.dart';

abstract interface class PowerManager {
  Future<void> lockWifi();
  Future<void> unlockWifi();

  static PowerManager create() => getPowerManager();
}

//PowerManager createPowerManager() => getPowerManager();