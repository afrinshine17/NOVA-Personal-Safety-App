import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../constants/app_config.dart';
import '../models/emergency_contact_model.dart';
import '../models/incident_model.dart';
import '../models/activity_log_model.dart';
import '../models/telemetry_model.dart';
import '../models/sms_delivery_record.dart';
import '../models/idle_location_record.dart';
import '../models/anomaly_record.dart';
import '../models/fall_detection_event.dart';
import '../services/firestore_service.dart';
import '../services/location_service.dart';
import '../services/battery_service.dart';
import '../services/notification_service.dart';
import '../services/telemetry_service.dart';
import '../services/emergency_sms_service.dart';
import '../services/idle_location_service.dart';
import '../services/anomaly_detection_service.dart';
import '../services/fall_detection_service.dart';
import '../services/device_contacts_service.dart';
import '../services/sensor_feature_extractor.dart';
import '../services/ml_fall_model.dart';
import '../services/stationary_anomaly_model.dart';
import '../main.dart';
import '../screens/safety/fall_event_review_screen.dart';

class SafetyProvider extends ChangeNotifier {
  final FirestoreService _firestoreService = FirestoreService();
  final LocationService _locationService;
  final BatteryService _batteryService = BatteryService();
  final NotificationService _notificationService = NotificationService();
  final TelemetryService _telemetryService = TelemetryService();
  final EmergencySmsService _smsService;
  final IdleLocationService _idleLocationService;
  final AnomalyDetectionService _anomalyService = AnomalyDetectionService();
  final FallDetectionService _fallDetectionService = FallDetectionService();
  final DeviceContactsService _deviceContactsService = DeviceContactsService();
  final MLFallDetectionService _mlFallService = MLFallDetectionService();
  final StationaryAnomalyModel _stationaryAnomalyModel =
      StationaryAnomalyModel();

  MLPredictionResult? _latestMlPrediction;
  SensorWindowFeatures? _latestWindowFeatures;
  final List<MLPredictionResult> _predictionHistory = [];

  String? _currentUserId;

  // Contacts
  List<EmergencyContactModel> _contacts = [];
  bool _isContactsLoading = false;
  StreamSubscription<List<EmergencyContactModel>>? _contactsSubscription;

  // Incidents
  List<IncidentModel> _incidents = [];
  bool _isIncidentsLoading = false;
  StreamSubscription<List<IncidentModel>>? _incidentsSubscription;
  bool _isTriggeringSOS = false;

  // Activity Logs
  List<ActivityLogModel> _logs = [];
  bool _isLogsLoading = false;
  StreamSubscription<List<ActivityLogModel>>? _logsSubscription;

  // Idle Locations & Anomalies (Sections 5 & 6)
  List<IdleLocationRecord> _idleLocations = [];
  StreamSubscription<List<IdleLocationRecord>>? _idleLocationsSub;
  List<AnomalyRecord> _anomalies = [];
  StreamSubscription<List<AnomalyRecord>>? _anomaliesSub;
  bool _idleLocationMonitoringEnabled = true;

  // Fall Events (Section 7)
  List<FallDetectionEvent> _fallEvents = [];
  StreamSubscription<List<FallDetectionEvent>>? _fallEventsSub;
  StreamSubscription<FallDetectionEvent>? _liveFallSub;
  StreamSubscription<Map<String, String>>? _notificationTapSub;
  FallDetectionEvent? _activePendingFall;
  Map<String, String>? _queuedNotificationPayload;
  String? _lastNavigatedEventId;
  DateTime? _lastNavigatedTime;
  bool _isFallReviewScreenOpen = false;

  // GPS / Location
  SafetyLocation _currentLocation =
      SafetyLocation.demoFallback(reason: 'Standby');
  bool _isTrackingLocation = false;
  StreamSubscription<SafetyLocation>? _locationSubscription;
  Timer? _locationTimelineSyncTimer;

  // Battery
  int _batteryLevel = 100;
  bool _isBatteryFallback = false;

  // Preferences
  bool _notificationsEnabled = true;
  bool _emergencyTriggerEnabled = true;
  bool _autoSmsAlertsEnabled = true;

  // Telemetry
  TelemetryModel _telemetry = TelemetryModel.initial();
  StreamSubscription<TelemetryModel>? _telemetrySubscription;

  // Getters
  List<EmergencyContactModel> get contacts => _contacts;
  bool get isContactsLoading => _isContactsLoading;
  int get contactsCount => _contacts.length;
  bool get canAddContact => _contacts.length < AppConfig.maxEmergencyContacts;

  List<IncidentModel> get alerts => _incidents;
  List<IncidentModel> get incidents => _incidents;
  bool get isAlertLoading => _isIncidentsLoading;
  bool get hasActiveAlert => _incidents.any((i) => i.status == 'ACTIVE');
  IncidentModel? get activeAlert => hasActiveAlert
      ? _incidents.firstWhere((i) => i.status == 'ACTIVE')
      : null;

  List<ActivityLogModel> get logs => _logs;
  bool get isLogsLoading => _isLogsLoading;

  List<IdleLocationRecord> get idleLocations => _idleLocations;
  List<AnomalyRecord> get anomalies => _anomalies;
  bool get idleLocationMonitoringEnabled => _idleLocationMonitoringEnabled;
  List<FallDetectionEvent> get fallEvents => _fallEvents;
  FallDetectionEvent? get activePendingFall => _activePendingFall;
  String? get currentUserId => _currentUserId;

  SafetyLocation get currentLocation => _currentLocation;
  LocationService get locationService => _locationService;
  bool get isTrackingLocation => _isTrackingLocation;

  int get batteryLevel => _batteryLevel;
  bool get isBatteryFallback => _isBatteryFallback;

  bool get notificationsEnabled => _notificationsEnabled;
  bool get emergencyTriggerEnabled => _emergencyTriggerEnabled;
  bool get autoSmsAlertsEnabled => _autoSmsAlertsEnabled;

  TelemetryModel get telemetry => _telemetry;
  TelemetryService get telemetryService => _telemetryService;
  NotificationService get notificationService => _notificationService;
  EmergencySmsService get smsService => _smsService;
  IdleLocationService get idleLocationService => _idleLocationService;
  AnomalyDetectionService get anomalyService => _anomalyService;
  FallDetectionService get fallDetectionService => _fallDetectionService;
  DeviceContactsService get deviceContactsService => _deviceContactsService;
  MLFallDetectionService get mlFallService => _mlFallService;
  StationaryAnomalyModel get stationaryAnomalyModel => _stationaryAnomalyModel;
  MLPredictionResult? get latestMlPrediction => _latestMlPrediction;
  SensorWindowFeatures? get latestWindowFeatures => _latestWindowFeatures;
  List<MLPredictionResult> get predictionHistory =>
      List.unmodifiable(_predictionHistory);

  factory SafetyProvider({
    EmergencySmsService? smsService,
    LocationService? locationService,
    IdleLocationService? idleLocationService,
  }) {
    final effectiveLocationService = locationService ?? LocationService();
    final effectiveIdleService = idleLocationService ??
        IdleLocationService(locationService: effectiveLocationService);

    return SafetyProvider._internal(
      smsService: smsService ?? EmergencySmsService(),
      locationService: effectiveLocationService,
      idleLocationService: effectiveIdleService,
    );
  }

  SafetyProvider._internal({
    required EmergencySmsService smsService,
    required LocationService locationService,
    required IdleLocationService idleLocationService,
  })  : _smsService = smsService,
        _locationService = locationService,
        _idleLocationService = idleLocationService {
    _loadPreferences();
    _initBattery();
    _initTelemetry();
    _notificationTapSub =
        _notificationService.onNotificationTapped.listen((payload) {
      _processNotificationPayload(payload);
    });
    _checkLaunchNotification();
  }

  bool _preferencesLoaded = false;

  Future<void> _loadPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!_preferencesLoaded) {
        _notificationsEnabled =
            prefs.getBool('nova_push_notices_enabled') ?? _notificationsEnabled;
        _emergencyTriggerEnabled = prefs.getBool('nova_smart_fall_enabled') ??
            _emergencyTriggerEnabled;
        _autoSmsAlertsEnabled =
            prefs.getBool('nova_auto_sms_enabled') ?? _autoSmsAlertsEnabled;
        _idleLocationMonitoringEnabled =
            prefs.getBool('nova_idle_monitoring_enabled') ??
                _idleLocationMonitoringEnabled;
        _telemetryService.setSmartDetectionEnabled(_emergencyTriggerEnabled);
        _preferencesLoaded = true;
        notifyListeners();
      }
    } catch (_) {}
  }

  void _initBattery() async {
    final info = await _batteryService.getBatteryInfo();
    _batteryLevel = info.level;
    _isBatteryFallback = info.isSimulatedFallback;
    notifyListeners();
  }

  void _initTelemetry() {
    _telemetrySubscription = _telemetryService.telemetryStream.listen((data) {
      _telemetry = data;
      notifyListeners();
    });
  }

  /// Initializes services and reactive listeners for a logged-in user
  void initializeUser(String userId) {
    if (_currentUserId == userId) return;

    clearUserSession();
    _currentUserId = userId;
    _isContactsLoading = true;
    _isIncidentsLoading = true;
    _isLogsLoading = true;
    notifyListeners();

    // 1. Subscribe to Emergency Contacts
    _contactsSubscription =
        _firestoreService.getContacts(userId).listen((data) {
      _contacts = data;
      _isContactsLoading = false;
      notifyListeners();
    });

    // 2. Subscribe to Incidents
    _incidentsSubscription = _firestoreService.getAlerts(userId).listen((data) {
      _incidents = data;
      _isIncidentsLoading = false;
      notifyListeners();
    });

    // 3. Subscribe to Activity Logs
    _logsSubscription =
        _firestoreService.getActivityLogs(userId).listen((data) {
      _logs = data;
      _isLogsLoading = false;
      notifyListeners();
    });

    // 4. Subscribe to Idle Location Sessions
    _idleLocationsSub =
        _firestoreService.getIdleLocations(userId).listen((data) {
      _idleLocations = data;
      notifyListeners();
    });

    // 5. Subscribe to Anomaly Records
    _anomaliesSub = _firestoreService.getAnomalies(userId).listen((data) {
      _anomalies = data;
      notifyListeners();
    });

    // 6. Subscribe to Fall Detection Events
    _fallEventsSub = _firestoreService.getFallEvents(userId).listen((data) {
      _fallEvents = data;
      notifyListeners();
    });

    // 7. Start Idle Location Tracking if enabled
    if (_idleLocationMonitoringEnabled) {
      _idleLocationService.startMonitoring(userId: userId);
    }

    // 8. Start Fall Detection Monitoring if enabled
    if (_emergencyTriggerEnabled) {
      _fallDetectionService.startMonitoring(userId: userId);
    }

    _liveFallSub?.cancel();
    _liveFallSub = _fallDetectionService.fallEventStream.listen((event) {
      _activePendingFall = event;
      notifyListeners();
    });

    _notificationTapSub?.cancel();
    _notificationTapSub =
        _notificationService.onNotificationTapped.listen((payload) {
      _processNotificationPayload(payload);
    });

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (_queuedNotificationPayload != null) {
        final payload = _queuedNotificationPayload!;
        _queuedNotificationPayload = null;
        await _processNotificationPayload(payload);
      } else {
        await _checkLaunchNotification();
      }
    });

    // 9. Start Location Tracking
    _startLocationTracking(userId);

    // 10. Update Battery Status
    updateBatteryStatus();

    // 11. Start Telemetry Diagnostics Monitoring
    _telemetryService.startMonitoring();
  }

  void clearUserSession() {
    _contactsSubscription?.cancel();
    _incidentsSubscription?.cancel();
    _logsSubscription?.cancel();
    _idleLocationsSub?.cancel();
    _anomaliesSub?.cancel();
    _fallEventsSub?.cancel();
    _liveFallSub?.cancel();
    _locationSubscription?.cancel();
    _locationTimelineSyncTimer?.cancel();
    _idleLocationService.stopMonitoring();
    _fallDetectionService.stopMonitoring();
    _locationService.stopTracking();
    _telemetryService.stopMonitoring();

    _currentUserId = null;
    _queuedNotificationPayload = null;
    _isFallReviewScreenOpen = false;
    _contacts = [];
    _incidents = [];
    _logs = [];
    _idleLocations = [];
    _anomalies = [];
    _fallEvents = [];
    _activePendingFall = null;
    _isTrackingLocation = false;
  }

  Future<void> updateBatteryStatus() async {
    final info = await _batteryService.getBatteryInfo();
    _batteryLevel = info.level;
    _isBatteryFallback = info.isSimulatedFallback;
    notifyListeners();
  }

  // ==========================================
  // EMERGENCY CONTACTS CRUD
  // ==========================================

  Future<bool> addNewContact({
    required String name,
    required String phoneNumber,
    required String relationship,
  }) async {
    if (_currentUserId == null || !canAddContact) return false;

    // Check for duplicate phone number
    final newDigits = phoneNumber.replaceAll(RegExp(r'\D'), '');
    if (newDigits.isNotEmpty) {
      final isDuplicate = _contacts.any((c) {
        final existingDigits = c.phoneNumber.replaceAll(RegExp(r'\D'), '');
        if (existingDigits.isEmpty) return false;
        if (existingDigits == newDigits) return true;
        if (existingDigits.length >= 7 && newDigits.length >= 7) {
          return existingDigits.endsWith(newDigits) ||
              newDigits.endsWith(existingDigits);
        }
        return false;
      });
      if (isDuplicate) {
        debugPrint(
            '[SafetyProvider] Contact with phone number already exists: $phoneNumber');
        return false;
      }
    }

    try {
      final newContact = EmergencyContactModel(
        id: '',
        userId: _currentUserId!,
        name: name.trim(),
        phoneNumber: phoneNumber.trim(),
        relationship: relationship.trim(),
        createdAt: DateTime.now(),
      );

      await _firestoreService.addContact(newContact);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> editContact(EmergencyContactModel updatedContact) async {
    final newDigits = updatedContact.phoneNumber.replaceAll(RegExp(r'\D'), '');
    if (newDigits.isNotEmpty) {
      final isDuplicate = _contacts.any((c) {
        if (c.id == updatedContact.id) return false;
        final existingDigits = c.phoneNumber.replaceAll(RegExp(r'\D'), '');
        if (existingDigits.isEmpty) return false;
        if (existingDigits == newDigits) return true;
        if (existingDigits.length >= 7 && newDigits.length >= 7) {
          return existingDigits.endsWith(newDigits) ||
              newDigits.endsWith(existingDigits);
        }
        return false;
      });
      if (isDuplicate) {
        debugPrint(
            '[SafetyProvider] Another contact with phone number already exists');
        return false;
      }
    }
    try {
      await _firestoreService.updateContact(updatedContact);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> removeContact(String contactId) async {
    if (_currentUserId == null) return false;
    try {
      await _firestoreService.deleteContact(contactId, _currentUserId!);
      return true;
    } catch (_) {
      return false;
    }
  }

  // ==========================================
  // SOS & INCIDENT WORKFLOW
  // ==========================================

  /// Triggers an SOS incident and automatically dispatches emergency SMS
  /// to registered contacts when automatic alerts are enabled.
  Future<bool> triggerSOS(
      {String type = 'MANUAL_SOS', String? userName}) async {
    // Prevent duplicate activations during active emergency or active trigger
    if (_currentUserId == null || _isTriggeringSOS || hasActiveAlert) {
      return false;
    }
    _isTriggeringSOS = true;
    notifyListeners();

    try {
      final loc = await _locationService.getCurrentLocation();
      _currentLocation = loc;
      final incidentId = const Uuid().v4();
      final now = DateTime.now();

      List<SmsDeliveryRecord> smsResults = [];

      // If automatic SOS SMS alerts are enabled, dispatch to registered contacts
      if (_autoSmsAlertsEnabled && _contacts.isNotEmpty) {
        final effectiveUserName = userName ?? 'NOVA User';
        smsResults = await _smsService.dispatchEmergencySosSms(
          userName: effectiveUserName,
          timestamp: now,
          incidentId: incidentId,
          contacts: _contacts,
          latitude: loc.latitude,
          longitude: loc.longitude,
          isFallbackLocation: loc.isDemoFallback,
        );

        // Record individual recipient outcomes in activity timeline
        for (final record in smsResults) {
          final isSuccess = record.status == SmsDeliveryStatus.submitted;
          await _firestoreService.addActivityLog(
            userId: _currentUserId!,
            action: isSuccess ? 'SOS SMS Sent' : 'SOS SMS Failed',
            details: isSuccess
                ? 'Dispatched emergency SMS to ${record.recipientName} (${record.maskedPhoneNumber})'
                : 'Failed SMS to ${record.recipientName} (${record.maskedPhoneNumber}): ${record.errorMessage ?? "Unknown error"}',
          );
        }
      }

      final incident = IncidentModel(
        id: incidentId,
        userId: _currentUserId!,
        latitude: loc.latitude,
        longitude: loc.longitude,
        timestamp: now,
        status: 'ACTIVE',
        type: type,
        isSimulated: true,
        smsDeliveries: smsResults,
      );

      await _firestoreService.addAlert(incident);

      if (_notificationsEnabled) {
        _notificationService.dispatchNotice(
          title: 'Emergency SOS Activated',
          body:
              'Emergency state logged at [${loc.latitude.toStringAsFixed(4)}, ${loc.longitude.toStringAsFixed(4)}]',
          isHighPriority: true,
        );
      }

      _isTriggeringSOS = false;
      notifyListeners();
      return true;
    } catch (e, st) {
      debugPrint('[SafetyProvider] triggerSOS error: $e\n$st');
      _isTriggeringSOS = false;
      notifyListeners();
      return false;
    }
  }

  /// Records completed SMS dispatch records from the user-reviewed SMS draft flow
  Future<void> recordCompletedSmsDispatch({
    required String incidentId,
    required List<SmsDeliveryRecord> deliveries,
  }) async {
    if (_currentUserId == null) return;

    for (final d in deliveries) {
      final isSuccess = d.status == SmsDeliveryStatus.submitted ||
          d.status == SmsDeliveryStatus.fallbackOpened ||
          d.status == SmsDeliveryStatus.deliveryConfirmed;
      await _firestoreService.addActivityLog(
        userId: _currentUserId!,
        action: isSuccess ? 'SOS SMS Opened / Sent' : 'SOS SMS Not Sent',
        details:
            '${d.statusDisplay}: ${d.recipientName} (${d.maskedPhoneNumber})',
      );
    }

    final existingIndex = _incidents.indexWhere((i) => i.id == incidentId);
    if (existingIndex >= 0) {
      final existing = _incidents[existingIndex];
      final updated = existing.copyWith(
        smsDeliveries: [...existing.smsDeliveries, ...deliveries],
      );
      await _firestoreService.updateAlert(updated);
    } else {
      final loc = _currentLocation;
      final incident = IncidentModel(
        id: incidentId,
        userId: _currentUserId!,
        latitude: loc.latitude,
        longitude: loc.longitude,
        timestamp: DateTime.now(),
        status: 'ACTIVE',
        type: 'MANUAL_SOS',
        isSimulated: true,
        smsDeliveries: deliveries,
      );
      await _firestoreService.addAlert(incident);
    }
    notifyListeners();
  }

  Future<void> _checkLaunchNotification() async {
    try {
      final payload = await _notificationService.getLaunchNotification();
      if (payload != null) {
        await _processNotificationPayload(payload);
      }
    } catch (_) {}
  }

  void openFallReviewScreen(FallDetectionEvent event) {
    if (_isFallReviewScreenOpen) return;
    _lastNavigatedEventId = event.id;
    _lastNavigatedTime = DateTime.now();

    void tryPush([int attempts = 0]) {
      final nav = rootNavigatorKey.currentState;
      if (nav != null && nav.mounted) {
        if (_isFallReviewScreenOpen) return;
        _isFallReviewScreenOpen = true;
        nav
            .push(
          MaterialPageRoute(
            builder: (_) => FallEventReviewScreen(event: event),
            settings: const RouteSettings(name: '/fall_review'),
          ),
        )
            .then((_) {
          _isFallReviewScreenOpen = false;
        });
      } else if (attempts < 25) {
        Future.delayed(
            const Duration(milliseconds: 100), () => tryPush(attempts + 1));
      }
    }

    if (WidgetsBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => tryPush());
    } else {
      tryPush();
    }
  }

  Future<void> _processNotificationPayload(
      Map<dynamic, dynamic> rawPayload) async {
    final payload =
        rawPayload.map((k, v) => MapEntry(k.toString(), v?.toString() ?? ''));
    if (payload['action'] != 'REVIEW_FALL') return;
    final eventId = payload['eventId'];
    if (eventId == null || eventId.isEmpty) return;

    // Queue request if auth or navigation is incomplete
    if (_currentUserId == null || rootNavigatorKey.currentState == null) {
      _queuedNotificationPayload = payload;
      return;
    }

    // Debounce rapid duplicate payloads
    if (_lastNavigatedEventId == eventId &&
        _lastNavigatedTime != null &&
        DateTime.now().difference(_lastNavigatedTime!) <
            const Duration(seconds: 3)) {
      return;
    }

    // 1. Check in-memory fall events
    final matched = _fallEvents.where((e) => e.id == eventId).toList();
    if (matched.isNotEmpty) {
      final event = matched.first;
      if (event.outcome == 'PENDING_RESPONSE') {
        _activePendingFall = event;
      }
      openFallReviewScreen(event);
      return;
    }

    // 2. Check Firestore persistent storage
    final persistent =
        await _firestoreService.getFallEventById(_currentUserId!, eventId);
    if (persistent != null) {
      if (persistent.outcome == 'PENDING_RESPONSE') {
        _activePendingFall = persistent;
      }
      openFallReviewScreen(persistent);
      return;
    }

    // 3. Check native Android foreground service persistence (SharedPreferences)
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawJson = prefs.getString('nova_native_fall_$eventId') ??
          prefs.getString('flutter.nova_native_fall_$eventId');
      if (rawJson != null) {
        final Map<String, dynamic> decoded = jsonDecode(rawJson);
        final nativeEvent = FallDetectionEvent(
          id: decoded['id'] ?? eventId,
          userId: _currentUserId!,
          timestamp: decoded['timestamp'] != null
              ? DateTime.tryParse(decoded['timestamp']) ?? DateTime.now()
              : DateTime.now(),
          peakImpactG: (decoded['peakImpactG'] as num?)?.toDouble() ?? 3.8,
          rotationalVelocity:
              (decoded['rotationalVelocity'] as num?)?.toDouble() ?? 5.2,
          confidenceScore:
              (decoded['confidenceScore'] as num?)?.toDouble() ?? 0.95,
          outcome: decoded['outcome'] ?? 'PENDING_RESPONSE',
          isSimulated: decoded['isSimulated'] == true,
          latitude: (decoded['latitude'] as num?)?.toDouble(),
          longitude: (decoded['longitude'] as num?)?.toDouble(),
          locationAccuracy: (decoded['locationAccuracy'] as num?)?.toDouble(),
        );
        await _firestoreService.saveFallEvent(nativeEvent);
        if (nativeEvent.outcome == 'PENDING_RESPONSE') {
          _activePendingFall = nativeEvent;
        }
        openFallReviewScreen(nativeEvent);
        return;
      }
    } catch (_) {}

    // 4. Stable fallback for missing or expired events (without fabricating new active pending fall)
    final notFoundEvent = FallDetectionEvent(
      id: eventId,
      userId: _currentUserId!,
      timestamp: DateTime.now(),
      peakImpactG: 0.0,
      rotationalVelocity: 0.0,
      confidenceScore: 0.0,
      outcome: 'NOT_FOUND',
      isSimulated: false,
    );
    openFallReviewScreen(notFoundEvent);
  }

  /// Opens native messaging application as fallback prefilled with all contacts
  Future<bool> openEmergencySmsFallback(
      {required String userName, required String incidentId}) async {
    final validNumbers = _contacts
        .map((c) =>
            EmergencySmsService.validateAndNormalizePhoneNumber(c.phoneNumber))
        .whereType<String>()
        .toList();

    if (validNumbers.isEmpty) return false;

    final message = EmergencySmsService.buildEmergencyMessage(
      userName: userName,
      timestamp: DateTime.now(),
      incidentId: incidentId,
      latitude: _currentLocation.latitude,
      longitude: _currentLocation.longitude,
      isFallbackLocation: _currentLocation.isDemoFallback,
    );

    final success = await _smsService.openFallbackSmsApp(
      phoneNumbers: validNumbers,
      message: message,
    );

    if (_currentUserId != null) {
      await _firestoreService.addActivityLog(
        userId: _currentUserId!,
        action: 'SMS App Fallback',
        details:
            'Opened native SMS messaging app with prefilled emergency alert',
      );
    }

    return success;
  }

  /// Sends an explicitly marked test SMS to a single recipient
  Future<SmsDeliveryRecord> sendTestSms({
    required String recipientName,
    required String rawPhoneNumber,
    required String userName,
  }) async {
    final now = DateTime.now();
    final testIncidentId =
        'TEST-${now.millisecondsSinceEpoch.toRadixString(16).toUpperCase()}';
    final message = EmergencySmsService.buildTestMessage(
      userName: userName,
      timestamp: now,
    );

    final record = await _smsService.sendDirectSms(
      recipientName: recipientName,
      rawPhoneNumber: rawPhoneNumber,
      message: message,
      incidentId: testIncidentId,
    );

    if (_currentUserId != null) {
      final isSuccess = record.status == SmsDeliveryStatus.submitted;
      await _firestoreService.addActivityLog(
        userId: _currentUserId!,
        action: isSuccess ? 'Test SMS Sent' : 'Test SMS Failed',
        details: isSuccess
            ? 'Dispatched TEST SMS to ${record.recipientName} (${record.maskedPhoneNumber})'
            : 'Test SMS failed for ${record.recipientName} (${record.maskedPhoneNumber}): ${record.errorMessage ?? "Error"}',
      );
    }

    return record;
  }

  /// Resolves an active incident
  Future<void> resolveActiveSOS() async {
    if (_currentUserId == null || !hasActiveAlert) return;

    try {
      final active = activeAlert!;
      final resolved = active.copyWith(
        status: 'RESOLVED',
        resolvedAt: DateTime.now(),
      );
      await _firestoreService.updateAlert(resolved);

      await _firestoreService.addActivityLog(
        userId: _currentUserId!,
        action: 'SOS Resolved',
        details: 'Active emergency status cleared and incident resolved',
      );

      if (_notificationsEnabled) {
        _notificationService.dispatchNotice(
          title: 'Safety Status Restored',
          body:
              'Emergency incident resolved. Network status returned to SECURE.',
        );
      }

      notifyListeners();
    } catch (_) {}
  }

  // ==========================================
  // LOCATION TRACKING & 30s SYNC
  // ==========================================

  void _startLocationTracking(String userId) {
    _locationService.startTracking();
    _isTrackingLocation = true;
    notifyListeners();

    _locationSubscription = _locationService.locationStream.listen((loc) {
      _currentLocation = loc;
      notifyListeners();
    });

    // 30-second interval activity log sync as required in Section 8
    _locationTimelineSyncTimer?.cancel();
    _locationTimelineSyncTimer =
        Timer.periodic(const Duration(seconds: 30), (_) async {
      if (_currentUserId != null) {
        final loc = _currentLocation;
        final label = loc.isDemoFallback ? 'Simulated' : 'GPS';
        await _firestoreService.addActivityLog(
          userId: _currentUserId!,
          action: 'Location Updated',
          details:
              '$label coordinates synced: [${loc.latitude.toStringAsFixed(4)}, ${loc.longitude.toStringAsFixed(4)}]',
        );
      }
    });
  }

  // ==========================================
  // PREFERENCE TOGGLES
  // ==========================================

  Future<void> toggleNotifications(bool val) async {
    _preferencesLoaded = true;
    _notificationsEnabled = val;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('nova_push_notices_enabled', val);
      if (val) {
        await _notificationService.requestNotificationPermission();
      }
    } catch (_) {}
  }

  Future<void> toggleEmergencyTrigger(bool val) async {
    _preferencesLoaded = true;
    _emergencyTriggerEnabled = val;
    _telemetryService.setSmartDetectionEnabled(val);
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('nova_smart_fall_enabled', val);
    } catch (_) {}
  }

  Future<void> toggleAutoSmsAlerts(bool val) async {
    _preferencesLoaded = true;
    _autoSmsAlertsEnabled = val;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('nova_auto_sms_enabled', val);
      if (val) {
        await _smsService.requestSmsPermission();
      }
    } catch (_) {}
  }

  Future<void> toggleIdleLocationMonitoring(bool val) async {
    _preferencesLoaded = true;
    _idleLocationMonitoringEnabled = val;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('nova_idle_monitoring_enabled', val);
      if (_currentUserId != null) {
        if (val) {
          _idleLocationService.startMonitoring(userId: _currentUserId!);
        } else {
          _idleLocationService.stopMonitoring();
        }
      }
    } catch (_) {}
  }

  // ==========================================
  // FALL & ANOMALY RESPONSES
  // ==========================================

  /// User confirms "I'm Okay" for a pending suspected fall
  Future<void> dismissActiveFallAsSafe({FallDetectionEvent? event}) async {
    final target = event ?? _activePendingFall;
    if (target == null || _currentUserId == null) return;
    final updated = target.copyWith(
      userAcknowledged: true,
      outcome: 'SAFE',
    );
    await _firestoreService.saveFallEvent(updated);
    await _firestoreService.addActivityLog(
      userId: _currentUserId!,
      action: 'Fall Check Cancelled',
      details: 'User acknowledged fall notification: "I\'m Okay"',
    );
    await _notificationService.cancelFallAlert();
    if (_activePendingFall?.id == target.id) {
      _activePendingFall = null;
    }
    notifyListeners();
  }

  /// User confirms "Request Help" for a pending fall
  Future<void> confirmActiveFallHelp(
      {FallDetectionEvent? event, String? userName}) async {
    final target = event ?? _activePendingFall;
    if (target == null || _currentUserId == null) return;
    final updated = target.copyWith(
      userAcknowledged: true,
      outcome: 'HELP_CONFIRMED',
    );
    await _firestoreService.saveFallEvent(updated);
    await _firestoreService.addActivityLog(
      userId: _currentUserId!,
      action: 'Fall Check Confirmed',
      details:
          'User requested emergency assistance for fall incident: ${target.id}',
    );
    await _notificationService.cancelFallAlert();
    if (_activePendingFall?.id == target.id) {
      _activePendingFall = null;
    }

    // Ensure an active incident exists with the PRESERVED event ID
    final existingIndex = _incidents.indexWhere((i) => i.id == target.id);
    if (existingIndex < 0) {
      final loc = target.latitude != null && target.longitude != null
          ? SafetyLocation(
              latitude: target.latitude!,
              longitude: target.longitude!,
              accuracy: target.locationAccuracy ?? 12.0,
              timestamp: target.timestamp,
              isDemoFallback: false,
              statusDescription: 'Incident Recorded Location',
            )
          : _currentLocation;

      final incident = IncidentModel(
        id: target.id,
        userId: _currentUserId!,
        latitude: loc.latitude,
        longitude: loc.longitude,
        timestamp: target.timestamp,
        status: 'ACTIVE',
        type: 'FALL_ANOMALY',
        isSimulated: target.isSimulated,
        smsDeliveries: const [],
      );
      await _firestoreService.addAlert(incident);
    }
    notifyListeners();
  }

  /// Acknowledges an anomaly as safe
  Future<void> acknowledgeAnomalySafe(AnomalyRecord anomaly) async {
    await _anomalyService.acknowledgeSafe(anomaly);
    notifyListeners();
  }

  /// Imports a contact selected from device contacts
  Future<bool> importDeviceContact({
    required String name,
    required String phoneNumber,
    required String relationship,
  }) async {
    return addNewContact(
      name: name,
      phoneNumber: phoneNumber,
      relationship: relationship,
    );
  }

  Future<bool> hasSmsPermission() async {
    return _smsService.hasSmsPermission();
  }

  Future<bool> requestSmsPermission() async {
    final granted = await _smsService.requestSmsPermission();
    notifyListeners();
    return granted;
  }

  /// Initializes the on-device ML Fall Detection model
  Future<bool> initMLModel({String? overrideJson}) async {
    final success = await _mlFallService.initialize(overrideJson: overrideJson);
    notifyListeners();
    return success;
  }

  /// Runs ML inference on sensor window features
  Future<MLPredictionResult> runMLInference({
    SensorWindowFeatures? customFeatures,
    bool isSimulated = false,
  }) async {
    if (!_mlFallService.isLoaded) {
      await _mlFallService.initialize();
    }

    final features = customFeatures ??
        _latestWindowFeatures ??
        const SensorWindowFeatures(
          svmMean: 9.81,
          svmStd: 0.8,
          peakAccel: 12.2,
          freeFallMin: 7.5,
          peakToPeak: 4.7,
          signalEnergy: 97.4,
          maxJerk: 42.0,
          meanJerk: 10.5,
          maxAngularVel: 1.1,
          postImpactStillness: 0.12,
        );

    final result =
        _mlFallService.predictWindow(features, isSimulated: isSimulated);
    _latestMlPrediction = result;
    _latestWindowFeatures = features;
    _predictionHistory.insert(0, result);
    if (_predictionHistory.length > 30) {
      _predictionHistory.removeLast();
    }
    notifyListeners();

    if (result.isSuspectedFall && _emergencyTriggerEnabled) {
      final event = FallDetectionEvent(
        id: const Uuid().v4(),
        userId: _currentUserId ?? 'demo_user',
        timestamp: result.timestamp,
        peakImpactG: features.peakAccel,
        rotationalVelocity: features.maxAngularVel,
        confidenceScore: result.confidence,
        isSimulated: isSimulated,
      );
      _activePendingFall = event;
      notifyListeners();
    }

    return result;
  }

  /// Evaluates an observed stationary session with the data science anomaly model
  StationaryAnomalyScore evaluateStationarySession({
    required double durationMinutes,
    required int hourOfDay,
    required double distanceFromSafeMeters,
    required bool isTransitJourney,
    required bool priorSuspectedFall,
  }) {
    return _stationaryAnomalyModel.evaluateSession(
      durationMinutes: durationMinutes,
      hourOfDay: hourOfDay,
      distanceFromSafeMeters: distanceFromSafeMeters,
      isTransitJourney: isTransitJourney,
      priorSuspectedFall: priorSuspectedFall,
    );
  }

  /// Adapts personal baseline when user marks a stationary event as normal
  void markStationaryAsNormal({
    required double durationMinutes,
    required int hourOfDay,
  }) {
    _stationaryAnomalyModel.markAsNormal(
      durationMinutes: durationMinutes,
      hourOfDay: hourOfDay,
    );
    notifyListeners();
  }

  bool _isDisposed = false;

  @override
  void notifyListeners() {
    if (!_isDisposed) {
      super.notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    clearUserSession();
    _idleLocationService.stopMonitoring();
    _fallDetectionService.stopMonitoring();
    _locationService.dispose();
    _notificationService.dispose();
    _telemetryService.dispose();
    _telemetrySubscription?.cancel();
    super.dispose();
  }
}
