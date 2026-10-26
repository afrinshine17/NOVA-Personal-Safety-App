import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nova/models/idle_location_record.dart';
import 'package:nova/models/anomaly_record.dart';
import 'package:nova/services/idle_location_service.dart';
import 'package:nova/services/anomaly_detection_service.dart';
import 'package:nova/services/firestore_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FirestoreService.resetCacheForTesting();
  });

  group('Idle Location Tracking Unit Tests (Section 5)', () {
    test(
        'Simulates stationary period >= 5 minutes and records IdleLocationRecord',
        () async {
      final firestoreService = FirestoreService();
      final idleService =
          IdleLocationService(firestoreService: firestoreService);
      const testUserId = 'test_idle_user_1';

      final record = await idleService.simulateStationaryPeriod(
        userId: testUserId,
        latitude: 9.5312,
        longitude: 76.5345,
        stationaryDuration: const Duration(minutes: 6),
        isDemo: true,
      );

      expect(record.userId, equals(testUserId));
      expect(record.totalStationaryDuration.inMinutes, equals(6));
      expect(record.latitude, closeTo(9.5312, 0.0001));
      expect(record.longitude, closeTo(76.5345, 0.0001));
      expect(record.source, equals('DEMO_FALLBACK'));

      // Verify persistent record in firestoreService
      final records = await firestoreService.getIdleLocations(testUserId).first;
      expect(records.length, equals(1));
      expect(records.first.id, equals(record.id));
      expect(records.first.totalStationaryDuration.inMinutes, equals(6));
    });

    test(
        'Updating ongoing stationary session extends existing record without duplicates',
        () async {
      final firestoreService = FirestoreService();
      const testUserId = 'test_idle_user_2';

      final initial = IdleLocationRecord(
        id: 'session_idle_1',
        userId: testUserId,
        sessionStartTime: DateTime.now().subtract(const Duration(minutes: 5)),
        thresholdExceededTime: DateTime.now(),
        totalStationaryDuration: const Duration(minutes: 5),
        latitude: 9.5300,
        longitude: 76.5300,
        accuracy: 10.0,
        source: 'LIVE_GPS',
        motionConfidence: 0.95,
        isLive: true,
      );

      await firestoreService.saveIdleLocation(initial);

      // Update same session after 12 minutes
      final updated = initial.copyWith(
        totalStationaryDuration: const Duration(minutes: 12),
      );
      await firestoreService.saveIdleLocation(updated);

      final records = await firestoreService.getIdleLocations(testUserId).first;
      expect(records.length, equals(1));
      expect(records.first.totalStationaryDuration.inMinutes, equals(12));
    });
  });

  group('Anomaly Detection Service Unit Tests (Section 6)', () {
    test(
        'Detects EXTENDED_IDLE_ACTIVE_JOURNEY when stationary >= 10m during journey',
        () async {
      final firestoreService = FirestoreService();
      final anomalyService =
          AnomalyDetectionService(firestoreService: firestoreService);
      const testUserId = 'test_anom_user_1';

      final idleRecord = IdleLocationRecord(
        id: 'session_journey_1',
        userId: testUserId,
        sessionStartTime: DateTime.now().subtract(const Duration(minutes: 11)),
        thresholdExceededTime:
            DateTime.now().subtract(const Duration(minutes: 6)),
        totalStationaryDuration: const Duration(minutes: 11),
        latitude: 9.5350,
        longitude: 76.5380,
        accuracy: 8.0,
        source: 'LIVE_GPS',
        motionConfidence: 0.9,
        isLive: true,
      );

      final anomaly = await anomalyService.evaluateIdleLocationRecord(
        record: idleRecord,
        isActiveJourney: true,
      );

      expect(anomaly, isNotNull);
      expect(anomaly!.cause, equals('EXTENDED_IDLE_ACTIVE_JOURNEY'));
      expect(anomaly.severity, equals('HIGH'));
      expect(anomaly.userAcknowledged, isFalse);

      final storedAnomalies =
          await firestoreService.getAnomalies(testUserId).first;
      expect(storedAnomalies.length, equals(1));
      expect(
          storedAnomalies.first.cause, equals('EXTENDED_IDLE_ACTIVE_JOURNEY'));
    });

    test('User safety check response acknowledges anomaly as SAFE', () async {
      final firestoreService = FirestoreService();
      final anomalyService =
          AnomalyDetectionService(firestoreService: firestoreService);
      const testUserId = 'test_anom_user_2';

      final anomaly = AnomalyRecord(
        id: 'anom_post_fall_1',
        userId: testUserId,
        timestamp: DateTime.now(),
        cause: 'POST_FALL_INACTIVITY',
        severity: 'CRITICAL',
        explanation: '3.5G impact followed by lack of movement',
        latitude: 9.5300,
        longitude: 76.5300,
      );

      await firestoreService.addAnomaly(anomaly);

      await anomalyService.acknowledgeSafe(anomaly);

      final storedAnomalies =
          await firestoreService.getAnomalies(testUserId).first;
      expect(storedAnomalies.length, equals(1));
      expect(storedAnomalies.first.userAcknowledged, isTrue);
      expect(storedAnomalies.first.userResponse, equals('SAFE'));
    });
  });
}
