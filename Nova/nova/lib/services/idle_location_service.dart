import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:uuid/uuid.dart';
import '../constants/app_config.dart';
import '../models/idle_location_record.dart';
import 'location_service.dart';
import 'firestore_service.dart';

/// Service that monitors device position and motion sensors to detect when
/// the user remains stationary at a location for more than the configured
/// idle threshold (default: 5 minutes, AppConfig.idleLocationThreshold).
class IdleLocationService {
  final FirestoreService _firestoreService;
  final LocationService _locationService;
  final Uuid _uuid = const Uuid();

  bool _isMonitoring = false;
  String? _currentUserId;

  // Tracking state
  SafetyLocation? _anchorLocation;
  DateTime? _stationaryStartTime;
  bool _thresholdExceededRecorded = false;
  String? _currentSessionId;
  double _lastMotionConfidence = 0.95;

  Timer? _evaluationTimer;
  StreamSubscription<UserAccelerometerEvent>? _accelerometerSubscription;

  // Stream of recorded idle sessions
  final StreamController<IdleLocationRecord> _idleEventController =
      StreamController<IdleLocationRecord>.broadcast();

  Stream<IdleLocationRecord> get idleEventStream => _idleEventController.stream;
  bool get isMonitoring => _isMonitoring;
  SafetyLocation? get anchorLocation => _anchorLocation;
  DateTime? get stationaryStartTime => _stationaryStartTime;

  IdleLocationService({
    FirestoreService? firestoreService,
    LocationService? locationService,
  })  : _firestoreService = firestoreService ?? FirestoreService(),
        _locationService = locationService ?? LocationService();

  void startMonitoring({required String userId}) {
    if (_isMonitoring && _currentUserId == userId) return;
    stopMonitoring();

    _currentUserId = userId;
    _isMonitoring = true;
    _stationaryStartTime = DateTime.now();
    _thresholdExceededRecorded = false;
    _currentSessionId = _uuid.v4();

    // Subscribe to accelerometer motion events
    runZonedGuarded(() {
      try {
        _accelerometerSubscription = userAccelerometerEventStream().listen(
          (UserAccelerometerEvent event) {
            final mag =
                (event.x * event.x + event.y * event.y + event.z * event.z);
            if (mag >
                (AppConfig.motionStillnessThreshold *
                    AppConfig.motionStillnessThreshold)) {
              _lastMotionConfidence = 0.2;
            } else {
              _lastMotionConfidence = 0.95;
            }
          },
          onError: (_) {},
        );
      } catch (_) {
        _lastMotionConfidence = 0.8;
      }
    }, (error, stack) {
      _lastMotionConfidence = 0.8;
    });

    // Periodic evaluation timer (every 15 seconds)
    _evaluationTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      _evaluateStationaryState();
    });
  }

  void stopMonitoring() {
    _evaluationTimer?.cancel();
    _accelerometerSubscription?.cancel();
    _isMonitoring = false;
    _anchorLocation = null;
    _stationaryStartTime = null;
    _thresholdExceededRecorded = false;
    _currentSessionId = null;
  }

  /// Evaluates current GPS fix against anchor position
  Future<void> _evaluateStationaryState() async {
    if (!_isMonitoring || _currentUserId == null) return;

    try {
      final currentLoc = await _locationService.getCurrentLocation();
      final now = DateTime.now();

      if (_anchorLocation == null) {
        _anchorLocation = currentLoc;
        _stationaryStartTime = now;
        return;
      }

      // Calculate distance between current location and anchor
      final distance = Geolocator.distanceBetween(
        _anchorLocation!.latitude,
        _anchorLocation!.longitude,
        currentLoc.latitude,
        currentLoc.longitude,
      );

      // Account for accuracy noise
      final effectiveThreshold = AppConfig.stationaryDistanceMeters +
          (currentLoc.accuracy > 0 ? (currentLoc.accuracy * 0.5) : 10.0);

      if (distance <= effectiveThreshold && _lastMotionConfidence >= 0.5) {
        // Stationary state continues
        final duration = now.difference(_stationaryStartTime!);

        if (duration >= AppConfig.idleLocationThreshold) {
          if (!_thresholdExceededRecorded) {
            _thresholdExceededRecorded = true;

            final record = IdleLocationRecord(
              id: _currentSessionId!,
              userId: _currentUserId!,
              sessionStartTime: _stationaryStartTime!,
              thresholdExceededTime: now,
              sessionEndTime: null,
              totalStationaryDuration: duration,
              latitude: _anchorLocation!.latitude,
              longitude: _anchorLocation!.longitude,
              accuracy: _anchorLocation!.accuracy,
              source: _anchorLocation!.isDemoFallback
                  ? 'DEMO_FALLBACK'
                  : 'LIVE_GPS',
              motionConfidence: _lastMotionConfidence,
              isLive: !_anchorLocation!.isDemoFallback,
              anomalyClassification: null,
            );

            await _firestoreService.saveIdleLocation(record);
            await _firestoreService.addActivityLog(
              userId: _currentUserId!,
              action: 'Stationary Period Detected',
              details:
                  'Device stationary for ${duration.inMinutes}m at [${_anchorLocation!.latitude.toStringAsFixed(4)}, ${_anchorLocation!.longitude.toStringAsFixed(4)}]',
            );

            _idleEventController.add(record);
          } else {
            // Update ongoing session record duration
            final updatedRecord = IdleLocationRecord(
              id: _currentSessionId!,
              userId: _currentUserId!,
              sessionStartTime: _stationaryStartTime!,
              thresholdExceededTime:
                  _stationaryStartTime!.add(AppConfig.idleLocationThreshold),
              sessionEndTime: null,
              totalStationaryDuration: duration,
              latitude: _anchorLocation!.latitude,
              longitude: _anchorLocation!.longitude,
              accuracy: _anchorLocation!.accuracy,
              source: _anchorLocation!.isDemoFallback
                  ? 'DEMO_FALLBACK'
                  : 'LIVE_GPS',
              motionConfidence: _lastMotionConfidence,
              isLive: !_anchorLocation!.isDemoFallback,
              anomalyClassification: null,
            );
            await _firestoreService.saveIdleLocation(updatedRecord);
          }
        }
      } else {
        // Movement resumed beyond threshold
        if (_thresholdExceededRecorded && _currentSessionId != null) {
          final totalDuration = now.difference(_stationaryStartTime!);
          final closedRecord = IdleLocationRecord(
            id: _currentSessionId!,
            userId: _currentUserId!,
            sessionStartTime: _stationaryStartTime!,
            thresholdExceededTime:
                _stationaryStartTime!.add(AppConfig.idleLocationThreshold),
            sessionEndTime: now,
            totalStationaryDuration: totalDuration,
            latitude: _anchorLocation!.latitude,
            longitude: _anchorLocation!.longitude,
            accuracy: _anchorLocation!.accuracy,
            source:
                _anchorLocation!.isDemoFallback ? 'DEMO_FALLBACK' : 'LIVE_GPS',
            motionConfidence: 0.2,
            isLive: !_anchorLocation!.isDemoFallback,
          );
          await _firestoreService.saveIdleLocation(closedRecord);
          await _firestoreService.addActivityLog(
            userId: _currentUserId!,
            action: 'Movement Resumed',
            details:
                'Stationary session concluded after ${totalDuration.inMinutes} minutes',
          );
        }

        // Reset stationary anchor to new location
        _anchorLocation = currentLoc;
        _stationaryStartTime = now;
        _thresholdExceededRecorded = false;
        _currentSessionId = _uuid.v4();
      }
    } catch (e) {
      debugPrint('[IdleLocationService] evaluation error: $e');
    }
  }

  /// Deterministic trigger for testing stationary logic
  Future<IdleLocationRecord> simulateStationaryPeriod({
    required String userId,
    required double latitude,
    required double longitude,
    required Duration stationaryDuration,
    bool isDemo = true,
  }) async {
    final now = DateTime.now();
    final startTime = now.subtract(stationaryDuration);
    final id = _uuid.v4();

    final record = IdleLocationRecord(
      id: id,
      userId: userId,
      sessionStartTime: startTime,
      thresholdExceededTime: startTime.add(AppConfig.idleLocationThreshold),
      sessionEndTime: null,
      totalStationaryDuration: stationaryDuration,
      latitude: latitude,
      longitude: longitude,
      accuracy: 8.0,
      source: isDemo ? 'DEMO_FALLBACK' : 'LIVE_GPS',
      motionConfidence: 0.98,
      isLive: !isDemo,
      anomalyClassification: null,
    );

    await _firestoreService.saveIdleLocation(record);
    await _firestoreService.addActivityLog(
      userId: userId,
      action: 'Stationary Period Detected',
      details:
          'Device stationary for ${stationaryDuration.inMinutes}m at [${latitude.toStringAsFixed(4)}, ${longitude.toStringAsFixed(4)}]',
    );

    return record;
  }
}
