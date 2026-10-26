import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nova/providers/auth_provider.dart';
import 'package:nova/providers/safety_provider.dart';
import 'package:nova/providers/theme_provider.dart';
import 'package:nova/screens/auth/login_screen.dart';
import 'package:nova/screens/dashboard/dashboard_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
      'E2E Flow: Login with Quick Fill opens Dashboard with Alex Mercer',
      (tester) async {
    final auth = AuthProvider();
    final safety = SafetyProvider();
    final theme = ThemeProvider();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: theme),
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider.value(value: safety),
        ],
        child: const MaterialApp(
          home: LoginScreen(),
        ),
      ),
    );

    expect(find.text('Login Portal'), findsOneWidget);
    expect(find.text('Quick Fill'), findsOneWidget);

    // Tap Quick Fill
    await tester.tap(find.text('Quick Fill'));
    await tester.pumpAndSettle();

    // Verify fields populated
    expect(find.text('alex.mercer@safety.com'), findsOneWidget);

    // Ensure Sign In button is visible in SingleChildScrollView
    await tester.ensureVisible(find.text('Sign In'));
    await tester.pumpAndSettle();

    // Tap Sign In
    await tester.tap(find.text('Sign In'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 300));

    // Verify user is authenticated
    expect(auth.isAuthenticated, isTrue);
    expect(auth.currentUser?.name, 'Alex Mercer');

    // Clean up timers
    safety.dispose();
    auth.dispose();
    await tester.pump(const Duration(milliseconds: 100));
  });

  testWidgets(
      'E2E Flow: Dashboard renders 4 navigation tabs and switches views',
      (tester) async {
    final auth = AuthProvider();
    final safety = SafetyProvider();
    final theme = ThemeProvider();

    await tester.runAsync(() async {
      await auth.signIn('alex.mercer@safety.com', 'Password123!');
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: theme),
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider.value(value: safety),
        ],
        child: const MaterialApp(
          home: DashboardScreen(),
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 300));

    // Verify Welcome card shows Alex Mercer
    expect(find.text('Alex Mercer'), findsOneWidget);
    expect(find.text('SECURE'), findsOneWidget);

    // 4 Bottom Navigation tabs
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Contacts'), findsOneWidget);
    expect(find.text('Activity'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);

    // Switch to Contacts tab
    await tester.tap(find.byIcon(Icons.contacts_outlined));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Emergency Contacts Capacity'), findsOneWidget);

    // Switch to Activity tab
    await tester.tap(find.byIcon(Icons.history_outlined));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Activity Timeline'), findsOneWidget);

    // Switch to Settings tab
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Settings & Preferences'), findsOneWidget);
    expect(find.text('v1.0.0+1'), findsOneWidget);

    // Clean up timers
    safety.dispose();
    auth.dispose();
    await tester.pump(const Duration(milliseconds: 100));
  });
}
