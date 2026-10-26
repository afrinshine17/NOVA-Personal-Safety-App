/// Minimal, inactive architectural interface reserved for future smartwatch integration.
///
/// Current NOVA safety and anomaly decisions are based strictly on:
/// 1. Accelerometer and gyroscope streams (on-device ML fall detection).
/// 2. Location history and stationary session anomaly detection.
///
/// Future Wearable Scope & Requirements:
/// - Wearable pairing via standard Bluetooth Low Energy (BLE) or CompanionDeviceManager.
/// - Explicit user consent and privacy disclosures for sensitive health telemetry.
/// - Device and platform compatibility checks (e.g. Wear OS, Health Connect).
/// - Validated heart-rate data acquisition with hardware timestamps and sensor provenance.
/// - Blood-pressure measurement only if physical hardware and regulatory approval exist.
/// - Disconnection and stale-data mitigation policies.
/// - Secure local encryption and non-exposure of raw physiological data.
/// - Independent clinical validation and model evaluation before any future integration
///   into safety or SOS decision workflows.
abstract class SmartwatchHealthService {
  /// Whether smartwatch integration is currently active in this version of NOVA.
  static const bool isImplemented = false;

  /// Future scope informational notice.
  static const String futureScopeNotice =
      'Smartwatch-based heart-rate and blood-pressure monitoring is planned for a future version. '
      'The current implementation does not acquire physiological measurements. '
      'Current safety analysis uses accelerometer/gyroscope-based fall detection and '
      'location-history anomaly detection.';

  /// Future scope pairing description.
  static const String pairingStatusNotice =
      'Pairing support is not yet implemented. Smartwatch health monitoring is reserved for future integration.';
}
