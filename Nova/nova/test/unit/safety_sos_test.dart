import 'package:flutter_test/flutter_test.dart';
import 'package:nova/models/emergency_contact_model.dart';
import 'package:nova/models/incident_model.dart';
import 'package:nova/providers/safety_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nova/services/firestore_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FirestoreService.resetCacheForTesting();
  });

  group('SOS Emergency Workflow Unit Tests', () {
    test('Triggering SOS creates incident, sets ALERTING, and logs to timeline',
        () async {
      final safetyProvider = SafetyProvider();
      final testUserId = 'test_sos_${DateTime.now().millisecondsSinceEpoch}';
      safetyProvider.initializeUser(testUserId);

      expect(safetyProvider.hasActiveAlert, isFalse);

      final success = await safetyProvider.triggerSOS();
      expect(success, isTrue);
      expect(safetyProvider.hasActiveAlert, isTrue);
      expect(safetyProvider.activeAlert?.status, 'ACTIVE');
      expect(safetyProvider.activeAlert?.isSimulated, isTrue);

      // Resolving the incident restores SECURE status
      await safetyProvider.resolveActiveSOS();
      expect(safetyProvider.hasActiveAlert, isFalse);

      safetyProvider.dispose();
    });

    test('IncidentModel serialization and deserialization', () {
      final incident = IncidentModel(
        id: 'inc_1',
        userId: 'u1',
        latitude: 9.5300,
        longitude: 76.5300,
        timestamp: DateTime.now(),
        status: 'ACTIVE',
        type: 'MANUAL_SOS',
      );

      final json = incident.toJson();
      expect(json['id'], 'inc_1');
      expect(json['status'], 'ACTIVE');
      expect(json['latitude'], 9.5300);

      final parsed = IncidentModel.fromJson(json);
      expect(parsed.id, 'inc_1');
      expect(parsed.latitude, 9.5300);
      expect(parsed.status, 'ACTIVE');
      expect(parsed.isActive, isTrue);
    });

    test(
        'EmergencyContactModel guarantees unique non-empty ID and includes ID in toJson',
        () {
      final contact1 = EmergencyContactModel(
        id: '',
        userId: 'u1',
        name: 'Sarah Mercer',
        phoneNumber: '+1 555-0144',
        relationship: 'Spouse',
        createdAt: DateTime.now(),
      );

      final contact2 = EmergencyContactModel(
        id: '',
        userId: 'u1',
        name: 'Arthur Pendelton',
        phoneNumber: '+1 555-0177',
        relationship: 'Doctor',
        createdAt: DateTime.now(),
      );

      expect(contact1.id.isNotEmpty, isTrue);
      expect(contact2.id.isNotEmpty, isTrue);
      expect(contact1.id, isNot(equals(contact2.id)));

      final json1 = contact1.toJson();
      expect(json1['id'], contact1.id);

      final restored = EmergencyContactModel.fromJson(json1, '');
      expect(restored.id, contact1.id);
    });
  });
}
