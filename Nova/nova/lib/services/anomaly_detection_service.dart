import 'dart:async';
import 'package:uuid/uuid.dart';
import '../constants/app_config.dart';
import '../models/anomaly_record.dart';
import '../models/idle_location_record.dart';
import 'firestore_service.dart';
import 'notification_service.dart';

/// Service analyzing stationary location records, movement history,
/// and fall telemetry to detect unusual inactivity and safety risks.
class AnomalyDetectionService {
  final FirestoreService _firestoreService;
  final NotificationService _notificationService;
  final Uuid _uuid = const Uuid();

  final StreamController<AnomalyRecord> _anomalyController =
      StreamController<AnomalyRecord>.broadcast();

  Stream<AnomalyRecord> get anomalyStream => _anomalyController.stream;

  AnomalyDetectionService({
    FirestoreService? firestoreService,
    NotificationService? notificationService,
  })  : _firestoreService = firestoreService ?? FirestoreService(),
        _notificationService = notificationService ?? NotificationService();

  /// Analyzes an idle location session against anomaly safety criteria
  Future<AnomalyRecord?> evaluateIdleLocationRecord({
    required IdleLocationRecord record,
    bool isActiveJourney = false,
  }) async {
    // Condition 1: Stationary duration exceeds 10 minutes during designated active journey
    if (isActiveJourney &&
        record.totalStationaryDuration >= AppConfig.activeJourneyMaxIdle) {
      final anomaly = AnomalyRecord(
        id: _uuid.v4(),
        userId: record.userId,
        timestamp: DateTime.now(),
        cause: 'EXTENDED_IDLE_ACTIVE_JOURNEY',
        severity: 'HIGH',
        explanation:
            'Stationary for ${record.totalStationaryDuration.inMinutes} minutes during an active safety journey.',
        latitude: record.latitude,
        longitude: record.longitude,
        duration: record.totalStationaryDuration,
      );

      await _recordAnomaly(anomaly);
      return anomaly;
    }

    // Condition 2: Prolonged stationary period (> 20 minutes)
    if (record.totalStationaryDuration >= const Duration(minutes: 20)) {
      final anomaly = AnomalyRecord(
        id: _uuid.v4(),
        userId: record.userId,
        timestamp: DateTime.now(),
        cause: 'PROLONGED_INACTIVITY',
        severity: 'MEDIUM',
        explanation:
            'Extended stationary period of ${record.totalStationaryDuration.inMinutes} minutes detected.',
        latitude: record.latitude,
        longitude: record.longitude,
        duration: record.totalStationaryDuration,
      );

      await _recordAnomaly(anomaly);
      return anomaly;
    }

    return null;
  }

  /// Evaluates post-fall inactivity anomaly
  Future<AnomalyRecord> evaluatePostFallInactivity({
    required String userId,
    required double latitude,
    required double longitude,
    required double impactG,
  }) async {
    final anomaly = AnomalyRecord(
      id: _uuid.v4(),
      userId: userId,
      timestamp: DateTime.now(),
      cause: 'POST_FALL_INACTIVITY',
      severity: 'CRITICAL',
      explanation:
          'Impact of ${impactG.toStringAsFixed(1)}G detected with subsequent device immobility and no user cancellation.',
      latitude: latitude,
      longitude: longitude,
    );

    await _recordAnomaly(anomaly);
    return anomaly;
  }

  Future<void> _recordAnomaly(AnomalyRecord anomaly) async {
    await _firestoreService.addAnomaly(anomaly);
    await _firestoreService.addActivityLog(
      userId: anomaly.userId,
      action: 'Safety Anomaly Flagged',
      details: '${anomaly.cause} (${anomaly.severity}): ${anomaly.explanation}',
    );

    _notificationService.dispatchNotice(
      title: 'Safety Anomaly Detected',
      body: anomaly.explanation,
      isHighPriority:
          anomaly.severity == 'HIGH' || anomaly.severity == 'CRITICAL',
    );

    _anomalyController.add(anomaly);
  }

  /// User confirms they are safe in response to an anomaly check
  Future<void> acknowledgeSafe(AnomalyRecord anomaly) async {
    final updated = anomaly.copyWith(
      userAcknowledged: true,
      userResponse: 'SAFE',
    );
    await _firestoreService.addAnomaly(updated);
    await _firestoreService.addActivityLog(
      userId: anomaly.userId,
      action: 'Safety Check Confirmed',
      details: 'User acknowledged safety check: "I\'m Safe"',
    );
  }
}
