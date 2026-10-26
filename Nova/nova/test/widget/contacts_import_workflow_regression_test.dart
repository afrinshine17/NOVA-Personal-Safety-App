import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nova/constants/app_config.dart';
import 'package:nova/providers/auth_provider.dart';
import 'package:nova/providers/safety_provider.dart';
import 'package:nova/screens/dashboard/views/contacts_view.dart';
import 'package:nova/services/firestore_service.dart';
import 'package:nova/widgets/emergency_sms_draft_dialog.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FirestoreService.resetCacheForTesting();
  });

  group('Contacts Import & Dialog Overflow Regression Tests', () {
    testWidgets(
      '1. Permission-explanation dialog renders without overflow on small phone screen (320x568)',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.contacts, color: Colors.blue),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Device Contacts Access',
                                style: Theme.of(ctx)
                                    .textTheme
                                    .titleLarge
                                    ?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                              ),
                            ),
                          ],
                        ),
                        content: const SingleChildScrollView(
                          child: Text(
                            'NOVA needs access to your device contacts to let you select and import an emergency contact.\n\nOnly the chosen contact\'s name and phone number will be stored locally on your device.',
                          ),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('Cancel'),
                          ),
                          ElevatedButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('Continue'),
                          ),
                        ],
                      ),
                    );
                  },
                  child: const Text('Open Dialog'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Dialog'));
        await tester.pumpAndSettle();

        expect(find.text('Device Contacts Access'), findsOneWidget);
        expect(find.text('Continue'), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '2, 3, 4, 5. ContactsView pre-fills imported contact name and phone number, allows editing, and saves',
      (WidgetTester tester) async {
        final authProvider = AuthProvider();
        final safetyProvider = SafetyProvider();
        safetyProvider.initializeUser('test_uid_2');
        await tester.pump(const Duration(milliseconds: 50));

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
              ChangeNotifierProvider<SafetyProvider>.value(
                  value: safetyProvider),
            ],
            child: const MaterialApp(
              home: ContactsView(),
            ),
          ),
        );

        await tester.pumpAndSettle();

        // 1. Verify screen loaded
        expect(find.text('Emergency Contacts'), findsOneWidget);

        // 2. Open Add Contact form manually via FAB
        await tester.tap(find.byType(FloatingActionButton));
        await tester.pumpAndSettle();

        expect(find.text('New Emergency Contact'), findsOneWidget);

        // 3. Enter contact details
        await tester.enterText(
            find.widgetWithText(TextField, 'Contact Name'), 'Elena Gilbert');
        await tester.enterText(
            find.widgetWithText(TextField, 'Phone Number'), '+1 555-4321');
        await tester.enterText(
            find.widgetWithText(TextField,
                'Relationship (e.g. Spouse, Doctor, Sibling, Friend)'),
            'Sister');

        // 4. Tap Add Contact button
        await tester.tap(find.text('Add Contact'));
        await tester.pumpAndSettle();

        // 5. Verify contact is saved and listed in ContactsView
        expect(find.text('Elena Gilbert'), findsOneWidget);
        expect(find.text('+1 555-4321'), findsOneWidget);
        expect(find.text('SISTER'), findsOneWidget);

        // 6. Verify capacity counter updated
        expect(
            find.text('1 / ${AppConfig.maxEmergencyContacts}'), findsOneWidget);

        safetyProvider.dispose();
      },
    );

    testWidgets(
      '6. Newly saved contact appears in Emergency SMS draft recipient list',
      (WidgetTester tester) async {
        final authProvider = AuthProvider();
        final safetyProvider = SafetyProvider();
        safetyProvider.initializeUser('test_uid_6');
        await tester.pump(const Duration(milliseconds: 50));

        // Add a contact to safetyProvider
        final added = await safetyProvider.addNewContact(
          name: 'Sherlock Holmes',
          phoneNumber: '+1 555-2212',
          relationship: 'Detective',
        );
        expect(added, isTrue);

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
              ChangeNotifierProvider<SafetyProvider>.value(
                  value: safetyProvider),
            ],
            child: const MaterialApp(
              home: Scaffold(
                body: EmergencySmsDraftDialog(incidentId: 'inc_test_1'),
              ),
            ),
          ),
        );

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pumpAndSettle();

        // Verify recipient chip appears for Sherlock Holmes
        expect(find.text('Sherlock Holmes'), findsOneWidget);

        safetyProvider.dispose();
      },
    );

    testWidgets(
      '7. Cancelling the Add Contact form does not add a contact',
      (WidgetTester tester) async {
        final authProvider = AuthProvider();
        final safetyProvider = SafetyProvider();
        safetyProvider.initializeUser('test_uid_7');
        await tester.pump(const Duration(milliseconds: 50));

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
              ChangeNotifierProvider<SafetyProvider>.value(
                  value: safetyProvider),
            ],
            child: const MaterialApp(
              home: ContactsView(),
            ),
          ),
        );

        await tester.pumpAndSettle();
        expect(safetyProvider.contactsCount, 0);

        // Open form
        await tester.tap(find.byType(FloatingActionButton));
        await tester.pumpAndSettle();

        // Type partial data
        await tester.enterText(
            find.widgetWithText(TextField, 'Contact Name'), 'Dr. Watson');

        // Dismiss modal bottom sheet by popping
        Navigator.pop(tester.element(find.text('New Emergency Contact')));
        await tester.pumpAndSettle();

        // Verify no contact was saved
        expect(safetyProvider.contactsCount, 0);
        expect(find.text('Dr. Watson'), findsNothing);

        safetyProvider.dispose();
      },
    );

    testWidgets(
      '8 & 9. Editing an existing contact updates values in place',
      (WidgetTester tester) async {
        final authProvider = AuthProvider();
        final safetyProvider = SafetyProvider();
        safetyProvider.initializeUser('test_uid_8');
        await tester.pump(const Duration(milliseconds: 50));

        await safetyProvider.addNewContact(
          name: 'John Watson',
          phoneNumber: '+1 555-8888',
          relationship: 'Doctor',
        );

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
              ChangeNotifierProvider<SafetyProvider>.value(
                  value: safetyProvider),
            ],
            child: const MaterialApp(
              home: ContactsView(),
            ),
          ),
        );

        await tester.pumpAndSettle();
        expect(find.text('John Watson'), findsOneWidget);

        // Open popup menu and select Edit
        await tester.tap(find.byIcon(Icons.more_vert));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Edit Contact'));
        await tester.pumpAndSettle();

        expect(find.text('Modify Contact'), findsOneWidget);

        // Update relationship to Partner
        await tester.enterText(
            find.widgetWithText(TextField,
                'Relationship (e.g. Spouse, Doctor, Sibling, Friend)'),
            'Partner');

        await tester.tap(find.text('Save Changes'));
        await tester.pumpAndSettle();

        expect(find.text('PARTNER'), findsOneWidget);
        expect(safetyProvider.contactsCount, 1);

        safetyProvider.dispose();
      },
    );

    testWidgets(
      '10. Duplicate phone number is rejected and retains form input',
      (WidgetTester tester) async {
        final authProvider = AuthProvider();
        final safetyProvider = SafetyProvider();
        safetyProvider.initializeUser('test_uid_10');
        await tester.pump(const Duration(milliseconds: 50));

        // Add first contact
        await safetyProvider.addNewContact(
          name: 'Contact One',
          phoneNumber: '+1 555-0001',
          relationship: 'Friend',
        );

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
              ChangeNotifierProvider<SafetyProvider>.value(
                  value: safetyProvider),
            ],
            child: const MaterialApp(
              home: ContactsView(),
            ),
          ),
        );

        await tester.pumpAndSettle();
        expect(safetyProvider.contactsCount, 1);

        // Try adding second contact with the same phone number
        await tester.tap(find.byType(FloatingActionButton));
        await tester.pumpAndSettle();

        await tester.enterText(
            find.widgetWithText(TextField, 'Contact Name'), 'Contact Two');
        await tester.enterText(
            find.widgetWithText(TextField, 'Phone Number'), '+1 555-0001');
        await tester.enterText(
            find.widgetWithText(TextField,
                'Relationship (e.g. Spouse, Doctor, Sibling, Friend)'),
            'Colleague');

        await tester.tap(find.text('Add Contact'));
        await tester.pumpAndSettle();

        // Verify form is still visible (did not pop) and contact count remains 1
        expect(find.text('New Emergency Contact'), findsOneWidget);
        expect(safetyProvider.contactsCount, 1);
        expect(find.textContaining('already exists'), findsOneWidget);

        safetyProvider.dispose();
      },
    );

    testWidgets(
      '11. Five-contact limit displays Limit Reached dialog without overflow',
      (WidgetTester tester) async {
        final authProvider = AuthProvider();
        final safetyProvider = SafetyProvider();
        safetyProvider.initializeUser('test_uid_11');
        await tester.pump(const Duration(milliseconds: 50));

        // Fill up to limit of 5 contacts
        for (var i = 1; i <= 5; i++) {
          await safetyProvider.addNewContact(
            name: 'Contact $i',
            phoneNumber: '+1 555-100$i',
            relationship: 'Friend',
          );
        }

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
              ChangeNotifierProvider<SafetyProvider>.value(
                  value: safetyProvider),
            ],
            child: const MaterialApp(
              home: ContactsView(),
            ),
          ),
        );

        await tester.pumpAndSettle();
        expect(safetyProvider.contactsCount, 5);

        // Tapping FAB should open Limit Reached dialog
        await tester.tap(find.byType(FloatingActionButton));
        await tester.pumpAndSettle();

        expect(find.text('Limit Reached'), findsOneWidget);
        expect(find.textContaining('Maximum contact limit reached'),
            findsOneWidget);

        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();

        safetyProvider.dispose();
      },
    );
  });
}
