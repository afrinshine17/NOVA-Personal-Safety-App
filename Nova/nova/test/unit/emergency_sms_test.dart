import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nova/models/sms_delivery_record.dart';
import 'package:nova/providers/safety_provider.dart';
import 'package:nova/services/emergency_sms_service.dart';
import 'package:nova/services/firestore_service.dart';

/// Test double simulating Android telephony layer
class MockEmergencySmsService extends EmergencySmsService {
  bool permissionGranted;
  bool canSend;
  Set<String> failingNumbers;
  List<SmsDeliveryRecord> sentRecords = [];
  bool fallbackOpened = false;

  MockEmergencySmsService({
    this.permissionGranted = true,
    this.canSend = true,
    Set<String>? failingNumbers,
  })  : failingNumbers = failingNumbers ?? {},
        super(isSimulatedMode: true);

  @override
  Future<bool> hasSmsPermission() async => permissionGranted;

  @override
  Future<bool> requestSmsPermission() async => permissionGranted;

  @override
  Future<bool> canSendSms() async => canSend;

  @override
  Future<SmsDeliveryRecord> sendDirectSms({
    required String recipientName,
    required String rawPhoneNumber,
    required String message,
    required String incidentId,
  }) async {
    final normalized =
        EmergencySmsService.validateAndNormalizePhoneNumber(rawPhoneNumber);
    if (normalized == null) {
      final rec = SmsDeliveryRecord(
        recipientName: recipientName,
        phoneNumber: rawPhoneNumber,
        status: SmsDeliveryStatus.failed,
        timestamp: DateTime.now(),
        errorMessage: 'Invalid phone format',
        incidentId: incidentId,
        isSimulated: true,
      );
      sentRecords.add(rec);
      return rec;
    }

    if (!permissionGranted) {
      final rec = SmsDeliveryRecord(
        recipientName: recipientName,
        phoneNumber: normalized,
        status: SmsDeliveryStatus.failed,
        timestamp: DateTime.now(),
        errorMessage: 'SEND_SMS permission denied',
        incidentId: incidentId,
        isSimulated: true,
      );
      sentRecords.add(rec);
      return rec;
    }

    if (failingNumbers.contains(normalized)) {
      final rec = SmsDeliveryRecord(
        recipientName: recipientName,
        phoneNumber: normalized,
        status: SmsDeliveryStatus.failed,
        timestamp: DateTime.now(),
        errorMessage: 'Carrier transmission error',
        incidentId: incidentId,
        isSimulated: true,
      );
      sentRecords.add(rec);
      return rec;
    }

    final rec = SmsDeliveryRecord(
      recipientName: recipientName,
      phoneNumber: normalized,
      status: SmsDeliveryStatus.submitted,
      timestamp: DateTime.now(),
      incidentId: incidentId,
      isSimulated: true,
    );
    sentRecords.add(rec);
    return rec;
  }

  @override
  Future<bool> openFallbackSmsApp({
    required List<String> phoneNumbers,
    required String message,
  }) async {
    fallbackOpened = true;
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FirestoreService.resetCacheForTesting();
  });

  group('Emergency SMS Service Unit Tests', () {
    test('Correct message composition with live GPS', () {
      final now = DateTime(2026, 10, 25, 12, 0, 0);
      final msg = EmergencySmsService.buildEmergencyMessage(
        userName: 'Alex Mercer',
        timestamp: now,
        incidentId: 'INC-12345',
        latitude: 37.7749,
        longitude: -122.4194,
        isFallbackLocation: false,
      );

      expect(msg, contains('🚨 NOVA EMERGENCY SOS ALERT'));
      expect(msg, contains('User: Alex Mercer'));
      expect(
          msg, contains('URGENT: I require immediate emergency assistance.'));
      expect(msg, contains('https://maps.google.com/?q=37.774900,-122.419400'));
      expect(msg, contains('Ref: #INC-12345'));
    });

    test('Map-link construction: fallback location omits live coordinates', () {
      final now = DateTime(2026, 10, 25, 12, 0, 0);
      final msg = EmergencySmsService.buildEmergencyMessage(
        userName: 'Alex Mercer',
        timestamp: now,
        incidentId: 'INC-67890',
        latitude: 9.5300,
        longitude: 76.5300,
        isFallbackLocation: true,
      );

      expect(msg, contains('Location: Live GPS unavailable at time of alert.'));
      expect(msg, isNot(contains('https://maps.google.com')));
    });

    test('Phone number normalization and validation', () {
      expect(
          EmergencySmsService.validateAndNormalizePhoneNumber(
              '+1 (555) 019-9922'),
          '+15550199922');
      expect(EmergencySmsService.validateAndNormalizePhoneNumber('555-0144'),
          '5550144');
      expect(EmergencySmsService.validateAndNormalizePhoneNumber('123'),
          isNull); // Too short
      expect(EmergencySmsService.validateAndNormalizePhoneNumber(''), isNull);
      expect(
          EmergencySmsService.validateAndNormalizePhoneNumber('abc-def-ghij'),
          isNull);
    });

    test('Masked phone number preserves privacy in diagnostic logs', () {
      final record = SmsDeliveryRecord(
        recipientName: 'Sarah Mercer',
        phoneNumber: '+15550199922',
        status: SmsDeliveryStatus.submitted,
        timestamp: DateTime.now(),
        incidentId: 'INC-1',
      );

      expect(record.maskedPhoneNumber, startsWith('+155***'));
      expect(record.maskedPhoneNumber, endsWith('22'));
      expect(record.maskedPhoneNumber, isNot(contains('0199')));
    });

    test('JSON serialization of SmsDeliveryRecord', () {
      final now = DateTime.now();
      final record = SmsDeliveryRecord(
        recipientName: 'Dr. Arthur Pendelton',
        phoneNumber: '+15550177',
        status: SmsDeliveryStatus.submitted,
        timestamp: now,
        errorMessage: null,
        incidentId: 'INC-SERIALIZE',
        isSimulated: true,
      );

      final json = record.toJson();
      final restored = SmsDeliveryRecord.fromJson(json);

      expect(restored.recipientName, 'Dr. Arthur Pendelton');
      expect(restored.phoneNumber, '+15550177');
      expect(restored.status, SmsDeliveryStatus.submitted);
      expect(restored.incidentId, 'INC-SERIALIZE');
      expect(restored.isSimulated, isTrue);
    });
  });

  group('SafetyProvider SOS SMS Integration Tests', () {
    test('Successful mock SMS submission to multiple contacts', () async {
      final mockSms = MockEmergencySmsService();
      final provider = SafetyProvider(smsService: mockSms);

      provider.initializeUser('mock_uid_123');

      // Wait for seeded contacts stream
      await Future.delayed(const Duration(milliseconds: 50));
      expect(provider.contacts.length, 5);

      final triggered = await provider.triggerSOS(userName: 'Alex Mercer');
      expect(triggered, isTrue);
      expect(provider.hasActiveAlert, isTrue);

      // Verify direct SMS records
      expect(mockSms.sentRecords.length, 5);
      expect(
          mockSms.sentRecords
              .every((r) => r.status == SmsDeliveryStatus.submitted),
          isTrue);

      // Verify incident model contains the deliveries
      final active = provider.activeAlert;
      expect(active, isNotNull);
      expect(active!.smsDeliveries.length, 5);

      provider.dispose();
    });

    test('Partial recipient failure: invalid number does not prevent others',
        () async {
      final mockSms = MockEmergencySmsService();
      final provider = SafetyProvider(smsService: mockSms);

      provider.initializeUser('partial_test_user');

      // Add 2 contacts: 1 valid, 1 invalid
      await provider.addNewContact(
        name: 'Valid Contact',
        phoneNumber: '+1 555-0144',
        relationship: 'Spouse',
      );
      await provider.addNewContact(
        name: 'Broken Contact',
        phoneNumber: '000', // Invalid (<7 digits)
        relationship: 'Friend',
      );

      final triggered = await provider.triggerSOS(userName: 'Alex Mercer');
      expect(triggered, isTrue);
      expect(mockSms.sentRecords.length, 2);

      final validRec = mockSms.sentRecords
          .firstWhere((r) => r.recipientName == 'Valid Contact');
      final brokenRec = mockSms.sentRecords
          .firstWhere((r) => r.recipientName == 'Broken Contact');

      expect(validRec.status, SmsDeliveryStatus.submitted);
      expect(brokenRec.status, SmsDeliveryStatus.failed);
      expect(brokenRec.errorMessage, contains('Invalid phone format'));

      provider.dispose();
    });

    test('Permission denied handles failure safely without clearing incident',
        () async {
      final mockSms = MockEmergencySmsService(permissionGranted: false);
      final provider = SafetyProvider(smsService: mockSms);

      provider.initializeUser('mock_uid_123');
      await Future.delayed(const Duration(milliseconds: 50));

      final triggered = await provider.triggerSOS(userName: 'Alex Mercer');
      expect(triggered, isTrue);
      expect(provider.hasActiveAlert, isTrue); // Incident remains ACTIVE

      expect(
          mockSms.sentRecords
              .every((r) => r.status == SmsDeliveryStatus.failed),
          isTrue);
      expect(mockSms.sentRecords.first.errorMessage,
          contains('permission denied'));

      provider.dispose();
    });

    test('Disabled SMS setting creates incident but sends zero SMS', () async {
      final mockSms = MockEmergencySmsService();
      final provider = SafetyProvider(smsService: mockSms);

      provider.initializeUser('mock_uid_123');
      await Future.delayed(const Duration(milliseconds: 50));

      await provider.toggleAutoSmsAlerts(false);
      expect(provider.autoSmsAlertsEnabled, isFalse);

      final triggered = await provider.triggerSOS(userName: 'Alex Mercer');
      expect(triggered, isTrue);
      expect(provider.hasActiveAlert, isTrue);

      // Zero SMS dispatched
      expect(mockSms.sentRecords.isEmpty, isTrue);

      provider.dispose();
    });

    test(
        'Duplicate SOS prevention prevents repeated SMS dispatch during active incident',
        () async {
      final mockSms = MockEmergencySmsService();
      final provider = SafetyProvider(smsService: mockSms);

      provider.initializeUser('mock_uid_123');
      await Future.delayed(const Duration(milliseconds: 50));

      // First SOS trigger succeeds
      final firstTrigger = await provider.triggerSOS(userName: 'Alex Mercer');
      expect(firstTrigger, isTrue);
      expect(mockSms.sentRecords.length, 5);

      // Second trigger during active alert MUST be rejected
      final secondTrigger = await provider.triggerSOS(userName: 'Alex Mercer');
      expect(secondTrigger, isFalse);
      expect(mockSms.sentRecords.length, 5); // No duplicates

      provider.dispose();
    });

    test('Fallback messaging app can be opened when direct SMS fails',
        () async {
      final mockSms = MockEmergencySmsService();
      final provider = SafetyProvider(smsService: mockSms);

      provider.initializeUser('mock_uid_123');
      await Future.delayed(const Duration(milliseconds: 50));

      final opened = await provider.openEmergencySmsFallback(
        userName: 'Alex Mercer',
        incidentId: 'INC-FALLBACK-TEST',
      );

      expect(opened, isTrue);
      expect(mockSms.fallbackOpened, isTrue);

      provider.dispose();
    });

    test('Send test SMS dispatches explicitly labeled test message', () async {
      final mockSms = MockEmergencySmsService();
      final provider = SafetyProvider(smsService: mockSms);

      provider.initializeUser('mock_uid_123');

      final testRecord = await provider.sendTestSms(
        recipientName: 'Sarah Mercer',
        rawPhoneNumber: '+1 555-0144',
        userName: 'Alex Mercer',
      );

      expect(testRecord.status, SmsDeliveryStatus.submitted);
      expect(testRecord.incidentId, startsWith('TEST-'));
      expect(mockSms.sentRecords.length, 1);

      provider.dispose();
    });
  });
}
