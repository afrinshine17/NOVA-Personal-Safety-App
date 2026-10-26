import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nova/models/activity_log_model.dart';
import 'package:nova/models/alert_model.dart';
import 'package:nova/models/emergency_contact_model.dart';
import 'package:nova/models/location_model.dart';
import 'package:nova/models/user_model.dart';
import 'package:nova/services/firebase_auth_service.dart';
import 'package:nova/services/firestore_service.dart';
import 'package:nova/utils/validators.dart';
import 'package:nova/widgets/custom_button.dart';
import 'package:nova/widgets/custom_text_field.dart';
import 'package:nova/widgets/sos_button_widget.dart';

void main() {
  group('NOVA - Validators Unit Tests', () {
    test('validateName validates length and non-emptiness', () {
      expect(Validators.validateName(null), isNotNull);
      expect(Validators.validateName(''), isNotNull);
      expect(Validators.validateName('Al'), isNotNull);
      expect(Validators.validateName('Alex Mercer'), isNull);
    });

    test('validateEmail validates RFC compliant email addresses', () {
      expect(Validators.validateEmail(null), isNotNull);
      expect(Validators.validateEmail(''), isNotNull);
      expect(Validators.validateEmail('invalid-email'), isNotNull);
      expect(Validators.validateEmail('user@test'), isNotNull);
      expect(Validators.validateEmail('alex.mercer@safety.com'), isNull);
    });

    test('validatePhone validates digit length and international format', () {
      expect(Validators.validatePhone(null), isNotNull);
      expect(Validators.validatePhone(''), isNotNull);
      expect(Validators.validatePhone('+1 555-0199'), isNull);
      expect(Validators.validatePhone('+919876543210'), isNull);
    });

    test('validatePassword requires at least 6 characters', () {
      expect(Validators.validatePassword(null), isNotNull);
      expect(Validators.validatePassword(''), isNotNull);
      expect(Validators.validatePassword('12345'), isNotNull);
      expect(Validators.validatePassword('Password123!'), isNull);
    });

    test('validateConfirmPassword ensures password match', () {
      expect(Validators.validateConfirmPassword(null, 'secret'), isNotNull);
      expect(Validators.validateConfirmPassword('wrong', 'secret'), isNotNull);
      expect(Validators.validateConfirmPassword('secret', 'secret'), isNull);
    });
  });

  group('NOVA - Data Models Unit Tests', () {
    test('UserModel serializes and deserializes correctly', () {
      final now = DateTime.now();
      final user = UserModel(
        uid: 'u100',
        name: 'Jordan Hayes',
        email: 'jordan@nova-safety.org',
        phone: '+1 555-4321',
        createdAt: now,
      );

      final json = user.toJson();
      expect(json['uid'], 'u100');
      expect(json['name'], 'Jordan Hayes');

      final fromJson = UserModel.fromJson(json);
      expect(fromJson.uid, user.uid);
      expect(fromJson.name, user.name);
      expect(fromJson.email, user.email);
    });

    test('EmergencyContactModel handles copyWith and JSON roundtrip', () {
      final contact = EmergencyContactModel(
        id: 'c1',
        userId: 'u100',
        name: 'Elena Fisher',
        phoneNumber: '+1 555-8888',
        relationship: 'Partner',
        createdAt: DateTime.now(),
      );

      final updated = contact.copyWith(name: 'Elena Drake');
      expect(updated.id, 'c1');
      expect(updated.name, 'Elena Drake');
      expect(updated.relationship, 'Partner');

      final json = contact.toJson();
      final reconstructed = EmergencyContactModel.fromJson(json, 'c1');
      expect(reconstructed.name, 'Elena Fisher');
    });

    test('AlertModel status and coordinates serialization', () {
      final alert = AlertModel(
        id: 'a1',
        userId: 'u100',
        latitude: 37.7749,
        longitude: -122.4194,
        timestamp: DateTime.now(),
        status: 'ACTIVE',
      );

      final json = alert.toJson();
      expect(json['latitude'], 37.7749);
      expect(json['status'], 'ACTIVE');

      final restored = AlertModel.fromJson(json, 'a1');
      expect(restored.id, 'a1');
      expect(restored.status, 'ACTIVE');
    });

    test('ActivityLogModel JSON mapping', () {
      final log = ActivityLogModel(
        id: 'l1',
        userId: 'u100',
        action: 'SOS Activated',
        details: 'Manual trigger from home dashboard',
        timestamp: DateTime.now(),
      );

      final json = log.toJson();
      final restored = ActivityLogModel.fromJson(json, 'l1');
      expect(restored.action, 'SOS Activated');
      expect(restored.details, 'Manual trigger from home dashboard');
    });

    test('LocationModel coordinates mapping', () {
      final loc = LocationModel(
        userId: 'u100',
        latitude: 13.0827,
        longitude: 80.2707,
        updatedAt: DateTime.now(),
      );

      final json = loc.toJson();
      final restored = LocationModel.fromJson(json);
      expect(restored.latitude, 13.0827);
      expect(restored.longitude, 80.2707);
    });
  });

  group('NOVA - FirebaseAuthService Unit Tests', () {
    final authService = FirebaseAuthService();

    test('Valid seed demo user can log in with correct password', () async {
      final user = await authService.signInWithEmailAndPassword(
        FirebaseAuthService.demoEmail,
        FirebaseAuthService.demoPassword,
      );
      expect(user.email, FirebaseAuthService.demoEmail);
      expect(user.name, 'Alex Mercer');
      expect(authService.currentUser?.uid, user.uid);
    });

    test('Login rejects incorrect password', () async {
      expect(
        () => authService.signInWithEmailAndPassword(
          FirebaseAuthService.demoEmail,
          'WrongPassword999!',
        ),
        throwsA(isA<String>()
            .having((e) => e, 'description', contains('Invalid password'))),
      );
    });

    test('Login rejects unknown email', () async {
      expect(
        () => authService.signInWithEmailAndPassword(
          'nonexistent.user@unknown.com',
          'Password123!',
        ),
        throwsA(isA<String>().having(
            (e) => e, 'description', contains('No registered account'))),
      );
    });

    test('SignUp registers new user and prevents duplicates', () async {
      final uniqueEmail =
          'tester_${DateTime.now().millisecondsSinceEpoch}@safety.com';
      final newUser = await authService.createUserWithEmailAndPassword(
        name: 'New Safety Tester',
        email: uniqueEmail,
        phone: '+1 555-9000',
        password: 'SecurePass456!',
      );

      expect(newUser.email, uniqueEmail);
      expect(newUser.name, 'New Safety Tester');

      // Attempting to register again with same email must throw
      expect(
        () => authService.createUserWithEmailAndPassword(
          name: 'Duplicate Tester',
          email: uniqueEmail,
          phone: '+1 555-9000',
          password: 'SecurePass456!',
        ),
        throwsA(isA<String>()
            .having((e) => e, 'description', contains('already exists'))),
      );
    });

    test('SignOut clears current user session', () async {
      await authService.signOut();
      expect(authService.currentUser, isNull);
    });
  });

  group('NOVA - FirestoreService Unit Tests', () {
    final firestore = FirestoreService();

    test('Emergency contacts CRUD and limit', () async {
      final testUserId = 'test_user_${DateTime.now().millisecondsSinceEpoch}';

      // Initially empty contacts for new user
      final initialStream = await firestore.getContacts(testUserId).first;
      expect(initialStream.length, 0);

      // Add 1st contact
      await firestore.addContact(
        EmergencyContactModel(
          id: '',
          userId: testUserId,
          name: 'Contact 1',
          phoneNumber: '+1 555-0001',
          relationship: 'Friend',
          createdAt: DateTime.now(),
        ),
      );

      final updatedStream = await firestore.getContacts(testUserId).first;
      expect(updatedStream.length, 1);
      final contactId = updatedStream.first.id;

      // Update contact
      await firestore.updateContact(
        updatedStream.first.copyWith(name: 'Contact 1 Modified'),
      );
      final afterUpdate = await firestore.getContacts(testUserId).first;
      expect(afterUpdate.first.name, 'Contact 1 Modified');

      // Delete contact
      await firestore.deleteContact(contactId, testUserId);
      final afterDelete = await firestore.getContacts(testUserId).first;
      expect(afterDelete.length, 0);
    });

    test('Alert and ActivityLog generation', () async {
      final testUserId = 'alert_test_${DateTime.now().millisecondsSinceEpoch}';

      await firestore.addAlert(
        AlertModel(
          id: '',
          userId: testUserId,
          latitude: 12.9716,
          longitude: 77.5946,
          timestamp: DateTime.now(),
          status: 'ACTIVE',
        ),
      );

      final alerts = await firestore.getAlerts(testUserId).first;
      expect(alerts.length, 1);
      expect(alerts.first.status, 'ACTIVE');

      final logs = await firestore.getActivityLogs(testUserId).first;
      expect(logs.any((l) => l.action == 'SOS Activated'), isTrue);
    });
  });

  group('NOVA - Widget Unit Tests', () {
    testWidgets('CustomButton renders text and triggers callback',
        (tester) async {
      bool tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CustomButton(
              text: 'Trigger Safety Alert',
              onPressed: () => tapped = true,
            ),
          ),
        ),
      );

      expect(find.text('Trigger Safety Alert'), findsOneWidget);
      await tester.tap(find.text('Trigger Safety Alert'));
      await tester.pumpAndSettle();
      expect(tapped, isTrue);
    });

    testWidgets('CustomTextField renders and toggles password visibility',
        (tester) async {
      final controller = TextEditingController(text: 'secret123');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CustomTextField(
              controller: controller,
              label: 'Password',
              prefixIcon: Icons.lock,
              isPassword: true,
            ),
          ),
        ),
      );

      expect(find.text('Password'), findsOneWidget);
      expect(find.byIcon(Icons.visibility_off), findsOneWidget);

      // Tap show password toggle
      await tester.tap(find.byIcon(Icons.visibility_off));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.visibility), findsOneWidget);
    });

    testWidgets('SOSButtonWidget renders with SOS label', (tester) async {
      bool pressed = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SOSButtonWidget(
              onPressed: () => pressed = true,
              animate: false,
            ),
          ),
        ),
      );

      expect(find.text('SOS'), findsOneWidget);
      expect(find.text('TAP TO TRIGGER'), findsOneWidget);
      await tester.tap(find.text('SOS'));
      await tester.pump();
      expect(pressed, isTrue);
    });
  });
}
