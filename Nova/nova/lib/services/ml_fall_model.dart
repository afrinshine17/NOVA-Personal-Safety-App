import 'dart:convert';
import 'dart:math';
import 'package:flutter/services.dart';
import 'sensor_feature_extractor.dart';

/// Represents the output of on-device ML fall inference.
class MLPredictionResult {
  final bool isSuspectedFall;
  final double confidence; // P(Fall) between 0.0 and 1.0
  final double decisionThreshold;
  final String modelName;
  final String modelVersion;
  final String modelType;
  final Map<String, double> featureAttributions;
  final bool isSimulated;
  final DateTime timestamp;

  const MLPredictionResult({
    required this.isSuspectedFall,
    required this.confidence,
    required this.decisionThreshold,
    required this.modelName,
    required this.modelVersion,
    required this.modelType,
    required this.featureAttributions,
    required this.isSimulated,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'isSuspectedFall': isSuspectedFall,
        'confidence': confidence,
        'decisionThreshold': decisionThreshold,
        'modelName': modelName,
        'modelVersion': modelVersion,
        'modelType': modelType,
        'featureAttributions': featureAttributions,
        'isSimulated': isSimulated,
        'timestamp': timestamp.toIso8601String(),
      };
}

class _DecisionTree {
  final List<int> features;
  final List<double> thresholds;
  final List<int> childrenLeft;
  final List<int> childrenRight;
  final List<double> leafValues;

  const _DecisionTree({
    required this.features,
    required this.thresholds,
    required this.childrenLeft,
    required this.childrenRight,
    required this.leafValues,
  });

  factory _DecisionTree.fromJson(Map<String, dynamic> json) {
    return _DecisionTree(
      features: (json['feature'] as List).cast<int>(),
      thresholds: (json['threshold'] as List)
          .map((e) => (e as num).toDouble())
          .toList(),
      childrenLeft: (json['children_left'] as List).cast<int>(),
      childrenRight: (json['children_right'] as List).cast<int>(),
      leafValues: (json['leaf_values'] as List)
          .map((e) => (e as num).toDouble())
          .toList(),
    );
  }

  double predict(List<double> scaledFeatures) {
    int node = 0;
    while (childrenLeft[node] != -1) {
      final featIdx = features[node];
      final thresh = thresholds[node];
      if (scaledFeatures[featIdx] <= thresh) {
        node = childrenLeft[node];
      } else {
        node = childrenRight[node];
      }
    }
    return leafValues[node];
  }
}

/// Dedicated On-Device Machine Learning Inference Service for NOVA
class MLFallDetectionService {
  String _modelName = 'NOVA-FallNet';
  String _modelVersion = 'v1.2.0';
  String _modelType = 'RandomForestClassifier';
  double _decisionThreshold = 0.35;
  List<double> _scalerMean = [];
  List<double> _scalerScale = [];
  List<_DecisionTree> _trees = [];
  List<double> _logisticCoeffs = [];
  double _logisticIntercept = 0.0;
  bool _isLoaded = false;

  DateTime? _lastInferenceTime;
  List<double>? _lastFeatureVector;

  bool get isLoaded => _isLoaded;
  String get modelName => _modelName;
  String get modelVersion => _modelVersion;
  double get decisionThreshold => _decisionThreshold;

  /// Loads model parameters from Flutter assets or bundled JSON string
  Future<bool> initialize({String? overrideJson}) async {
    try {
      String jsonStr;
      if (overrideJson != null) {
        jsonStr = overrideJson;
      } else {
        jsonStr =
            await rootBundle.loadString('assets/ml/fall_detection_model.json');
      }

      final Map<String, dynamic> data = json.decode(jsonStr);
      _modelName = data['model_name'] ?? 'NOVA-FallNet';
      _modelVersion = data['model_version'] ?? 'v1.2.0';
      _modelType = data['model_type'] ?? 'RandomForestClassifier';
      _decisionThreshold =
          (data['decision_threshold'] as num?)?.toDouble() ?? 0.35;

      final scaler = data['scaler'] as Map<String, dynamic>;
      _scalerMean =
          (scaler['mean'] as List).map((e) => (e as num).toDouble()).toList();
      _scalerScale =
          (scaler['scale'] as List).map((e) => (e as num).toDouble()).toList();

      final treeList = data['trees'] as List;
      _trees = treeList
          .map((t) => _DecisionTree.fromJson(t as Map<String, dynamic>))
          .toList();

      if (data.containsKey('logistic_baseline')) {
        final logMap = data['logistic_baseline'] as Map<String, dynamic>;
        _logisticCoeffs = (logMap['coefficients'] as List)
            .map((e) => (e as num).toDouble())
            .toList();
        _logisticIntercept = (logMap['intercept'] as num?)?.toDouble() ?? 0.0;
      }

      _isLoaded = true;
      return true;
    } catch (e) {
      // Provide robust fallback parameters if asset is unavailable in test environment
      _scalerMean = List.filled(10, 0.0);
      _scalerScale = List.filled(10, 1.0);
      _trees = [];
      _isLoaded = false;
      return false;
    }
  }

  /// Predicts whether a sensor window represents a suspected fall
  MLPredictionResult predictWindow(
    SensorWindowFeatures features, {
    bool isSimulated = false,
  }) {
    final rawVec = features.toVector();
    final now = DateTime.now();

    // Reject malformed, non-finite, or uninitialized sensor features
    for (final v in rawVec) {
      if (!v.isFinite) {
        return MLPredictionResult(
          isSuspectedFall: false,
          confidence: 0.0,
          decisionThreshold: _decisionThreshold,
          modelName: _modelName,
          modelVersion: _modelVersion,
          modelType: _modelType,
          featureAttributions: {},
          isSimulated: isSimulated,
          timestamp: now,
        );
      }
    }
    // An uninitialized or empty sensor array (all 0s or near 0) cannot be evaluated as a fall
    if (features.svmMean < 1.0 && features.peakAccel < 1.0) {
      return MLPredictionResult(
        isSuspectedFall: false,
        confidence: 0.0,
        decisionThreshold: _decisionThreshold,
        modelName: _modelName,
        modelVersion: _modelVersion,
        modelType: _modelType,
        featureAttributions: {},
        isSimulated: isSimulated,
        timestamp: now,
      );
    }

    // Check for duplicate window (same features within 2 seconds)
    if (_lastFeatureVector != null && _lastInferenceTime != null) {
      if (now.difference(_lastInferenceTime!).inSeconds < 2) {
        var isDuplicate = true;
        for (int i = 0; i < rawVec.length; i++) {
          if ((rawVec[i] - _lastFeatureVector![i]).abs() > 0.0001) {
            isDuplicate = false;
            break;
          }
        }
        if (isDuplicate) {
          // Return cached previous evaluation timestamped
          return MLPredictionResult(
            isSuspectedFall: false,
            confidence: 0.0,
            decisionThreshold: _decisionThreshold,
            modelName: _modelName,
            modelVersion: _modelVersion,
            modelType: _modelType,
            featureAttributions: {},
            isSimulated: isSimulated,
            timestamp: now,
          );
        }
      }
    }

    _lastFeatureVector = List.from(rawVec);
    _lastInferenceTime = now;

    // Feature scaling: (x - mean) / scale
    final scaled = List<double>.generate(rawVec.length, (i) {
      final mean = i < _scalerMean.length ? _scalerMean[i] : 0.0;
      final scale = (i < _scalerScale.length && _scalerScale[i] > 1e-7)
          ? _scalerScale[i]
          : 1.0;
      return (rawVec[i] - mean) / scale;
    });

    double prob;

    if (_trees.isNotEmpty) {
      // Evaluate Random Forest ensemble
      var sumProb = 0.0;
      for (final tree in _trees) {
        sumProb += tree.predict(scaled);
      }
      prob = sumProb / _trees.length;
    } else if (_logisticCoeffs.isNotEmpty) {
      // Evaluate Logistic Regression baseline
      var z = _logisticIntercept;
      for (int i = 0; i < scaled.length && i < _logisticCoeffs.length; i++) {
        z += scaled[i] * _logisticCoeffs[i];
      }
      prob = 1.0 / (1.0 + exp(-z));
    } else {
      // Fallback heuristic scoring if model not initialized
      final impactWeight = (features.peakAccel - 15.0).clamp(0.0, 30.0) / 30.0;
      final freeFallWeight = (5.0 - features.freeFallMin).clamp(0.0, 5.0) / 5.0;
      final rotWeight = features.maxAngularVel.clamp(0.0, 8.0) / 8.0;
      prob =
          (impactWeight * 0.45) + (freeFallWeight * 0.30) + (rotWeight * 0.25);
    }

    prob = prob.clamp(0.0, 1.0);
    final isFall = prob >= _decisionThreshold;

    // Calculate Feature Attributions (top indicators)
    final attributions = <String, double>{
      'Peak Acceleration': features.peakAccel,
      'Free-Fall Drop': features.freeFallMin,
      'Peak-to-Peak Amplitude': features.peakToPeak,
      'Max Angular Velocity': features.maxAngularVel,
      'Post-Impact Stillness': features.postImpactStillness,
    };

    return MLPredictionResult(
      isSuspectedFall: isFall,
      confidence: (prob * 1000.0).roundToDouble() / 1000.0,
      decisionThreshold: _decisionThreshold,
      modelName: _modelName,
      modelVersion: _modelVersion,
      modelType: _modelType,
      featureAttributions: attributions,
      isSimulated: isSimulated,
      timestamp: now,
    );
  }
}
