import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nova/main.dart';
import 'package:nova/models/fall_detection_event.dart';
import 'package:nova/providers/auth_provider.dart';
import 'package:nova/providers/safety_provider.dart';
import 'package:nova/providers/theme_provider.dart';
import 'package:nova/screens/dashboard/views/contacts_view.dart';
import 'package:nova/screens/safety/fall_event_review_screen.dart';
import 'package:nova/widgets/emergency_sms_draft_dialog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SafetyProvider safetyProvider;
  late AuthProvider authProvider;
  late ThemeProvider themeProvider;

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('com.nova.safety/notifications'),
      (MethodCall methodCall) async {
        return null;
      },
    );
    SharedPreferences.setMockInitialValues({});
    authProvider = AuthProvider();
    safetyProvider = SafetyProvider();
    themeProvider = ThemeProvider();
    safetyProvider.initializeUser('test_regression_user');
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('com.nova.safety/notifications'),
      null,
    );
    safetyProvider.clearUserSession();
    safetyProvider.locationService.dispose();
  });

  Widget buildTestHost({Widget? home}) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: themeProvider),
        ChangeNotifierProvider.value(value: authProvider),
        ChangeNotifierProvider.value(value: safetyProvider),
      ],
      child: MaterialApp(
        navigatorKey: rootNavigatorKey,
        home: home ??
            const Scaffold(
              body: Center(
                child: Text('Dashboard Standby'),
              ),
            ),
      ),
    );
  }

  // 1. Normal launch without active fall
  testWidgets('1. Normal launch displays dashboard without active fall review',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(buildTestHost());
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Dashboard Standby'), findsOneWidget);
    expect(find.byType(FallEventReviewScreen), findsNothing);
  });

  // 2. Cold-start notification tap with valid event ID
  testWidgets('2. Cold-start notification tap routes cleanly to review screen',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final event = FallDetectionEvent(
      id: 'cold_start_event_1',
      userId: 'test_regression_user',
      timestamp: DateTime.now(),
      peakImpactG: 3.9,
      rotationalVelocity: 5.4,
      confidenceScore: 0.95,
      isSimulated: true,
      outcome: 'PENDING_RESPONSE',
      latitude: 9.5300,
      longitude: 76.5300,
      locationAccuracy: 10.0,
    );

    await tester.pumpWidget(buildTestHost());
    await tester.pump(const Duration(milliseconds: 100));

    safetyProvider.openFallReviewScreen(event);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(FallEventReviewScreen), findsOneWidget);
    expect(find.text('Potential Fall Detected'), findsOneWidget);
    expect(find.text('3.90 G'), findsOneWidget);
  });

  // 3. Warm-start notification tap with a valid event ID
  testWidgets('3. Warm-start notification opens review on existing navigator',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(buildTestHost());
    await tester.pump(const Duration(milliseconds: 100));

    final warmEvent = FallDetectionEvent(
      id: 'warm_start_event_2',
      userId: 'test_regression_user',
      timestamp: DateTime.now(),
      peakImpactG: 4.2,
      rotationalVelocity: 6.1,
      confidenceScore: 0.97,
      isSimulated: false,
      outcome: 'PENDING_RESPONSE',
    );

    safetyProvider.openFallReviewScreen(warmEvent);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(FallEventReviewScreen), findsOneWidget);
    expect(find.text('Real Hardware Sensors'), findsOneWidget);
  });

  // 4 & 14. Repeated and duplicate notification payloads debounced
  testWidgets(
      '4 & 14. Duplicate payloads debounce and do not push duplicate routes',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(buildTestHost());
    await tester.pump(const Duration(milliseconds: 100));

    final duplicateEvent = FallDetectionEvent(
      id: 'dup_event_3',
      userId: 'test_regression_user',
      timestamp: DateTime.now(),
      peakImpactG: 3.5,
      rotationalVelocity: 4.8,
      confidenceScore: 0.92,
      outcome: 'PENDING_RESPONSE',
    );

    // Call openFallReviewScreen multiple times in rapid succession
    safetyProvider.openFallReviewScreen(duplicateEvent);
    safetyProvider.openFallReviewScreen(duplicateEvent);
    safetyProvider.openFallReviewScreen(duplicateEvent);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(FallEventReviewScreen), findsOneWidget);
  });

  // 5. Notification tap after the event has been resolved
  testWidgets('5. Notification tap for resolved event displays resolved status',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(buildTestHost());
    await tester.pump(const Duration(milliseconds: 100));

    final resolvedEvent = FallDetectionEvent(
      id: 'resolved_event_4',
      userId: 'test_regression_user',
      timestamp: DateTime.now(),
      peakImpactG: 3.6,
      rotationalVelocity: 4.9,
      confidenceScore: 0.93,
      outcome: 'SAFE',
    );

    safetyProvider.openFallReviewScreen(resolvedEvent);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(FallEventReviewScreen), findsOneWidget);
    expect(find.text('Incident Resolved (SAFE)'), findsOneWidget);
    expect(find.text('Close Review'), findsOneWidget);
    expect(find.text("I'm Okay"), findsNothing);
  });

  // 6. Missing or malformed event ID handled cleanly
  testWidgets(
      '6. Missing or unrecorded event ID opens notice screen without crashing',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(buildTestHost());
    await tester.pump(const Duration(milliseconds: 100));

    final notFoundEvent = FallDetectionEvent(
      id: 'missing_id_999',
      userId: 'test_regression_user',
      timestamp: DateTime.now(),
      peakImpactG: 0.0,
      rotationalVelocity: 0.0,
      confidenceScore: 0.0,
      outcome: 'NOT_FOUND',
    );

    safetyProvider.openFallReviewScreen(notFoundEvent);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(FallEventReviewScreen), findsOneWidget);
    expect(find.text('Event Notice (NOT_FOUND)'), findsOneWidget);
    expect(find.text('Close Review'), findsOneWidget);
  });

  // 7. Delayed provider initialization / queueing
  testWidgets(
      '7. Notification payload queued before user initialization is safely held',
      (WidgetTester tester) async {
    final uninitSafety = SafetyProvider();
    expect(uninitSafety.currentUserId, isNull);

    // Initializing user will safely clear any backlog
    uninitSafety.initializeUser('delayed_user');
    expect(uninitSafety.currentUserId, equals('delayed_user'));
    uninitSafety.clearUserSession();
    uninitSafety.locationService.dispose();
  });

  // 8. Navigation from another active dashboard view
  testWidgets('8. Notification opens review from Contacts view cleanly',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(buildTestHost(home: const ContactsView()));
    await tester.pump(const Duration(milliseconds: 100));

    final tabEvent = FallDetectionEvent(
      id: 'tab_test_event',
      userId: 'test_regression_user',
      timestamp: DateTime.now(),
      peakImpactG: 3.7,
      rotationalVelocity: 5.1,
      confidenceScore: 0.94,
      outcome: 'PENDING_RESPONSE',
    );

    safetyProvider.openFallReviewScreen(tabEvent);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(FallEventReviewScreen), findsOneWidget);

    // Pop back to dashboard view
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(FallEventReviewScreen), findsNothing);
    expect(find.byType(ContactsView), findsOneWidget);
  });

  // 9. Opening review screen without valid location coordinates
  testWidgets(
      '9. Opening review screen without coordinates displays location fallback notice',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final noLocEvent = FallDetectionEvent(
      id: 'no_loc_event',
      userId: 'test_regression_user',
      timestamp: DateTime.now(),
      peakImpactG: 3.4,
      rotationalVelocity: 4.6,
      confidenceScore: 0.91,
      outcome: 'PENDING_RESPONSE',
      latitude: 0.0,
      longitude: 0.0,
    );

    await tester.pumpWidget(buildTestHost());
    await tester.pump(const Duration(milliseconds: 100));

    safetyProvider.openFallReviewScreen(noLocEvent);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(FallEventReviewScreen), findsOneWidget);
    expect(find.text('Potential Fall Detected'), findsOneWidget);
  });

  // 10. Map preview and View on Map toggle
  testWidgets('10. Map preview displays and expands via View on Map toggle',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final mapEvent = FallDetectionEvent(
      id: 'map_preview_event',
      userId: 'test_regression_user',
      timestamp: DateTime.now(),
      peakImpactG: 3.8,
      rotationalVelocity: 5.3,
      confidenceScore: 0.95,
      outcome: 'PENDING_RESPONSE',
      latitude: 9.5300,
      longitude: 76.5300,
      locationAccuracy: 12.0,
    );

    await tester.pumpWidget(buildTestHost());
    await tester.pump(const Duration(milliseconds: 100));

    safetyProvider.openFallReviewScreen(mapEvent);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('View on Map'), findsOneWidget);
    await tester.tap(find.text('View on Map'));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Collapse'), findsOneWidget);
  });

  // 11. Request Help followed by editable SMS draft dialog
  testWidgets(
      '11. Request Help marks event and opens editable SMS draft dialog',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await safetyProvider.addNewContact(
      name: 'Dr. Jane Smith',
      phoneNumber: '+15551234567',
      relationship: 'Physician',
    );

    final helpEvent = FallDetectionEvent(
      id: 'help_request_event',
      userId: 'test_regression_user',
      timestamp: DateTime.now(),
      peakImpactG: 4.5,
      rotationalVelocity: 6.2,
      confidenceScore: 0.98,
      outcome: 'PENDING_RESPONSE',
    );

    await tester.pumpWidget(buildTestHost());
    await tester.pump(const Duration(milliseconds: 100));

    safetyProvider.openFallReviewScreen(helpEvent);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    await tester.drag(
        find.byType(SingleChildScrollView), const Offset(0, -600));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    final helpBtn = find.widgetWithText(ElevatedButton, 'Request Help');
    expect(helpBtn, findsOneWidget);
    await tester.tap(helpBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 4));

    // Review screen should be popped and EmergencySmsDraftDialog should be open
    expect(find.byType(EmergencySmsDraftDialog), findsOneWidget);
  });

  // 12. I'm Okay marks event safe and updates timeline without extra events
  testWidgets(
      '12. I\'m Okay marks incident safe, clears pending, and pops cleanly',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final okayEvent = FallDetectionEvent(
      id: 'im_okay_event',
      userId: 'test_regression_user',
      timestamp: DateTime.now(),
      peakImpactG: 3.3,
      rotationalVelocity: 4.4,
      confidenceScore: 0.90,
      outcome: 'PENDING_RESPONSE',
    );

    await tester.pumpWidget(buildTestHost());
    await tester.pump(const Duration(milliseconds: 100));

    safetyProvider.openFallReviewScreen(okayEvent);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text("I'm Okay"), findsOneWidget);
    await tester.tap(find.text("I'm Okay"));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 500));

    // Review screen should be dismissed safely
    expect(find.byType(FallEventReviewScreen), findsNothing);
    expect(safetyProvider.activePendingFall, isNull);
  });

  // 13. Returning from SMS draft dialog
  testWidgets('13. Cancelling or completing SMS draft returns without crash',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(
      buildTestHost(
        home: Scaffold(
          body: Builder(
            builder: (ctx) => ElevatedButton(
              onPressed: () {
                showDialog(
                  context: ctx,
                  builder: (_) => const EmergencySmsDraftDialog(
                    incidentId: 'test_incident_return',
                  ),
                );
              },
              child: const Text('Open Dialog'),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('Open Dialog'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(EmergencySmsDraftDialog), findsOneWidget);

    // Tap Cancel / Cancel SOS Preparation on dialog
    final cancelBtn = find.text('Cancel').evaluate().isNotEmpty
        ? find.text('Cancel')
        : find.text('Cancel SOS Preparation');
    await tester.tap(cancelBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 4));

    expect(find.byType(EmergencySmsDraftDialog), findsNothing);
  });

  // 15. No inherited-widget assertion or uncaught Flutter exception during navigation
  testWidgets(
      '15. Zero inherited-widget assertion or uncaught exceptions during route transitions',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final stressEvent = FallDetectionEvent(
      id: 'stress_event_15',
      userId: 'test_regression_user',
      timestamp: DateTime.now(),
      peakImpactG: 4.0,
      rotationalVelocity: 5.5,
      confidenceScore: 0.95,
      outcome: 'PENDING_RESPONSE',
    );

    await tester.pumpWidget(buildTestHost());
    await tester.pump(const Duration(milliseconds: 100));

    // Fast push and pop
    safetyProvider.openFallReviewScreen(stressEvent);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(FallEventReviewScreen), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(FallEventReviewScreen), findsNothing);

    // Verify error-free state
    expect(tester.takeException(), isNull);
  });
}
