import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nova/providers/auth_provider.dart';
import 'package:nova/providers/safety_provider.dart';
import 'package:nova/services/emergency_sms_service.dart';
import 'package:nova/services/firestore_service.dart';
import 'package:nova/widgets/emergency_sms_draft_dialog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SafetyProvider safetyProvider;
  late AuthProvider authProvider;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FirestoreService.resetCacheForTesting();
    safetyProvider = SafetyProvider(
      smsService: EmergencySmsService(isSimulatedMode: true),
    );
    authProvider = AuthProvider();
    safetyProvider.initializeUser('mock_uid_123');
  });

  tearDown(() {
    safetyProvider.locationService.dispose();
  });

  Widget createTestWidget({
    required Widget child,
    Size surfaceSize = const Size(360, 640),
  }) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<SafetyProvider>.value(value: safetyProvider),
        ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
      ],
      child: MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(size: surfaceSize),
          child: Scaffold(body: child),
        ),
      ),
    );
  }

  group('EmergencySmsDraftDialog Widget Tests', () {
    testWidgets(
        'renders on small phone screen (320x568) without horizontal overflow',
        (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        createTestWidget(
          child: const EmergencySmsDraftDialog(incidentId: 'test_inc_123'),
          surfaceSize: const Size(320, 568),
        ),
      );

      await tester.pumpAndSettle();

      // Verify no RenderFlex overflow
      expect(tester.takeException(), isNull);
      expect(find.text('Emergency SOS Dispatch'), findsOneWidget);
      expect(find.text('Editable Emergency SOS Message'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
    });

    testWidgets('checkboxes toggle individual contacts correctly',
        (tester) async {
      await tester.pumpWidget(
        createTestWidget(
          child: const EmergencySmsDraftDialog(incidentId: 'test_inc_456'),
        ),
      );

      await tester.pumpAndSettle();

      // All 5 initially selected (5/5)
      expect(find.text('Emergency Recipients (5/5)'), findsOneWidget);

      // Tap on first contact checkbox to deselect
      final firstCheckbox = find.byType(Checkbox).first;
      await tester.tap(firstCheckbox);
      await tester.pumpAndSettle();

      // Now 4 of 5 selected
      expect(find.text('Emergency Recipients (4/5)'), findsOneWidget);

      // Tap Deselect All
      expect(find.text('Select All'), findsOneWidget);
      await tester.tap(find.text('Select All'));
      await tester.pumpAndSettle();

      // Back to 5/5
      expect(find.text('Emergency Recipients (5/5)'), findsOneWidget);
      expect(find.text('Deselect All'), findsOneWidget);

      // Tap Deselect All
      await tester.tap(find.text('Deselect All'));
      await tester.pumpAndSettle();

      // 0/5 selected
      expect(find.text('Emergency Recipients (0/5)'), findsOneWidget);
    });

    testWidgets('Cancel button dismisses review without opening messages',
        (tester) async {
      bool cancelled = false;

      await tester.pumpWidget(
        createTestWidget(
          child: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (_) => EmergencySmsDraftDialog(
                    incidentId: 'test_cancel_789',
                    onCancel: () => cancelled = true,
                  ),
                );
              },
              child: const Text('Open Dialog'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Dialog'));
      await tester.pumpAndSettle();

      expect(find.text('Emergency SOS Dispatch'), findsOneWidget);

      // Tap Cancel
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(find.text('Emergency SOS Dispatch'), findsNothing);
      expect(cancelled, isTrue);
    });
  });
}
