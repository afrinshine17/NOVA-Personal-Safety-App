import 'package:battery_plus/battery_plus.dart';

class BatteryInfo {
  final int level;
  final BatteryState state;
  final bool isSimulatedFallback;

  const BatteryInfo({
    required this.level,
    this.state = BatteryState.full,
    this.isSimulatedFallback = false,
  });
}

class BatteryService {
  final Battery _battery = Battery();

  /// Reads actual hardware battery level where supported, with safe fallback.
  Future<BatteryInfo> getBatteryInfo() async {
    try {
      final level = await _battery.batteryLevel;
      BatteryState state = BatteryState.unknown;
      try {
        state = await _battery.batteryState;
      } catch (_) {
        // Battery state not supported on this platform
      }
      return BatteryInfo(
        level: level.clamp(0, 100),
        state: state,
        isSimulatedFallback: false,
      );
    } catch (_) {
      // Graceful fallback for emulators or unsupported platforms
      return const BatteryInfo(
        level: 88,
        state: BatteryState.discharging,
        isSimulatedFallback: true,
      );
    }
  }

  /// Simple helper returning battery percentage integer
  Future<int> getBatteryLevel() async {
    final info = await getBatteryInfo();
    return info.level;
  }
}
