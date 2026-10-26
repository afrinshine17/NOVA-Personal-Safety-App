import 'dart:async';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../constants/app_config.dart';
import '../models/emergency_contact_model.dart';
import '../models/incident_model.dart';
import '../models/activity_log_model.dart';
import '../models/location_model.dart';
import '../models/user_model.dart';
import '../models/idle_location_record.dart';
import '../models/anomaly_record.dart';
import '../models/fall_detection_event.dart';

/// Service managing NOVA's structured data storage with offline persistence (SharedPreferences).
/// Supports reactive Streams, isolated per-user data partitions,
/// configurable contact capacity enforcement, incident status tracking, and timeline activity logs.
class FirestoreService {
  final Uuid _uuid = const Uuid();

  // In-memory caches synced with SharedPreferences
  static final Map<String, List<EmergencyContactModel>> _contactsCache = {};
  static final Map<String, List<IncidentModel>> _incidentsCache = {};
  static final Map<String, List<ActivityLogModel>> _logsCache = {};
  static final Map<String, LocationModel> _locationsCache = {};
  static final Map<String, UserModel> _usersCache = {};
  static final Map<String, List<IdleLocationRecord>> _idleLocationsCache = {};
  static final Map<String, List<AnomalyRecord>> _anomaliesCache = {};
  static final Map<String, List<FallDetectionEvent>> _fallEventsCache = {};
  static bool _isInitialized = false;

  // Stream Controllers
  static final StreamController<Map<String, List<EmergencyContactModel>>>
      _contactsController =
      StreamController<Map<String, List<EmergencyContactModel>>>.broadcast();

  static final StreamController<Map<String, List<IncidentModel>>>
      _incidentsController =
      StreamController<Map<String, List<IncidentModel>>>.broadcast();

  static final StreamController<Map<String, List<ActivityLogModel>>>
      _logsController =
      StreamController<Map<String, List<ActivityLogModel>>>.broadcast();

  static final StreamController<Map<String, List<IdleLocationRecord>>>
      _idleLocationsController =
      StreamController<Map<String, List<IdleLocationRecord>>>.broadcast();

  static final StreamController<Map<String, List<AnomalyRecord>>>
      _anomaliesController =
      StreamController<Map<String, List<AnomalyRecord>>>.broadcast();

  static final StreamController<Map<String, List<FallDetectionEvent>>>
      _fallEventsController =
      StreamController<Map<String, List<FallDetectionEvent>>>.broadcast();

  static final StreamController<LocationModel> _locationController =
      StreamController<LocationModel>.broadcast();

  static List<EmergencyContactModel> _seedDefaultContacts(String userId) {
    return [
      EmergencyContactModel(
        id: 'mock_c1',
        userId: userId,
        name: 'Sarah Mercer',
        phoneNumber: '+1 555-0144',
        relationship: 'Spouse',
        createdAt: DateTime.now().subtract(const Duration(days: 10)),
      ),
      EmergencyContactModel(
        id: 'mock_c2',
        userId: userId,
        name: 'Dr. Arthur Pendelton',
        phoneNumber: '+1 555-0177',
        relationship: 'Doctor',
        createdAt: DateTime.now().subtract(const Duration(days: 8)),
      ),
      EmergencyContactModel(
        id: 'mock_c3',
        userId: userId,
        name: 'Officer Davis',
        phoneNumber: '+1 555-0155',
        relationship: 'Friend',
        createdAt: DateTime.now().subtract(const Duration(days: 5)),
      ),
      EmergencyContactModel(
        id: 'mock_c4',
        userId: userId,
        name: 'Emma Mercer',
        phoneNumber: '+1 555-0188',
        relationship: 'Sibling',
        createdAt: DateTime.now().subtract(const Duration(days: 3)),
      ),
      EmergencyContactModel(
        id: 'mock_c5',
        userId: userId,
        name: 'John Doe',
        phoneNumber: '+1 555-0122',
        relationship: 'Friend',
        createdAt: DateTime.now().subtract(const Duration(days: 2)),
      ),
    ];
  }

  static List<ActivityLogModel> _seedDefaultLogs(String userId) {
    return [
      ActivityLogModel(
        id: 'mock_l1',
        userId: userId,
        action: 'Login',
        details: 'Initial NOVA security session authenticated',
        timestamp: DateTime.now().subtract(const Duration(hours: 4)),
      ),
      ActivityLogModel(
        id: 'mock_l2',
        userId: userId,
        action: 'Contact Added',
        details: 'Added emergency contact: Sarah Mercer (Spouse)',
        timestamp: DateTime.now().subtract(const Duration(hours: 3)),
      ),
      ActivityLogModel(
        id: 'mock_l3',
        userId: userId,
        action: 'Location Updated',
        details: 'GPS coordinates recorded [9.5300, 76.5300]',
        timestamp: DateTime.now().subtract(const Duration(hours: 2)),
      ),
    ];
  }

  /// Clears cache for isolated unit tests
  static void resetCacheForTesting() {
    _incidentsCache.clear();
    _incidentsCache['mock_uid_123'] = [];
    _logsCache.clear();
    _logsCache['mock_uid_123'] = _seedDefaultLogs('mock_uid_123');
    _contactsCache.clear();
    _contactsCache['mock_uid_123'] = _seedDefaultContacts('mock_uid_123');
    _usersCache.clear();
    _usersCache['mock_uid_123'] = UserModel(
      uid: 'mock_uid_123',
      username: 'alex_mercer',
      name: 'Alex Mercer',
      email: 'alex.mercer@safety.com',
      phone: '+1 555-0199',
      createdAt: DateTime.now().subtract(const Duration(days: 30)),
    );
  }

  FirestoreService() {
    _ensureInitialized();
  }

  Future<void> _ensureInitialized() async {
    if (_isInitialized) return;
    _isInitialized = true;
    await _loadFromDisk();
  }

  Future<void> _loadFromDisk() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // Load Users Registry
      final usersRaw = prefs.getString('nova_users_registry');
      if (usersRaw != null) {
        final Map<String, dynamic> decoded = jsonDecode(usersRaw);
        decoded.forEach((key, val) {
          _usersCache[key] = UserModel.fromJson(Map<String, dynamic>.from(val));
        });
      }

      if (!_usersCache.containsKey('mock_uid_123')) {
        // Seed default user: Alex Mercer
        _usersCache['mock_uid_123'] = UserModel(
          uid: 'mock_uid_123',
          username: 'alex_mercer',
          name: 'Alex Mercer',
          email: 'alex.mercer@safety.com',
          phone: '+1 555-0199',
          createdAt: DateTime.now().subtract(const Duration(days: 30)),
        );
      }

      // Load demo user partition
      await _ensureUserDataLoaded('mock_uid_123');
    } catch (_) {}
  }

  Future<void> _ensureUserDataLoaded(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // 1. Contacts Partition
      if (!_contactsCache.containsKey(userId)) {
        final contactsRaw = prefs.getString('nova_contacts_$userId');
        if (contactsRaw != null) {
          final List<dynamic> list = jsonDecode(contactsRaw);
          _contactsCache[userId] = list.map((c) {
            final rawMap = Map<String, dynamic>.from(c);
            final existingId = rawMap['id'] as String?;
            final String validId = (existingId != null && existingId.isNotEmpty)
                ? existingId
                : 'contact_${_uuid.v4()}';
            return EmergencyContactModel.fromJson(rawMap, validId);
          }).toList();
          // Write back with guaranteed IDs
          await prefs.setString(
            'nova_contacts_$userId',
            jsonEncode(_contactsCache[userId]!.map((c) => c.toJson()).toList()),
          );
        } else if (userId == 'mock_uid_123') {
          final seeded = _seedDefaultContacts(userId);
          _contactsCache[userId] = seeded;
          await prefs.setString('nova_contacts_$userId',
              jsonEncode(seeded.map((c) => c.toJson()).toList()));
        } else {
          _contactsCache[userId] = [];
        }
      }

      // 2. Incidents Partition
      if (!_incidentsCache.containsKey(userId)) {
        final incidentsRaw = prefs.getString('nova_incidents_$userId');
        if (incidentsRaw != null) {
          final List<dynamic> list = jsonDecode(incidentsRaw);
          _incidentsCache[userId] = list.map((i) {
            final model = IncidentModel.fromJson(Map<String, dynamic>.from(i));
            // On startup, resolve stale active incidents from prior sessions so app opens in normal monitoring
            if (model.status == 'ACTIVE') {
              return model.copyWith(
                status: 'RESOLVED',
                resolvedAt: model.resolvedAt ?? DateTime.now(),
              );
            }
            return model;
          }).toList();

          // Write back updated records
          await prefs.setString(
            'nova_incidents_$userId',
            jsonEncode(
                _incidentsCache[userId]!.map((i) => i.toJson()).toList()),
          );
        } else {
          _incidentsCache[userId] = [];
        }
      }

      // 3. Activity Logs Partition
      if (!_logsCache.containsKey(userId)) {
        final logsRaw = prefs.getString('nova_logs_$userId');
        if (logsRaw != null) {
          final List<dynamic> list = jsonDecode(logsRaw);
          _logsCache[userId] = list
              .map((l) => ActivityLogModel.fromJson(
                  Map<String, dynamic>.from(l), l['id'] ?? ''))
              .toList();
        } else if (userId == 'mock_uid_123') {
          final seeded = _seedDefaultLogs(userId);
          _logsCache[userId] = seeded;
          await prefs.setString('nova_logs_$userId',
              jsonEncode(seeded.map((l) => l.toJson()).toList()));
        } else {
          _logsCache[userId] = [];
        }
      }

      // 4. Idle Location Sessions Partition
      if (!_idleLocationsCache.containsKey(userId)) {
        final idleRaw = prefs.getString('nova_idle_locations_$userId');
        if (idleRaw != null) {
          final List<dynamic> list = jsonDecode(idleRaw);
          _idleLocationsCache[userId] = list
              .map((item) =>
                  IdleLocationRecord.fromJson(Map<String, dynamic>.from(item)))
              .toList();
        } else {
          _idleLocationsCache[userId] = [];
        }
      }

      // 5. Anomaly Records Partition
      if (!_anomaliesCache.containsKey(userId)) {
        final anomRaw = prefs.getString('nova_anomalies_$userId');
        if (anomRaw != null) {
          final List<dynamic> list = jsonDecode(anomRaw);
          _anomaliesCache[userId] = list
              .map((item) =>
                  AnomalyRecord.fromJson(Map<String, dynamic>.from(item)))
              .toList();
        } else {
          _anomaliesCache[userId] = [];
        }
      }

      // 6. Fall Events Partition
      if (!_fallEventsCache.containsKey(userId)) {
        final fallRaw = prefs.getString('nova_fall_events_$userId');
        if (fallRaw != null) {
          final List<dynamic> list = jsonDecode(fallRaw);
          _fallEventsCache[userId] = list.map((item) {
            final event =
                FallDetectionEvent.fromJson(Map<String, dynamic>.from(item));
            // Only mark truly stale pending responses (older than 1 hour) as expired on startup
            if (event.outcome == 'PENDING_RESPONSE') {
              final age = DateTime.now().difference(event.timestamp);
              if (age.inHours >= 1) {
                return event.copyWith(outcome: 'EXPIRED_ON_STARTUP');
              }
            }
            return event;
          }).toList();
        } else {
          _fallEventsCache[userId] = [];
        }
      }
    } catch (_) {}
  }

  // ==========================================
  // USERS & PROFILE STORAGE
  // ==========================================

  Future<void> saveUser(UserModel user) async {
    _usersCache[user.uid] = user;
    try {
      final prefs = await SharedPreferences.getInstance();
      final map = <String, dynamic>{};
      _usersCache.forEach((k, v) => map[k] = v.toJson());
      await prefs.setString('nova_users_registry', jsonEncode(map));
    } catch (_) {}
  }

  Future<UserModel?> getUser(String uid) async {
    await _ensureInitialized();
    return _usersCache[uid];
  }

  // ==========================================
  // CONTACTS CRUD
  // ==========================================

  Stream<List<EmergencyContactModel>> getContacts(String userId) {
    return () async* {
      await _ensureUserDataLoaded(userId);
      yield List<EmergencyContactModel>.unmodifiable(
          _contactsCache[userId] ?? []);
      await for (final map in _contactsController.stream) {
        yield List<EmergencyContactModel>.unmodifiable(map[userId] ?? []);
      }
    }();
  }

  Future<void> addContact(EmergencyContactModel contact) async {
    await _ensureUserDataLoaded(contact.userId);
    final list = _contactsCache[contact.userId] ??= [];
    if (list.length >= AppConfig.maxEmergencyContacts) {
      throw 'Contact capacity limit reached. A maximum of ${AppConfig.maxEmergencyContacts} emergency contacts is permitted.';
    }

    final newDigits = contact.phoneNumber.replaceAll(RegExp(r'\D'), '');
    if (newDigits.isNotEmpty) {
      final duplicate = list.any((c) {
        final existingDigits = c.phoneNumber.replaceAll(RegExp(r'\D'), '');
        if (existingDigits.isEmpty) return false;
        if (existingDigits == newDigits) return true;
        if (existingDigits.length >= 7 && newDigits.length >= 7) {
          return existingDigits.endsWith(newDigits) ||
              newDigits.endsWith(existingDigits);
        }
        return false;
      });
      if (duplicate) {
        throw 'A contact with this phone number already exists.';
      }
    }

    final newContact = contact.copyWith(
      id: contact.id.isEmpty ? _uuid.v4() : contact.id,
    );
    list.add(newContact);
    _contactsController.add(Map.unmodifiable(_contactsCache));

    // Persist
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonList = list.map((c) => c.toJson()).toList();
      await prefs.setString(
          'nova_contacts_${contact.userId}', jsonEncode(jsonList));
    } catch (_) {}

    await addActivityLog(
      userId: contact.userId,
      action: 'Contact Added',
      details:
          'Added emergency contact: ${contact.name} (${contact.relationship})',
    );
  }

  Future<void> updateContact(EmergencyContactModel contact) async {
    await _ensureUserDataLoaded(contact.userId);
    final list = _contactsCache[contact.userId] ??= [];
    final idx = list.indexWhere((c) => c.id == contact.id);
    if (idx != -1) {
      final newDigits = contact.phoneNumber.replaceAll(RegExp(r'\D'), '');
      if (newDigits.isNotEmpty) {
        final duplicate = list.any((c) {
          if (c.id == contact.id) return false;
          final existingDigits = c.phoneNumber.replaceAll(RegExp(r'\D'), '');
          if (existingDigits.isEmpty) return false;
          if (existingDigits == newDigits) return true;
          if (existingDigits.length >= 7 && newDigits.length >= 7) {
            return existingDigits.endsWith(newDigits) ||
                newDigits.endsWith(existingDigits);
          }
          return false;
        });
        if (duplicate) {
          throw 'Another contact with this phone number already exists.';
        }
      }

      list[idx] = contact;
      _contactsController.add(Map.unmodifiable(_contactsCache));

      try {
        final prefs = await SharedPreferences.getInstance();
        final jsonList = list.map((c) => c.toJson()).toList();
        await prefs.setString(
            'nova_contacts_${contact.userId}', jsonEncode(jsonList));
      } catch (_) {}

      await addActivityLog(
        userId: contact.userId,
        action: 'Contact Modified',
        details:
            'Updated contact details: ${contact.name} (${contact.relationship})',
      );
    }
  }

  Future<void> deleteContact(String contactId, String userId) async {
    await _ensureUserDataLoaded(userId);
    final list = _contactsCache[userId] ??= [];
    final idx = list.indexWhere((c) => c.id == contactId);
    if (idx != -1) {
      final removed = list.removeAt(idx);
      _contactsController.add(Map.unmodifiable(_contactsCache));

      try {
        final prefs = await SharedPreferences.getInstance();
        final jsonList = list.map((c) => c.toJson()).toList();
        await prefs.setString('nova_contacts_$userId', jsonEncode(jsonList));
      } catch (_) {}

      await addActivityLog(
        userId: userId,
        action: 'Contact Removed',
        details: 'Removed emergency contact: ${removed.name}',
      );
    }
  }

  // ==========================================
  // INCIDENTS / ALERTS
  // ==========================================

  Stream<List<IncidentModel>> getAlerts(String userId) {
    return () async* {
      await _ensureUserDataLoaded(userId);
      yield List<IncidentModel>.unmodifiable(_incidentsCache[userId] ?? []);
      await for (final map in _incidentsController.stream) {
        yield List<IncidentModel>.unmodifiable(map[userId] ?? []);
      }
    }();
  }

  Future<IncidentModel> addAlert(IncidentModel alert) async {
    await _ensureUserDataLoaded(alert.userId);
    final list = _incidentsCache[alert.userId] ??= [];
    final newAlert = alert.copyWith(
      id: alert.id.isEmpty ? _uuid.v4() : alert.id,
      isSimulated: true,
    );
    list.insert(0, newAlert);
    _incidentsController.add(Map.unmodifiable(_incidentsCache));

    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonList = list.map((i) => i.toJson()).toList();
      await prefs.setString(
          'nova_incidents_${alert.userId}', jsonEncode(jsonList));
    } catch (_) {}

    await addActivityLog(
      userId: alert.userId,
      action: 'SOS Activated',
      details:
          'Simulated SOS alert triggered at [${alert.latitude.toStringAsFixed(4)}, ${alert.longitude.toStringAsFixed(4)}]',
    );

    return newAlert;
  }

  Future<void> updateAlert(IncidentModel alert) async {
    await _ensureUserDataLoaded(alert.userId);
    final list = _incidentsCache[alert.userId] ??= [];
    final idx = list.indexWhere((a) => a.id == alert.id);
    if (idx != -1) {
      list[idx] = alert;
      _incidentsController.add(Map.unmodifiable(_incidentsCache));

      try {
        final prefs = await SharedPreferences.getInstance();
        final jsonList = list.map((i) => i.toJson()).toList();
        await prefs.setString(
            'nova_incidents_${alert.userId}', jsonEncode(jsonList));
      } catch (_) {}
    }
  }

  // ==========================================
  // ACTIVITY TIMELINE
  // ==========================================

  Stream<List<ActivityLogModel>> getActivityLogs(String userId) {
    return () async* {
      await _ensureUserDataLoaded(userId);
      final sorted = List<ActivityLogModel>.from(_logsCache[userId] ?? [])
        ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
      yield List<ActivityLogModel>.unmodifiable(sorted);
      await for (final map in _logsController.stream) {
        final s = List<ActivityLogModel>.from(map[userId] ?? [])
          ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
        yield List<ActivityLogModel>.unmodifiable(s);
      }
    }();
  }

  Future<void> addActivityLog({
    required String userId,
    required String action,
    required String details,
    DateTime? timestamp,
  }) async {
    await _ensureUserDataLoaded(userId);
    final list = _logsCache[userId] ??= [];
    final log = ActivityLogModel(
      id: _uuid.v4(),
      userId: userId,
      action: action,
      details: details,
      timestamp: timestamp ?? DateTime.now(),
    );
    list.insert(0, log);
    _logsController.add(Map.unmodifiable(_logsCache));

    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonList =
          list.take(AppConfig.maxTimelineLogs).map((l) => l.toJson()).toList();
      await prefs.setString('nova_logs_$userId', jsonEncode(jsonList));
    } catch (_) {}
  }

  // ==========================================
  // LOCATION SYNC
  // ==========================================

  Stream<LocationModel?> getLocation(String userId) {
    return () async* {
      yield _locationsCache[userId] ??
          LocationModel(
            userId: userId,
            latitude: 9.5300,
            longitude: 76.5300,
            updatedAt: DateTime.now(),
          );
      await for (final loc in _locationController.stream) {
        if (loc.userId == userId) {
          yield loc;
        }
      }
    }();
  }

  Future<void> updateLocation(LocationModel location) async {
    _locationsCache[location.userId] = location;
    _locationController.add(location);
  }

  // ==========================================
  // IDLE LOCATION RECORDS (SECTION 5)
  // ==========================================

  Stream<List<IdleLocationRecord>> getIdleLocations(String userId) {
    return () async* {
      await _ensureUserDataLoaded(userId);
      final sorted =
          List<IdleLocationRecord>.from(_idleLocationsCache[userId] ?? [])
            ..sort((a, b) => b.sessionStartTime.compareTo(a.sessionStartTime));
      yield List<IdleLocationRecord>.unmodifiable(sorted);
      await for (final map in _idleLocationsController.stream) {
        final s = List<IdleLocationRecord>.from(map[userId] ?? [])
          ..sort((a, b) => b.sessionStartTime.compareTo(a.sessionStartTime));
        yield List<IdleLocationRecord>.unmodifiable(s);
      }
    }();
  }

  Future<void> saveIdleLocation(IdleLocationRecord record) async {
    await _ensureUserDataLoaded(record.userId);
    final list = _idleLocationsCache[record.userId] ??= [];
    final existingIndex = list.indexWhere((r) => r.id == record.id);
    if (existingIndex >= 0) {
      list[existingIndex] = record;
    } else {
      list.insert(0, record);
    }
    _idleLocationsController.add(Map.unmodifiable(_idleLocationsCache));

    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonList = list.take(100).map((r) => r.toJson()).toList();
      await prefs.setString(
          'nova_idle_locations_${record.userId}', jsonEncode(jsonList));
    } catch (_) {}
  }

  Future<void> clearIdleLocations(String userId) async {
    await _ensureUserDataLoaded(userId);
    _idleLocationsCache[userId] = [];
    _idleLocationsController.add(Map.unmodifiable(_idleLocationsCache));
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('nova_idle_locations_$userId');
    } catch (_) {}
  }

  // ==========================================
  // ANOMALY RECORDS (SECTION 6)
  // ==========================================

  Stream<List<AnomalyRecord>> getAnomalies(String userId) {
    return () async* {
      await _ensureUserDataLoaded(userId);
      final sorted = List<AnomalyRecord>.from(_anomaliesCache[userId] ?? [])
        ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
      yield List<AnomalyRecord>.unmodifiable(sorted);
      await for (final map in _anomaliesController.stream) {
        final s = List<AnomalyRecord>.from(map[userId] ?? [])
          ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
        yield List<AnomalyRecord>.unmodifiable(s);
      }
    }();
  }

  Future<void> addAnomaly(AnomalyRecord anomaly) async {
    await _ensureUserDataLoaded(anomaly.userId);
    final list = _anomaliesCache[anomaly.userId] ??= [];
    final existingIndex = list.indexWhere((a) => a.id == anomaly.id);
    if (existingIndex >= 0) {
      list[existingIndex] = anomaly;
    } else {
      list.insert(0, anomaly);
    }
    _anomaliesController.add(Map.unmodifiable(_anomaliesCache));

    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonList = list.take(50).map((a) => a.toJson()).toList();
      await prefs.setString(
          'nova_anomalies_${anomaly.userId}', jsonEncode(jsonList));
    } catch (_) {}
  }

  Future<void> clearAnomalies(String userId) async {
    await _ensureUserDataLoaded(userId);
    _anomaliesCache[userId] = [];
    _anomaliesController.add(Map.unmodifiable(_anomaliesCache));
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('nova_anomalies_$userId');
    } catch (_) {}
  }

  // ==========================================
  // FALL DETECTION EVENTS (SECTION 7)
  // ==========================================

  Stream<List<FallDetectionEvent>> getFallEvents(String userId) {
    return () async* {
      await _ensureUserDataLoaded(userId);
      final sorted =
          List<FallDetectionEvent>.from(_fallEventsCache[userId] ?? [])
            ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
      yield List<FallDetectionEvent>.unmodifiable(sorted);
      await for (final map in _fallEventsController.stream) {
        final s = List<FallDetectionEvent>.from(map[userId] ?? [])
          ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
        yield List<FallDetectionEvent>.unmodifiable(s);
      }
    }();
  }

  Future<void> saveFallEvent(FallDetectionEvent event) async {
    await _ensureUserDataLoaded(event.userId);
    final list = _fallEventsCache[event.userId] ??= [];
    final existingIndex = list.indexWhere((f) => f.id == event.id);
    if (existingIndex >= 0) {
      list[existingIndex] = event;
    } else {
      list.insert(0, event);
    }
    _fallEventsController.add(Map.unmodifiable(_fallEventsCache));

    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonList = list.take(50).map((f) => f.toJson()).toList();
      await prefs.setString(
          'nova_fall_events_${event.userId}', jsonEncode(jsonList));
    } catch (_) {}
  }

  Future<FallDetectionEvent?> getFallEventById(
      String userId, String eventId) async {
    await _ensureUserDataLoaded(userId);
    final list = _fallEventsCache[userId] ?? [];
    try {
      return list.firstWhere((e) => e.id == eventId);
    } catch (_) {
      return null;
    }
  }
}
