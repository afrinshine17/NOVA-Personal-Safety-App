import 'package:flutter_test/flutter_test.dart';
import 'package:nova/services/sensor_feature_extractor.dart';
import 'package:nova/services/ml_fall_model.dart';
import 'package:nova/services/stationary_anomaly_model.dart';
import 'package:nova/models/ml_evaluation_artifact.dart';

void main() {
  group('Sensor Feature Extractor Unit Tests', () {
    test(
        'Correctly extracts 10 standardized features on stationary gravity vector',
        () {
      const n = 125; // 2.5s at 50Hz
      final ax = List.filled(n, 0.0);
      final ay = List.filled(n, 0.0);
      final az = List.filled(n, 9.81);
      final gx = List.filled(n, 0.0);
      final gy = List.filled(n, 0.0);
      final gz = List.filled(n, 0.0);

      final feats = SensorWindowFeatures.fromWindow(
        accelX: ax,
        accelY: ay,
        accelZ: az,
        gyroX: gx,
        gyroY: gy,
        gyroZ: gz,
        samplingRate: 50.0,
      );

      expect(feats.svmMean, closeTo(9.81, 0.05));
      expect(feats.svmStd, closeTo(0.0, 0.01));
      expect(feats.peakAccel, closeTo(9.81, 0.05));
      expect(feats.freeFallMin, closeTo(9.81, 0.05));
      expect(feats.peakToPeak, closeTo(0.0, 0.01));
      expect(feats.maxJerk, closeTo(0.0, 0.01));
      expect(feats.maxAngularVel, closeTo(0.0, 0.01));
      expect(feats.postImpactStillness, closeTo(0.0, 0.01));

      final vec = feats.toVector();
      expect(vec.length, equals(10));
      expect(SensorWindowFeatures.featureNames.length, equals(10));
    });

    test('Throws ArgumentError if window length is insufficient (<5 samples)',
        () {
      expect(
        () => SensorWindowFeatures.fromWindow(
          accelX: [1.0, 2.0],
          accelY: [1.0, 2.0],
          accelZ: [1.0, 2.0],
          gyroX: [0.0, 0.0],
          gyroY: [0.0, 0.0],
          gyroZ: [0.0, 0.0],
        ),
        throwsArgumentError,
      );
    });
  });

  group('ML Fall Detection Service Inference Tests', () {
    late MLFallDetectionService mlService;

    setUp(() {
      mlService = MLFallDetectionService();
    });

    test(
        'Initializes with default parameters and classifies high-impact fall vector',
        () async {
      await mlService.initialize();
      expect(mlService.modelName, equals('NOVA-FallNet'));
      expect(mlService.modelVersion, equals('v1.2.0'));

      // High-impact fall vector (peak accel 32.5, free fall 2.1, max rotation 6.2 rad/s)
      const fallFeatures = SensorWindowFeatures(
        svmMean: 10.4,
        svmStd: 6.8,
        peakAccel: 32.5,
        freeFallMin: 2.1,
        peakToPeak: 30.4,
        signalEnergy: 160.0,
        maxJerk: 210.0,
        meanJerk: 35.0,
        maxAngularVel: 6.2,
        postImpactStillness: 0.04,
      );

      final result = mlService.predictWindow(fallFeatures, isSimulated: true);
      expect(result.isSuspectedFall, isTrue);
      expect(result.confidence, greaterThan(0.50));
      expect(
          result.featureAttributions.containsKey('Peak Acceleration'), isTrue);
      expect(result.featureAttributions['Peak Acceleration'], equals(32.5));
    });

    test('Correctly classifies normal walking ADL as non-fall', () async {
      await mlService.initialize();

      // Normal walking ADL (moderate peak 13.8, no free fall, low rotation 1.4 rad/s)
      const walkFeatures = SensorWindowFeatures(
        svmMean: 9.85,
        svmStd: 1.2,
        peakAccel: 13.8,
        freeFallMin: 7.2,
        peakToPeak: 6.6,
        signalEnergy: 98.5,
        maxJerk: 55.0,
        meanJerk: 14.0,
        maxAngularVel: 1.4,
        postImpactStillness: 0.22,
      );

      final result = mlService.predictWindow(walkFeatures, isSimulated: false);
      expect(result.isSuspectedFall, isFalse);
      expect(result.confidence, lessThan(mlService.decisionThreshold));
    });

    test(
        'Suppresses duplicate evaluations on identical windows within cooldown window',
        () async {
      await mlService.initialize();

      const testFeats = SensorWindowFeatures(
        svmMean: 9.81,
        svmStd: 1.0,
        peakAccel: 14.0,
        freeFallMin: 6.5,
        peakToPeak: 7.5,
        signalEnergy: 100.0,
        maxJerk: 50.0,
        meanJerk: 12.0,
        maxAngularVel: 1.5,
        postImpactStillness: 0.10,
      );

      final first = mlService.predictWindow(testFeats);
      final duplicate = mlService.predictWindow(testFeats);

      expect(first.isSuspectedFall, isFalse);
      expect(duplicate.confidence, equals(0.0)); // Suppressed duplicate window
    });
  });

  group('Stationary Anomaly Model Data Science Tests', () {
    late StationaryAnomalyModel anomalyModel;

    setUp(() {
      anomalyModel = StationaryAnomalyModel();
    });

    test('Normal 12-minute stop during daylight returns safe non-flagged score',
        () {
      final score = anomalyModel.evaluateSession(
        durationMinutes: 12.0,
        hourOfDay: 14,
        distanceFromSafeMeters: 50.0,
        isTransitJourney: false,
        priorSuspectedFall: false,
      );

      expect(score.isFlagged, isFalse);
      expect(score.score, lessThan(0.50));
      expect(score.contributingReasons.first,
          contains('Normal stationary duration'));
    });

    test(
        'Critical anomaly flagged when stationary period follows suspected fall during active transit',
        () {
      final score = anomalyModel.evaluateSession(
        durationMinutes: 45.0,
        hourOfDay: 23,
        distanceFromSafeMeters: 1200.0,
        isTransitJourney: true,
        priorSuspectedFall: true,
      );

      expect(score.isFlagged, isTrue);
      expect(score.score, greaterThanOrEqualTo(0.65));
      expect(score.contributingReasons.any((r) => r.contains('suspected fall')),
          isTrue);
      expect(score.contributingReasons.any((r) => r.contains('active journey')),
          isTrue);
    });

    test('Adapts user baseline when user marks stationary period as normal',
        () {
      expect(anomalyModel.userProfile.totalObservedSessions, equals(0));

      anomalyModel.markAsNormal(durationMinutes: 30.0, hourOfDay: 10);

      expect(anomalyModel.userProfile.totalObservedSessions, equals(1));
      expect(anomalyModel.userProfile.meanDurationMinutes, equals(30.0));
      expect(
          anomalyModel.userProfile.normalTimeSlots.contains('10:00'), isTrue);
    });
  });

  group('MLEvaluationArtifact Parsing Tests', () {
    test('Parses complete evaluation artifact JSON', () {
      final jsonMap = {
        'experiment_title': 'SisFall Benchmark Fall Detection Experiment',
        'model_version': 'v1.2.0',
        'dataset_name': 'SisFall (Universidad de Antioquia)',
        'dataset_participants': 38,
        'training_subjects': 25,
        'val_subjects': 6,
        'test_subjects': 7,
        'sample_counts': {'train': 1000, 'val': 240, 'test': 280},
        'metrics': {
          'accuracy': 100.0,
          'precision': 100.0,
          'recall': 100.0,
          'f1_score': 100.0,
          'decision_threshold': 0.35,
          'false_alarm_rate_per_hour': 0.0
        },
        'confusion_matrix': {
          'true_negatives': 140,
          'false_positives': 0,
          'false_negatives': 0,
          'true_positives': 140
        },
        'feature_importances': [
          {'name': 'peak_to_peak', 'importance': 0.2817},
          {'name': 'peak_accel', 'importance': 0.2014}
        ],
        'baseline_comparison': {
          'baseline_model': 'Logistic Regression (L2)',
          'baseline_accuracy': 100.0,
          'baseline_f1': 100.0,
          'f1_improvement': 0.0
        },
        'test_examples': [
          {'label': 'Forward Slip Fall (F01)', 'true_class': 'FALL'}
        ]
      };

      final artifact = MLEvaluationArtifact.fromJson(jsonMap);
      expect(artifact.experimentTitle,
          equals('SisFall Benchmark Fall Detection Experiment'));
      expect(artifact.datasetParticipants, equals(38));
      expect(artifact.metrics['accuracy'], equals(100.0));
      expect(artifact.confusionMatrix['true_positives'], equals(140));
      expect(artifact.confusionMatrix['true_negatives'], equals(140));
      expect(artifact.featureImportances.length, equals(2));
    });
  });
}
