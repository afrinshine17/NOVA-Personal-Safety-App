import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nova/models/sms_delivery_record.dart';
import 'package:nova/services/firestore_service.dart';
import 'package:nova/services/emergency_sms_service.dart';
import 'package:nova/services/ml_fall_model.dart';
import 'package:nova/services/sensor_feature_extractor.dart';
import 'package:nova/providers/safety_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FirestoreService.resetCacheForTesting();
  });

  group('Priority 0: False-Triggered Startup & Sanitization Tests', () {
    test(
        'Normal app startup opens in SECURE / non-alerting state without manufactured falls',
        () async {
      final safetyProvider = SafetyProvider();
      const userId = 'clean_user_1';

      safetyProvider.initializeUser(userId);

      expect(safetyProvider.hasActiveAlert, isFalse);
      expect(safetyProvider.activePendingFall, isNull);
      expect(safetyProvider.isTrackingLocation, isTrue);
    });

    test(
        'Stale active incidents from prior sessions are sanitized to RESOLVED on disk load',
        () async {
      const userId = 'stale_incident_user';
      final staleTime = DateTime.now().subtract(const Duration(hours: 3));

      // Simulate prior session where app closed during ACTIVE incident
      final staleIncidentJson =
          '[{"id":"old_sos_123","userId":"$userId","latitude":9.53,"longitude":76.53,"timestamp":"${staleTime.toIso8601String()}","status":"ACTIVE","type":"MANUAL_SOS","isSimulated":true,"smsDeliveries":[]}]';

      SharedPreferences.setMockInitialValues({
        'nova_incidents_$userId': staleIncidentJson,
      });

      final firestoreService = FirestoreService();
      final incidents = await firestoreService.getAlerts(userId).first;

      expect(incidents.length, equals(1));
      // Stale active incident must be sanitized to RESOLVED so startup is not false-triggered
      expect(incidents.first.status, equals('RESOLVED'));
      expect(incidents.first.resolvedAt, isNotNull);
      expect(incidents.first.id, equals('old_sos_123'));
    });

    test(
        'Stale pending fall detection events from prior sessions expire on startup',
        () async {
      const userId = 'stale_fall_user';
      final staleTime = DateTime.now().subtract(const Duration(hours: 1));

      final staleFallJson =
          '[{"id":"old_fall_456","userId":"$userId","timestamp":"${staleTime.toIso8601String()}","peakImpactG":3.5,"rotationalVelocity":4.2,"confidenceScore":0.85,"isSimulated":false,"outcome":"PENDING_RESPONSE"}]';

      SharedPreferences.setMockInitialValues({
        'nova_fall_events_$userId': staleFallJson,
      });

      final firestoreService = FirestoreService();
      final events = await firestoreService.getFallEvents(userId).first;

      expect(events.length, equals(1));
      expect(events.first.outcome, equals('EXPIRED_ON_STARTUP'));
    });

    test(
        'Live ML detector rejects empty, non-finite, and uninitialized sensor arrays',
        () async {
      final mlService = MLFallDetectionService();

      // Zero-filled uninitialized sensor array
      const zeroFeatures = SensorWindowFeatures(
        svmMean: 0.0,
        svmStd: 0.0,
        peakAccel: 0.0,
        freeFallMin: 0.0,
        peakToPeak: 0.0,
        signalEnergy: 0.0,
        maxJerk: 0.0,
        meanJerk: 0.0,
        maxAngularVel: 0.0,
        postImpactStillness: 0.0,
      );

      final result = mlService.predictWindow(zeroFeatures, isSimulated: false);
      expect(result.isSuspectedFall, isFalse);
      expect(result.confidence, equals(0.0));

      // Non-finite sample
      const nanFeatures = SensorWindowFeatures(
        svmMean: double.nan,
        svmStd: 0.0,
        peakAccel: 0.0,
        freeFallMin: 0.0,
        peakToPeak: 0.0,
        signalEnergy: 0.0,
        maxJerk: 0.0,
        meanJerk: 0.0,
        maxAngularVel: 0.0,
        postImpactStillness: 0.0,
      );

      final nanResult =
          mlService.predictWindow(nanFeatures, isSimulated: false);
      expect(nanResult.isSuspectedFall, isFalse);
      expect(nanResult.confidence, equals(0.0));
    });

    test(
        'Duplicate sensor windows within 2-second deduplication window are suppressed',
        () async {
      final mlService = MLFallDetectionService();

      const testFeatures = SensorWindowFeatures(
        svmMean: 9.81,
        svmStd: 1.2,
        peakAccel: 14.5,
        freeFallMin: 6.5,
        peakToPeak: 8.0,
        signalEnergy: 102.0,
        maxJerk: 30.0,
        meanJerk: 12.0,
        maxAngularVel: 2.5,
        postImpactStillness: 0.2,
      );

      mlService.predictWindow(testFeatures, isSimulated: false);
      // Immediate repeated window
      final duplicateResult =
          mlService.predictWindow(testFeatures, isSimulated: false);
      expect(duplicateResult.isSuspectedFall, isFalse);
      expect(duplicateResult.confidence, equals(0.0));
    });
  });

  group('Priority 1 & 2: Review & Draft SMS and Messages Workflow Tests', () {
    test(
        'Emergency message incorporates live coordinates, accuracy, and maps URL when available',
        () {
      final msg = EmergencySmsService.buildEmergencyMessage(
        userName: 'Alex Mercer',
        timestamp: DateTime(2026, 10, 25, 12, 0),
        incidentId: 'INC-TEST-001',
        latitude: 9.63968,
        longitude: 76.55253,
        accuracy: 4.5,
        isFallbackLocation: false,
      );

      expect(msg, contains('🚨 NOVA EMERGENCY SOS ALERT'));
      expect(msg, contains('User: Alex Mercer'));
      expect(
          msg,
          contains(
              'CURRENT LOCATION: https://maps.google.com/?q=9.639680,76.552530'));
      expect(msg, contains('Accuracy: ±4.5m'));
      expect(msg, contains('Ref: #INC-TEST-001'));
    });

    test(
        'Emergency message labels stale coordinates as LAST KNOWN LOCATION with original timestamp',
        () {
      final recordedTime = DateTime(2026, 10, 25, 11, 45);
      final msg = EmergencySmsService.buildEmergencyMessage(
        userName: 'Alex Mercer',
        timestamp: DateTime(2026, 10, 25, 12, 0),
        incidentId: 'INC-TEST-002',
        latitude: 9.63968,
        longitude: 76.55253,
        accuracy: 10.0,
        isFallbackLocation: false,
        isLocationStale: true,
        locationTimestamp: recordedTime,
      );

      expect(
          msg,
          contains(
              'LAST KNOWN LOCATION: https://maps.google.com/?q=9.639680,76.552530'));
      expect(msg, contains('Recorded: 2026-10-25 11:45:00'));
    });

    test(
        'Emergency message explicitly notes unavailable location when GPS is absent without demo coordinates',
        () {
      final msg = EmergencySmsService.buildEmergencyMessage(
        userName: 'Alex Mercer',
        timestamp: DateTime(2026, 10, 25, 12, 0),
        incidentId: 'INC-TEST-003',
        isFallbackLocation: true,
      );

      expect(msg, contains('Location: Live GPS unavailable at time of alert.'));
      expect(msg, isNot(contains('https://maps.google.com')));
    });

    test(
        'Simulated mode composer open and delivery recording returns valid record',
        () async {
      final smsService = EmergencySmsService(isSimulatedMode: true);
      const recipientNumber = '+1 555-0144';
      const testMsg = 'Test emergency body';

      final canOpen = await smsService.openComposerForRecipient(
        rawPhoneNumber: recipientNumber,
        message: testMsg,
      );

      expect(canOpen, isTrue);

      final direct = await smsService.sendDirectSms(
        recipientName: 'Sarah Mercer',
        rawPhoneNumber: recipientNumber,
        message: testMsg,
        incidentId: 'INC-TEST-004',
      );

      expect(direct.status, equals(SmsDeliveryStatus.submitted));
      expect(direct.phoneNumber, equals('+15550144'));
      expect(direct.maskedPhoneNumber, equals('+155***44'));
    });

    test(
        'SafetyProvider records completed SMS dispatch into incident deliveries and timeline',
        () async {
      final firestoreService = FirestoreService();
      final safetyProvider = SafetyProvider();
      const userId = 'sms_record_user';

      safetyProvider.initializeUser(userId);

      final delivery = SmsDeliveryRecord(
        recipientName: 'Dr. Arthur',
        phoneNumber: '+1 555-0177',
        status: SmsDeliveryStatus.submitted,
        timestamp: DateTime.now(),
        incidentId: 'INC-DISPATCH-999',
      );

      await safetyProvider.recordCompletedSmsDispatch(
        incidentId: 'INC-DISPATCH-999',
        deliveries: [delivery],
      );

      final incidents = await firestoreService.getAlerts(userId).first;
      expect(incidents.any((i) => i.id == 'INC-DISPATCH-999'), isTrue);

      final matched = incidents.firstWhere((i) => i.id == 'INC-DISPATCH-999');
      expect(matched.smsDeliveries.length, equals(1));
      expect(matched.smsDeliveries.first.recipientName, equals('Dr. Arthur'));

      final logs = await firestoreService.getActivityLogs(userId).first;
      expect(logs.any((l) => l.action.contains('SOS SMS')), isTrue);
    });
  });
}
