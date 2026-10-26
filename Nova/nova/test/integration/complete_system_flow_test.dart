import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nova/models/sms_delivery_record.dart';
import 'package:nova/models/emergency_contact_model.dart';
import 'package:nova/providers/auth_provider.dart';
import 'package:nova/providers/safety_provider.dart';
import 'package:nova/providers/theme_provider.dart';
import 'package:nova/services/emergency_sms_service.dart';

class MockTestSmsService extends EmergencySmsService {
  final List<SmsDeliveryRecord> dispatchedAlerts = [];

  @override
  Future<bool> hasSmsPermission() async => true;

  @override
  Future<bool> requestSmsPermission() async => true;

  @override
  Future<List<SmsDeliveryRecord>> dispatchEmergencySosSms({
    required String userName,
    required DateTime timestamp,
    required String incidentId,
    required List<EmergencyContactModel> contacts,
    double? latitude,
    double? longitude,
    bool isFallbackLocation = false,
  }) async {
    dispatchedAlerts.clear();
    for (final contact in contacts) {
      final norm = EmergencySmsService.validateAndNormalizePhoneNumber(
          contact.phoneNumber);
      final isSuccess = norm != null;
      dispatchedAlerts.add(
        SmsDeliveryRecord(
          recipientName: contact.name,
          phoneNumber: contact.phoneNumber,
          status: isSuccess
              ? SmsDeliveryStatus.submitted
              : SmsDeliveryStatus.failed,
          timestamp: timestamp,
          incidentId: incidentId,
          errorMessage: isSuccess ? null : 'Invalid phone number',
        ),
      );
    }
    return List.from(dispatchedAlerts);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('Comprehensive 15-Step End-to-End System Audit & Persistence Flow',
      () async {
    // ---------------------------------------------------------
    // Step 1: Initialize System & Launch
    // ---------------------------------------------------------
    final mockSms = MockTestSmsService();
    var authProvider = AuthProvider();
    var safetyProvider = SafetyProvider(smsService: mockSms);
    var themeProvider = ThemeProvider();

    // ---------------------------------------------------------
    // Step 2: Register user or Sign in using Demo Authentication
    // ---------------------------------------------------------
    final signedIn = await authProvider.signIn(
      'alex.mercer@safety.com',
      'Password123!',
    );
    expect(signedIn, isTrue);
    expect(authProvider.currentUser?.name, 'Alex Mercer');
    expect(authProvider.currentUser?.email, 'alex.mercer@safety.com');

    safetyProvider.initializeUser(authProvider.currentUser!.uid);
    await Future.delayed(const Duration(milliseconds: 50));

    // ---------------------------------------------------------
    // Step 3: Edit User Display Name & Username
    // ---------------------------------------------------------
    final profileUpdated = await authProvider.updateProfile(
      username: 'alex_mercer_prime',
      name: 'Alexander J. Mercer',
      email: 'alex.mercer@safety.com',
      phone: '+1 555-0199',
    );
    expect(profileUpdated, isTrue);

    // ---------------------------------------------------------
    // Step 4: Verify Changed Name Appears Immediately
    // ---------------------------------------------------------
    expect(authProvider.currentUser?.name, 'Alexander J. Mercer');
    expect(authProvider.currentUser?.username, 'alex_mercer_prime');

    // ---------------------------------------------------------
    // Step 5: Add a New Emergency Contact (for an isolated user or active user)
    // ---------------------------------------------------------
    // First, let's remove 1 demo contact to stay under limit of 5
    final initialContacts = safetyProvider.contacts;
    expect(initialContacts.length, 5);
    final removed = await safetyProvider.removeContact(initialContacts.last.id);
    expect(removed, isTrue);
    await Future.delayed(const Duration(milliseconds: 30));
    expect(safetyProvider.contacts.length, 4);

    final contactAdded = await safetyProvider.addNewContact(
      name: 'Marcus Vance',
      phoneNumber: '+1 555-8888',
      relationship: 'Friend',
    );
    expect(contactAdded, isTrue);
    await Future.delayed(const Duration(milliseconds: 30));
    expect(safetyProvider.contacts.length, 5);
    expect(
        safetyProvider.contacts.any((c) => c.name == 'Marcus Vance'), isTrue);

    // ---------------------------------------------------------
    // Step 6: Edit the Contact's Name and Phone Number
    // ---------------------------------------------------------
    final marcus =
        safetyProvider.contacts.firstWhere((c) => c.name == 'Marcus Vance');
    final editedContact = marcus.copyWith(
      name: 'Marcus Vance Jr.',
      phoneNumber: '+1 555-8899',
      relationship: 'Sibling',
    );
    final contactEdited = await safetyProvider.editContact(editedContact);
    expect(contactEdited, isTrue);
    await Future.delayed(const Duration(milliseconds: 30));

    // ---------------------------------------------------------
    // Step 7: Verify Changes Reflected Everywhere
    // ---------------------------------------------------------
    final refreshedMarcus =
        safetyProvider.contacts.firstWhere((c) => c.id == marcus.id);
    expect(refreshedMarcus.name, 'Marcus Vance Jr.');
    expect(refreshedMarcus.phoneNumber, '+1 555-8899');
    expect(refreshedMarcus.relationship, 'Sibling');

    // Toggle theme to dark mode
    await themeProvider.toggleTheme(true);
    expect(themeProvider.isDarkMode, isTrue);

    // ---------------------------------------------------------
    // Step 8: Restart Application (Simulate fresh launch & instances)
    // ---------------------------------------------------------
    safetyProvider.dispose();
    authProvider.dispose();
    themeProvider.dispose();

    final newAuth = AuthProvider();
    final newSafety = SafetyProvider(smsService: mockSms);
    final newTheme = ThemeProvider();

    await newAuth.restoreSession();
    expect(newAuth.isAuthenticated, isTrue);

    // ---------------------------------------------------------
    // Step 9: Verify Modified Profile and Contacts Persist
    // ---------------------------------------------------------
    expect(newAuth.currentUser?.name, 'Alexander J. Mercer');
    expect(newAuth.currentUser?.username, 'alex_mercer_prime');

    newSafety.initializeUser(newAuth.currentUser!.uid);
    await Future.delayed(const Duration(milliseconds: 50));

    final restoredContacts = newSafety.contacts;
    expect(restoredContacts.any((c) => c.name == 'Marcus Vance Jr.'), isTrue);
    expect(
        restoredContacts
            .firstWhere((c) => c.name == 'Marcus Vance Jr.')
            .phoneNumber,
        '+1 555-8899');

    // ---------------------------------------------------------
    // Step 10: Confirm SOS Alert with Automatic SMS
    // ---------------------------------------------------------
    final sosTriggered = await newSafety.triggerSOS(
      userName: newAuth.currentUser?.name,
    );
    expect(sosTriggered, isTrue);
    expect(newSafety.hasActiveAlert, isTrue);

    // ---------------------------------------------------------
    // Step 11: Verify Incident Record, Message Contents & Timeline
    // ---------------------------------------------------------
    final activeAlert = newSafety.activeAlert;
    expect(activeAlert, isNotNull);
    expect(activeAlert?.smsDeliveries.length, 5);

    // Verify Marcus received alert at his edited phone number
    final marcusSms = activeAlert?.smsDeliveries
        .firstWhere((s) => s.recipientName == 'Marcus Vance Jr.');
    expect(marcusSms?.phoneNumber, '+1 555-8899');
    expect(marcusSms?.status, SmsDeliveryStatus.submitted);

    // Check timeline logs
    expect(newSafety.logs.any((l) => l.action == 'SOS Activated'), isTrue);
    expect(newSafety.logs.any((l) => l.action == 'SOS SMS Sent'), isTrue);

    // Resolve SOS
    await newSafety.resolveActiveSOS();
    expect(newSafety.hasActiveAlert, isFalse);

    // ---------------------------------------------------------
    // Step 12: Delete a Contact and Verify Excluded from Next SOS
    // ---------------------------------------------------------
    final marcusId = refreshedMarcus.id;
    final deleted = await newSafety.removeContact(marcusId);
    expect(deleted, isTrue);
    await Future.delayed(const Duration(milliseconds: 30));

    expect(newSafety.contacts.any((c) => c.id == marcusId), isFalse);

    // Trigger second SOS
    await newSafety.triggerSOS(userName: newAuth.currentUser?.name);
    final alert2 = newSafety.activeAlert;
    expect(
        alert2?.smsDeliveries.any((s) => s.recipientName == 'Marcus Vance Jr.'),
        isFalse);
    await newSafety.resolveActiveSOS();

    // ---------------------------------------------------------
    // Step 13: Verify Theme and Preferences Restored
    // ---------------------------------------------------------
    expect(newTheme.isDarkMode, isTrue);

    // ---------------------------------------------------------
    // Step 14: Log Out and Verify Session Cleared
    // ---------------------------------------------------------
    newSafety.clearUserSession();
    await newAuth.signOut();
    expect(newAuth.isAuthenticated, isFalse);
    expect(newAuth.currentUser, isNull);

    // ---------------------------------------------------------
    // Step 15: Sign in Again and Verify Account-Specific Data
    // ---------------------------------------------------------
    // Log back in using the edited username!
    final reLoggedIn = await newAuth.signIn(
      'alex_mercer_prime',
      'Password123!',
    );
    expect(reLoggedIn, isTrue);
    expect(newAuth.currentUser?.name, 'Alexander J. Mercer');

    newSafety.initializeUser(newAuth.currentUser!.uid);
    await Future.delayed(const Duration(milliseconds: 50));
    expect(newSafety.contacts.length, 4);

    newSafety.dispose();
    newAuth.dispose();
    newTheme.dispose();
  });
}
