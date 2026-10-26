import 'package:flutter_test/flutter_test.dart';
import 'package:nova/models/emergency_contact_model.dart';
import 'package:nova/services/firestore_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Emergency Contacts Unit Tests', () {
    final firestore = FirestoreService();

    test('Initializes with seeded demo contacts for default account', () async {
      final contacts = await firestore.getContacts('mock_uid_123').first;
      expect(contacts.length, 5);
      expect(
          contacts.any(
              (c) => c.name == 'Sarah Mercer' && c.relationship == 'Spouse'),
          isTrue);
      expect(
          contacts.any((c) =>
              c.name == 'Dr. Arthur Pendelton' && c.relationship == 'Doctor'),
          isTrue);
      expect(
          contacts.any(
              (c) => c.name == 'Officer Davis' && c.relationship == 'Friend'),
          isTrue);
      expect(
          contacts.any(
              (c) => c.name == 'Emma Mercer' && c.relationship == 'Sibling'),
          isTrue);
      expect(
          contacts
              .any((c) => c.name == 'John Doe' && c.relationship == 'Friend'),
          isTrue);
    });

    test('Enforces strict 5-contact capacity limit and rejects 6th contact',
        () async {
      final newContact = EmergencyContactModel(
        id: '',
        userId: 'mock_uid_123',
        name: 'Extra Contact',
        phoneNumber: '+1 555-9999',
        relationship: 'Colleague',
        createdAt: DateTime.now(),
      );

      expect(
        () => firestore.addContact(newContact),
        throwsA(contains('limit reached')),
      );
    });

    test('Adding, editing, and deleting a contact works for isolated user',
        () async {
      final testUser = 'user_${DateTime.now().millisecondsSinceEpoch}';

      // 1. Add contact
      final c1 = EmergencyContactModel(
        id: '',
        userId: testUser,
        name: 'Michael Scott',
        phoneNumber: '+1 555-1111',
        relationship: 'Friend',
        createdAt: DateTime.now(),
      );
      await firestore.addContact(c1);

      var list = await firestore.getContacts(testUser).first;
      expect(list.length, 1);
      expect(list.first.name, 'Michael Scott');
      final contactId = list.first.id;

      // 2. Edit contact
      final updated =
          list.first.copyWith(name: 'Michael G. Scott', relationship: 'Spouse');
      await firestore.updateContact(updated);

      list = await firestore.getContacts(testUser).first;
      expect(list.first.name, 'Michael G. Scott');
      expect(list.first.relationship, 'Spouse');

      // 3. Delete contact
      await firestore.deleteContact(contactId, testUser);
      list = await firestore.getContacts(testUser).first;
      expect(list.length, 0);
    });

    test(
        'Contacts persist across separate service instances via SharedPreferences',
        () async {
      const user = 'persist_user_123';
      final serviceA = FirestoreService();

      final contact = EmergencyContactModel(
        id: 'c_persist_1',
        userId: user,
        name: 'Persistent Contact',
        phoneNumber: '+1 555-7777',
        relationship: 'Sibling',
        createdAt: DateTime.now(),
      );

      await serviceA.addContact(contact);

      // Create separate fresh FirestoreService instance
      final serviceB = FirestoreService();
      final loaded = await serviceB.getContacts(user).first;

      expect(loaded.length, 1);
      expect(loaded.first.name, 'Persistent Contact');
      expect(loaded.first.phoneNumber, '+1 555-7777');
    });

    test('Rejects duplicate phone numbers during add and update', () async {
      const user = 'dup_user_test';
      final service = FirestoreService();

      final c1 = EmergencyContactModel(
        id: 'c1',
        userId: user,
        name: 'First User',
        phoneNumber: '+1 555-333-3333',
        relationship: 'Friend',
        createdAt: DateTime.now(),
      );
      await service.addContact(c1);

      final cDuplicate = EmergencyContactModel(
        id: 'c2',
        userId: user,
        name: 'Duplicate User',
        phoneNumber: '(555) 333-3333',
        relationship: 'Sibling',
        createdAt: DateTime.now(),
      );

      expect(
        service.addContact(cDuplicate),
        throwsA(contains('already exists')),
      );

      final c2 = EmergencyContactModel(
        id: 'c3',
        userId: user,
        name: 'Second User',
        phoneNumber: '+1 555-444-4444',
        relationship: 'Doctor',
        createdAt: DateTime.now(),
      );
      await service.addContact(c2);

      // Attempting to update c2 with c1's phone number should fail
      final c2UpdatedWithDuplicate =
          c2.copyWith(phoneNumber: '+1 (555) 333-3333');
      expect(
        service.updateContact(c2UpdatedWithDuplicate),
        throwsA(contains('already exists')),
      );
    });
  });
}
