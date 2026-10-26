import 'package:flutter_test/flutter_test.dart';
import 'package:nova/services/telemetry_service.dart';

void main() {
  group('AI Monitoring & Telemetry Unit Tests', () {
    test(
        'TelemetryService produces deterministic values in test mode without heart rate',
        () {
      final service = TelemetryService();
      service.setDeterministicMode(true);

      final normal = service.generateTick(forceAnomaly: false);
      expect(normal.fallStatus, 'Safe');
      expect(normal.fallConfidence, 0.98);
      expect(normal.voiceStatus, 'Normal');
      expect(normal.routeStatus, 'Safe Route');
      expect(normal.isSimulated, isTrue);

      final anomaly = service.generateTick(forceAnomaly: true);
      expect(anomaly.fallStatus, 'Fall Anomaly');
      expect(anomaly.fallConfidence, 0.94);
      expect(anomaly.isSimulated, isTrue);

      // Verify console logs contain no BPM or heart rate telemetry
      for (final log in service.consoleLogs) {
        expect(log.contains('BPM'), isFalse);
        expect(log.contains('Heart Rate'), isFalse);
      }

      service.dispose();
    });

    test(
        'TelemetryService startMonitoring logs informational notice for future smartwatch integration',
        () {
      final service = TelemetryService();
      service.startMonitoring();
      expect(
        service.consoleLogs.any((log) => log.contains(
            '[INFO] Smartwatch health monitoring is reserved for future integration.')),
        isTrue,
      );
      service.stopMonitoring();
      service.dispose();
    });

    test('Telemetry console bounds entries to 50 max to avoid unbounded memory',
        () {
      final service = TelemetryService();
      for (int i = 0; i < 70; i++) {
        service.addConsoleLog('Diagnostic message $i');
      }
      expect(service.consoleLogs.length, lessThanOrEqualTo(50));
      service.dispose();
    });
  });
}
