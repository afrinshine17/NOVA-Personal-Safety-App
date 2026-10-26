import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nova/models/fall_detection_event.dart';
import 'package:nova/services/fall_detection_service.dart';
import 'package:nova/services/firestore_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FirestoreService.resetCacheForTesting();
  });

  group('Sensor Fall Detection Pipeline Unit Tests (Section 7)', () {
    test('Simulated fall anomaly diagnostics event is saved and emitted',
        () async {
      final firestoreService = FirestoreService();
      final fallService =
          FallDetectionService(firestoreService: firestoreService);
      const testUserId = 'fall_user_1';

      final event =
          await fallService.triggerSimulatedFallTest(userId: testUserId);

      expect(event.userId, equals(testUserId));
      expect(event.isSimulated, isTrue);
      expect(event.peakImpactG, equals(3.8));
      expect(event.rotationalVelocity, equals(5.2));
      expect(event.confidenceScore, greaterThan(0.9));
      expect(event.outcome, equals('PENDING_RESPONSE'));

      final storedEvents =
          await firestoreService.getFallEvents(testUserId).first;
      expect(storedEvents.length, equals(1));
      expect(storedEvents.first.id, equals(event.id));
      expect(storedEvents.first.peakImpactG, equals(3.8));
    });

    test('User acknowledges fall alert with SAFE_CANCELLED outcome', () async {
      final firestoreService = FirestoreService();
      const testUserId = 'fall_user_2';

      final event = FallDetectionEvent(
        id: 'fall_evt_1',
        userId: testUserId,
        timestamp: DateTime.now(),
        peakImpactG: 4.1,
        rotationalVelocity: 6.0,
        confidenceScore: 0.95,
        outcome: 'PENDING_RESPONSE',
      );

      await firestoreService.saveFallEvent(event);

      final updated = event.copyWith(
        userAcknowledged: true,
        outcome: 'SAFE_CANCELLED',
      );
      await firestoreService.saveFallEvent(updated);

      final storedEvents =
          await firestoreService.getFallEvents(testUserId).first;
      expect(storedEvents.length, equals(1));
      expect(storedEvents.first.userAcknowledged, isTrue);
      expect(storedEvents.first.outcome, equals('SAFE_CANCELLED'));
    });
  });
}
