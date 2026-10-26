import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nova/providers/safety_provider.dart';
import 'package:nova/services/firestore_service.dart';
import 'package:nova/services/notification_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FirestoreService.resetCacheForTesting();
  });

  group('Fall Notification Tap & In-App Review Verification', () {
    test('NotificationService stream exposes onNotificationTapped events',
        () async {
      final notifService = NotificationService();
      expect(notifService.onNotificationTapped, isNotNull);
      notifService.dispose();
    });

    test(
        'SafetyProvider responds to fall notification payload and activates pending fall',
        () async {
      final safetyProvider = SafetyProvider();
      const userId = 'notif_user_1';
      safetyProvider.initializeUser(userId);

      expect(safetyProvider.activePendingFall, isNull);

      final event = await safetyProvider.fallDetectionService
          .triggerSimulatedFallTest(userId: userId);
      await Future.delayed(const Duration(milliseconds: 20));

      expect(safetyProvider.activePendingFall, isNotNull);
      expect(safetyProvider.activePendingFall!.id, equals(event.id));
      expect(safetyProvider.activePendingFall!.outcome,
          equals('PENDING_RESPONSE'));

      await safetyProvider.dismissActiveFallAsSafe();
      expect(safetyProvider.activePendingFall, isNull);

      safetyProvider.clearUserSession();
      safetyProvider.dispose();
    });

    test(
        'User confirming fall ("Request Help") clears pending fall and triggers SOS',
        () async {
      final safetyProvider = SafetyProvider();
      const userId = 'notif_user_help';
      safetyProvider.initializeUser(userId);

      await safetyProvider.fallDetectionService
          .triggerSimulatedFallTest(userId: userId);
      await Future.delayed(const Duration(milliseconds: 20));
      expect(safetyProvider.activePendingFall, isNotNull);

      await safetyProvider.confirmActiveFallHelp(userName: 'Alice');
      expect(safetyProvider.activePendingFall, isNull);
      expect(safetyProvider.hasActiveAlert, isTrue);

      await safetyProvider.resolveActiveSOS();
      safetyProvider.clearUserSession();
      safetyProvider.dispose();
    });
  });
}
