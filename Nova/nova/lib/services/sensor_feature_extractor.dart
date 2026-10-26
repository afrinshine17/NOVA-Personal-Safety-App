import 'dart:math';

/// Extracted 10-feature window representation for 3-axis accelerometer and gyroscope streams.
/// Guarantees exact numerical parity with Python training in `ml/features.py`.
class SensorWindowFeatures {
  final double svmMean;
  final double svmStd;
  final double peakAccel;
  final double freeFallMin;
  final double peakToPeak;
  final double signalEnergy;
  final double maxJerk;
  final double meanJerk;
  final double maxAngularVel;
  final double postImpactStillness;

  const SensorWindowFeatures({
    required this.svmMean,
    required this.svmStd,
    required this.peakAccel,
    required this.freeFallMin,
    required this.peakToPeak,
    required this.signalEnergy,
    required this.maxJerk,
    required this.meanJerk,
    required this.maxAngularVel,
    required this.postImpactStillness,
  });

  /// Feature names in canonical ordering matching FEATURE_NAMES in Python
  static const List<String> featureNames = [
    'svm_mean',
    'svm_std',
    'peak_accel',
    'free_fall_min',
    'peak_to_peak',
    'signal_energy',
    'max_jerk',
    'mean_jerk',
    'max_angular_vel',
    'post_impact_stillness',
  ];

  /// Exports feature values as an ordered vector matching the training pipeline.
  List<double> toVector() {
    return [
      svmMean,
      svmStd,
      peakAccel,
      freeFallMin,
      peakToPeak,
      signalEnergy,
      maxJerk,
      meanJerk,
      maxAngularVel,
      postImpactStillness,
    ];
  }

  Map<String, double> toMap() {
    return {
      'svm_mean': svmMean,
      'svm_std': svmStd,
      'peak_accel': peakAccel,
      'free_fall_min': freeFallMin,
      'peak_to_peak': peakToPeak,
      'signal_energy': signalEnergy,
      'max_jerk': maxJerk,
      'mean_jerk': meanJerk,
      'max_angular_vel': maxAngularVel,
      'post_impact_stillness': postImpactStillness,
    };
  }

  /// Extracts the 10 standardized features from accelerometer and gyroscope series.
  factory SensorWindowFeatures.fromWindow({
    required List<double> accelX,
    required List<double> accelY,
    required List<double> accelZ,
    required List<double> gyroX,
    required List<double> gyroY,
    required List<double> gyroZ,
    double samplingRate = 50.0,
  }) {
    final n = accelX.length;
    if (n < 5) {
      throw ArgumentError('Window too short for feature extraction: n=$n');
    }

    // 1. Signal Magnitude Vector (SVM) for acceleration
    final svmAccel = List<double>.generate(n, (i) {
      final ax = accelX[i];
      final ay = accelY[i];
      final az = accelZ[i];
      return sqrt(ax * ax + ay * ay + az * az);
    });

    // 2. Signal Magnitude Vector for gyroscope
    final svmGyro = List<double>.generate(n, (i) {
      final gx = gyroX[i];
      final gy = gyroY[i];
      final gz = gyroZ[i];
      return sqrt(gx * gx + gy * gy + gz * gz);
    });

    // 3. Basic statistics
    final sumAccel = svmAccel.reduce((a, b) => a + b);
    final meanAccel = sumAccel / n;

    var sumSqDiff = 0.0;
    var minAccel = svmAccel[0];
    var maxAccel = svmAccel[0];
    var sumEnergy = 0.0;

    for (final val in svmAccel) {
      final diff = val - meanAccel;
      sumSqDiff += diff * diff;
      if (val < minAccel) minAccel = val;
      if (val > maxAccel) maxAccel = val;
      sumEnergy += val * val;
    }

    final stdAccel = sqrt(sumSqDiff / n);
    final peakToPeak = maxAccel - minAccel;
    final signalEnergy = sumEnergy / n;

    // 4. Jerk (rate of change)
    final dt = samplingRate > 0 ? (1.0 / samplingRate) : 0.02;
    var maxJerkVal = 0.0;
    var sumJerk = 0.0;
    final jerkCount = n - 1;

    for (int i = 1; i < n; i++) {
      final jerk = (svmAccel[i] - svmAccel[i - 1]).abs() / dt;
      if (jerk > maxJerkVal) maxJerkVal = jerk;
      sumJerk += jerk;
    }
    final meanJerkVal = jerkCount > 0 ? (sumJerk / jerkCount) : 0.0;

    // 5. Angular velocity peak
    var maxGyro = svmGyro[0];
    for (final g in svmGyro) {
      if (g > maxGyro) maxGyro = g;
    }

    // 6. Post-impact stillness (variance in final 30% of window)
    final stillnessStart = (n * 0.70).toInt();
    final postWindow = svmAccel.sublist(stillnessStart);
    var postStillnessVar = 0.0;
    if (postWindow.length > 1) {
      final postMean = postWindow.reduce((a, b) => a + b) / postWindow.length;
      var postSqDiff = 0.0;
      for (final p in postWindow) {
        final d = p - postMean;
        postSqDiff += d * d;
      }
      postStillnessVar = postSqDiff / postWindow.length;
    }

    return SensorWindowFeatures(
      svmMean: _round4(meanAccel),
      svmStd: _round4(stdAccel),
      peakAccel: _round4(maxAccel),
      freeFallMin: _round4(minAccel),
      peakToPeak: _round4(peakToPeak),
      signalEnergy: _round4(signalEnergy),
      maxJerk: _round4(maxJerkVal),
      meanJerk: _round4(meanJerkVal),
      maxAngularVel: _round4(maxGyro),
      postImpactStillness: _round4(postStillnessVar),
    );
  }

  static double _round4(double val) {
    return (val * 10000.0).roundToDouble() / 10000.0;
  }
}
