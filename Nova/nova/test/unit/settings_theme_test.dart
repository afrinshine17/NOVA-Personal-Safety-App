import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nova/providers/theme_provider.dart';
import 'package:nova/providers/safety_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Settings and Theme Unit Tests', () {
    test('ThemeProvider toggles light and dark theme mode and persists choice',
        () async {
      final themeProvider = ThemeProvider();
      expect(themeProvider.isDarkMode, isFalse);
      expect(themeProvider.themeMode, ThemeMode.light);

      await themeProvider.toggleTheme(true);
      expect(themeProvider.isDarkMode, isTrue);
      expect(themeProvider.themeMode, ThemeMode.dark);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('nova_dark_mode_enabled'), isTrue);

      await themeProvider.toggleTheme(false);
      expect(themeProvider.isDarkMode, isFalse);
      expect(themeProvider.themeMode, ThemeMode.light);
    });

    test(
        'SafetyProvider toggles smart detection, safety push notices, and auto SMS',
        () async {
      final safetyProvider = SafetyProvider();
      await Future.delayed(const Duration(milliseconds: 50));

      expect(safetyProvider.emergencyTriggerEnabled, isTrue);
      await safetyProvider.toggleEmergencyTrigger(false);
      expect(safetyProvider.emergencyTriggerEnabled, isFalse);
      expect(
          safetyProvider.telemetryService.smartFallDetectionEnabled, isFalse);

      expect(safetyProvider.notificationsEnabled, isTrue);
      await safetyProvider.toggleNotifications(false);
      expect(safetyProvider.notificationsEnabled, isFalse);

      expect(safetyProvider.autoSmsAlertsEnabled, isTrue);
      await safetyProvider.toggleAutoSmsAlerts(false);
      expect(safetyProvider.autoSmsAlertsEnabled, isFalse);

      safetyProvider.dispose();
    });
  });
}
