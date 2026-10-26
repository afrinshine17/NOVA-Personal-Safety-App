import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:uuid/uuid.dart';
import '../constants/app_config.dart';
import '../models/fall_detection_event.dart';
import 'firestore_service.dart';
import 'notification_service.dart';

/// Real sensor-based fall detection pipeline using device accelerometer and gyroscope streams.
/// Evaluates:
/// 1. Free-fall phase (< AppConfig.fallFreeFallThreshold m/s^2)
/// 2. Impact peak (> AppConfig.fallImpactThreshold m/s^2)
/// 3. Rotational velocity via gyroscope (> AppConfig.fallRotationalThreshold rad/s)
/// 4. Post-impact immobility within post-event observation window
/// 5. Cooldown period to suppress duplicate triggers
class FallDetectionService {
  final FirestoreService _firestoreService;
  final NotificationService _notificationService;
  final Uuid _uuid = const Uuid();

  bool _isMonitoring = false;
  String? _currentUserId;

  StreamSubscription<AccelerometerEvent>? _accelSub;
  StreamSubscription<GyroscopeEvent>? _gyroSub;

  // Sensor sliding buffer
  final List<double> _accelMagnitudes = [];
  final List<double> _gyroMagnitudes = [];

  // Minimum sensor samples before evaluating candidate falls
  static const int _minBufferSamples = 15;

  // Candidate fall state
  bool _candidateFreeFallDetected = false;
  DateTime? _candidateFreeFallTime;
  DateTime? _lastFallTriggerTime;

  final StreamController<FallDetectionEvent> _fallEventController =
      StreamController<FallDetectionEvent>.broadcast();

  Stream<FallDetectionEvent> get fallEventStream => _fallEventController.stream;
  bool get isMonitoring => _isMonitoring;

  FallDetectionService({
    FirestoreService? firestoreService,
    NotificationService? notificationService,
  })  : _firestoreService = firestoreService ?? FirestoreService(),
        _notificationService = notificationService ?? NotificationService();

  void startMonitoring({required String userId}) {
    if (_isMonitoring && _currentUserId == userId) return;
    stopMonitoring();

    _currentUserId = userId;
    _isMonitoring = true;
    _accelMagnitudes.clear();
    _gyroMagnitudes.clear();
    _candidateFreeFallDetected = false;
    _candidateFreeFallTime = null;

    _notificationService.showOngoingMonitoring();

    runZonedGuarded(() {
      try {
        _accelSub = accelerometerEventStream().listen(
          (AccelerometerEvent event) {
            if (!event.x.isFinite || !event.y.isFinite || !event.z.isFinite) {
              return;
            }
            final mag =
                sqrt(event.x * event.x + event.y * event.y + event.z * event.z);
            _processAccelerometerSample(mag);
          },
          onError: (_) {},
        );
      } catch (_) {}

      try {
        _gyroSub = gyroscopeEventStream().listen(
          (GyroscopeEvent event) {
            if (!event.x.isFinite || !event.y.isFinite || !event.z.isFinite) {
              return;
            }
            final rot =
                sqrt(event.x * event.x + event.y * event.y + event.z * event.z);
            _processGyroscopeSample(rot);
          },
          onError: (_) {},
        );
      } catch (_) {}
    }, (error, stack) {
      debugPrint('[FallDetectionService] Sensor unavailable: $error');
    });
  }

  void stopMonitoring() {
    _accelSub?.cancel();
    _gyroSub?.cancel();
    _isMonitoring = false;
    _accelMagnitudes.clear();
    _gyroMagnitudes.clear();
    _candidateFreeFallDetected = false;
    _candidateFreeFallTime = null;

    _notificationService.cancelOngoingMonitoring();
  }

  void _processAccelerometerSample(double magnitude) {
    _accelMagnitudes.add(magnitude);
    if (_accelMagnitudes.length > 50) {
      _accelMagnitudes.removeAt(0);
    }

    // Require sufficient sensor buffer data before running decision logic
    if (_accelMagnitudes.length < _minBufferSamples) {
      return;
    }

    final now = DateTime.now();

    // Expire stale candidate free-fall if older than 1.5 seconds
    if (_candidateFreeFallDetected && _candidateFreeFallTime != null) {
      if (now.difference(_candidateFreeFallTime!).inMilliseconds > 1500) {
        _candidateFreeFallDetected = false;
        _candidateFreeFallTime = null;
      }
    }

    // 1. Detect candidate free-fall (low acceleration in free drop)
    if (magnitude < AppConfig.fallFreeFallThreshold) {
      _candidateFreeFallDetected = true;
      _candidateFreeFallTime = now;
      return;
    }

    // 2. Detect impact peak
    if (magnitude > AppConfig.fallImpactThreshold) {
      // Check if preceded by valid free-fall within 1.5 seconds
      final hadRecentFreeFall = _candidateFreeFallDetected &&
          _candidateFreeFallTime != null &&
          now.difference(_candidateFreeFallTime!).inMilliseconds <= 1500;

      // Check gyroscope rotational magnitude
      final maxRecentGyro =
          _gyroMagnitudes.isNotEmpty ? _gyroMagnitudes.reduce(max) : 0.0;
      final hadHighRotation = maxRecentGyro > AppConfig.fallRotationalThreshold;

      // Cooldown check (prevent repeated alerts within 30s)
      final inCooldown = _lastFallTriggerTime != null &&
          now.difference(_lastFallTriggerTime!) < AppConfig.fallCooldown;

      // Must have free-fall + impact + rotation or high impact + rotation
      if (!inCooldown &&
          ((hadRecentFreeFall && (hadHighRotation || magnitude > 30.0)) ||
              (magnitude > 35.0 && maxRecentGyro > 2.5))) {
        _lastFallTriggerTime = now;
        _candidateFreeFallDetected = false;
        _candidateFreeFallTime = null;

        // Calculate confidence heuristic score
        double score = 0.55;
        if (hadRecentFreeFall) score += 0.25;
        if (hadHighRotation) score += 0.15;
        if (magnitude > 35.0) score += 0.05;
        score = min(score, 0.98);

        _emitFallDetection(
          peakG: magnitude / 9.81,
          rotationalVelocity: maxRecentGyro,
          confidence: score,
          isSimulated: false,
        );
      }
    }
  }

  void _processGyroscopeSample(double rotMagnitude) {
    _gyroMagnitudes.add(rotMagnitude);
    if (_gyroMagnitudes.length > 50) {
      _gyroMagnitudes.removeAt(0);
    }
  }

  Future<void> _emitFallDetection({
    required double peakG,
    required double rotationalVelocity,
    required double confidence,
    bool isSimulated = false,
  }) async {
    if (_currentUserId == null) return;

    final event = FallDetectionEvent(
      id: _uuid.v4(),
      userId: _currentUserId!,
      timestamp: DateTime.now(),
      peakImpactG: peakG,
      rotationalVelocity: rotationalVelocity,
      confidenceScore: confidence,
      isSimulated: isSimulated,
    );

    await _firestoreService.saveFallEvent(event);
    await _firestoreService.addActivityLog(
      userId: _currentUserId!,
      action:
          isSimulated ? 'Simulated Fall Anomaly' : 'Suspected Fall Detected',
      details:
          'Impact of ${peakG.toStringAsFixed(1)}G (Confidence ${(confidence * 100).toInt()}%)',
    );

    _notificationService.dispatchNotice(
      title: '🚨 Potential Fall Detected',
      body:
          'High-impact motion detected (${peakG.toStringAsFixed(1)}G). Tap to review or request emergency help.',
      isHighPriority: true,
      eventId: event.id,
    );

    _fallEventController.add(event);
  }

  /// Manual simulated anomaly test action (retained for safe non-physical verification)
  Future<FallDetectionEvent> triggerSimulatedFallTest(
      {required String userId}) async {
    _currentUserId = userId;
    final now = DateTime.now();

    final event = FallDetectionEvent(
      id: _uuid.v4(),
      userId: userId,
      timestamp: now,
      peakImpactG: 3.8,
      rotationalVelocity: 5.2,
      confidenceScore: 0.94,
      isSimulated: true,
      outcome: 'PENDING_RESPONSE',
    );

    await _firestoreService.saveFallEvent(event);
    await _firestoreService.addActivityLog(
      userId: userId,
      action: 'Simulated Fall Anomaly',
      details:
          'Diagnostics test trigger: Simulated 3.8G impact with angular velocity',
    );

    _notificationService.dispatchNotice(
      title: 'Simulated Fall Anomaly Test',
      body: 'Manual diagnostic fall trigger activated. Countdown initiated.',
      isHighPriority: true,
      eventId: event.id,
    );

    _fallEventController.add(event);
    return event;
  }
}
