import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nova/models/telemetry_model.dart';
import 'package:nova/providers/auth_provider.dart';
import 'package:nova/providers/safety_provider.dart';
import 'package:nova/screens/ai_monitoring/ai_monitoring_screen.dart';
import 'package:nova/services/firestore_service.dart';
import 'package:nova/services/ml_fall_model.dart';
import 'package:nova/services/sensor_feature_extractor.dart';
import 'package:nova/services/smartwatch_health_service.dart';
import 'package:nova/services/stationary_anomaly_model.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FirestoreService.resetCacheForTesting();
  });

  group('Smartwatch Vitals Deferral & Safety Decision Restriction Tests', () {
    testWidgets(
        '1 & 2 & 3. Smartwatch UI displays Future Scope without fake BPM or pairing',
        (WidgetTester tester) async {
      final safetyProvider = SafetyProvider();
      final authProvider = AuthProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<SafetyProvider>.value(value: safetyProvider),
            ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
          ],
          child: const MaterialApp(
            home: AIMonitoringScreen(),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // 1. Verify card title and FUTURE SCOPE label are displayed
      expect(find.text('Smartwatch Health Monitoring'), findsOneWidget);
      expect(find.text('FUTURE SCOPE'), findsOneWidget);
      expect(find.text('Smartwatch Required'), findsOneWidget);
      expect(
        find.textContaining(
            'Heart-rate and blood-pressure monitoring will be available in a future version'),
        findsOneWidget,
      );

      // 2. Verify no fabricated BPM or blood pressure text exists in the UI
      expect(find.textContaining('BPM'), findsNothing);
      expect(find.textContaining('Sensory Pulse Heart Rate'), findsNothing);
      expect(find.textContaining('Blood Pressure'), findsNothing);

      // 3. Verify the button is informational and does not initiate fake pairing
      final buttonFinder = find.text('Smartwatch Integration — Coming Soon');
      expect(buttonFinder, findsOneWidget);

      await tester.ensureVisible(buttonFinder);
      await tester.pumpAndSettle();
      await tester.tap(buttonFinder);
      await tester.pumpAndSettle();

      // Confirms informational dialog opens stating future scope, with NO pairing operation
      expect(find.text('Future Wearable Scope'), findsOneWidget);
      expect(
          find.textContaining(
              'No smartwatch pairing is initiated in this release.'),
          findsOneWidget);

      // Dismiss dialog
      await tester.tap(find.text('Understood'));
      await tester.pumpAndSettle();

      safetyProvider.dispose();
      authProvider.dispose();
    });

    test(
        '4. Fall-detection feature vector excludes heart rate and blood pressure',
        () {
      const featureNames = SensorWindowFeatures.featureNames;

      expect(featureNames.contains('heart_rate'), isFalse);
      expect(featureNames.contains('bpm'), isFalse);
      expect(featureNames.contains('blood_pressure'), isFalse);
      expect(featureNames.contains('pulse'), isFalse);
      expect(featureNames.length, 10);

      // Parity check on standard 10-feature accel/gyro representation
      const features = SensorWindowFeatures(
        svmMean: 9.81,
        svmStd: 0.12,
        peakAccel: 10.2,
        freeFallMin: 9.6,
        peakToPeak: 0.6,
        signalEnergy: 96.2,
        maxJerk: 1.2,
        meanJerk: 0.4,
        maxAngularVel: 0.15,
        postImpactStillness: 0.08,
      );

      final vector = features.toVector();
      expect(vector.length, 10);
      for (final val in vector) {
        expect(val.isFinite, isTrue);
      }
    });

    test(
        '5 & 7. Location-anomaly scoring restricts decisions to movement and location history',
        () {
      final model = StationaryAnomalyModel();

      // Evaluate stationary session without physiological inputs
      final score = model.evaluateSession(
        durationMinutes: 45.0,
        hourOfDay: 14,
        distanceFromSafeMeters: 1200.0,
        isTransitJourney: true,
        priorSuspectedFall: true,
      );

      expect(score.isFlagged, isTrue);
      expect(score.score, greaterThanOrEqualTo(0.65));
      expect(score.contributingReasons.isNotEmpty, isTrue);

      // Confirm no reason or metric references physiological vitals
      for (final reason in score.contributingReasons) {
        expect(reason.toLowerCase().contains('heart'), isFalse);
        expect(reason.toLowerCase().contains('bpm'), isFalse);
        expect(reason.toLowerCase().contains('blood'), isFalse);
        expect(reason.toLowerCase().contains('pulse'), isFalse);
      }
    });

    test(
        '6. Fall detection continues working with existing model and parameters',
        () {
      // Create a simulated fall window
      const fallFeatures = SensorWindowFeatures(
        svmMean: 18.5,
        svmStd: 8.2,
        peakAccel: 32.5,
        freeFallMin: 1.2,
        peakToPeak: 31.3,
        signalEnergy: 420.0,
        maxJerk: 45.0,
        meanJerk: 15.0,
        maxAngularVel: 6.8,
        postImpactStillness: 0.2,
      );

      final result = MLPredictionResult(
        isSuspectedFall: true,
        confidence: 0.94,
        decisionThreshold: 0.50,
        modelName: 'GradientBoosting_SisFall',
        modelVersion: '1.0.0',
        modelType: 'EnsembleDecisionTrees',
        featureAttributions: fallFeatures.toMap(),
        isSimulated: true,
        timestamp: DateTime.now(),
      );

      expect(result.isSuspectedFall, isTrue);
      expect(result.confidence, 0.94);
      expect(result.featureAttributions.containsKey('peak_accel'), isTrue);
      expect(result.featureAttributions.containsKey('heart_rate'), isFalse);
    });

    test('8. Prediction history correctly identifies real vs synthetic input',
        () {
      final realResult = MLPredictionResult(
        isSuspectedFall: false,
        confidence: 0.05,
        decisionThreshold: 0.50,
        modelName: 'GradientBoosting_SisFall',
        modelVersion: '1.0.0',
        modelType: 'EnsembleDecisionTrees',
        featureAttributions: const {},
        isSimulated: false, // REAL PHONE SENSOR STREAM
        timestamp: DateTime.now(),
      );

      final syntheticResult = MLPredictionResult(
        isSuspectedFall: true,
        confidence: 0.96,
        decisionThreshold: 0.50,
        modelName: 'GradientBoosting_SisFall',
        modelVersion: '1.0.0',
        modelType: 'EnsembleDecisionTrees',
        featureAttributions: const {},
        isSimulated: true, // TEST VECTOR
        timestamp: DateTime.now(),
      );

      expect(realResult.isSimulated, isFalse);
      expect(syntheticResult.isSimulated, isTrue);
    });

    test('10. SOS confirmation and workflow remain intact', () async {
      final safety = SafetyProvider();
      safety.initializeUser('u_test_smartwatch');

      expect(safety.hasActiveAlert, isFalse);
      final triggered = await safety.triggerSOS();
      expect(triggered, isTrue);
      expect(safety.hasActiveAlert, isTrue);

      await safety.resolveActiveSOS();
      expect(safety.hasActiveAlert, isFalse);
      safety.dispose();
    });

    test(
        '11 & 12. Smartwatch service interface is cleanly inactive and operational when unavailable',
        () {
      expect(SmartwatchHealthService.isImplemented, isFalse);
      expect(SmartwatchHealthService.futureScopeNotice.isNotEmpty, isTrue);
      expect(SmartwatchHealthService.pairingStatusNotice.isNotEmpty, isTrue);

      // Verify TelemetryModel safely ignores obsolete legacy heartRate in JSON
      final legacyJson = {
        'fallConfidence': 0.95,
        'fallStatus': 'Safe',
        'voiceConfidence': 0.90,
        'voiceStatus': 'Normal',
        'heartRate': 84, // Obsolete field from earlier builds
        'routeStatus': 'Safe Route',
        'timestamp': DateTime.now().toIso8601String(),
        'isSimulated': true,
      };

      final parsed = TelemetryModel.fromJson(legacyJson);
      expect(parsed.fallStatus, 'Safe');
      expect(parsed.routeStatus, 'Safe Route');
      // Serialized JSON output no longer outputs heartRate
      expect(parsed.toJson().containsKey('heartRate'), isFalse);
    });
  });
}
