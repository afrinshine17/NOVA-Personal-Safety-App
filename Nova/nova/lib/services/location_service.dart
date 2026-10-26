import 'dart:async';
import 'package:geolocator/geolocator.dart';

class SafetyLocation {
  final double latitude;
  final double longitude;
  final DateTime timestamp;
  final bool isDemoFallback;
  final String statusDescription;
  final double accuracy;

  const SafetyLocation({
    required this.latitude,
    required this.longitude,
    required this.timestamp,
    required this.isDemoFallback,
    required this.statusDescription,
    this.accuracy = 5.0,
  });

  /// Factory for the official demo fallback coordinates specified in Section 8:
  /// ~9.53° N, 76.53° E. Never reported as live GPS.
  factory SafetyLocation.demoFallback(
      {String reason = 'Offline Demo Simulation', double accuracy = 15.0}) {
    return SafetyLocation(
      latitude: 9.5300,
      longitude: 76.5300,
      timestamp: DateTime.now(),
      isDemoFallback: true,
      statusDescription: 'FALLBACK (DEMO 9.53° N, 76.53° E) - $reason',
      accuracy: accuracy,
    );
  }
}

class LocationService {
  final StreamController<SafetyLocation> _locationController =
      StreamController<SafetyLocation>.broadcast();
  StreamSubscription<Position>? _geolocatorSubscription;
  Timer? _mockDriftTimer;

  // Demo fallback seed coords
  double _fallbackLat = 9.5300;
  double _fallbackLon = 76.5300;
  bool _useLiveGps = false;

  SafetyLocation _lastLocation =
      SafetyLocation.demoFallback(reason: 'Initial Standby');

  SafetyLocation get lastLocation => _lastLocation;
  Stream<SafetyLocation> get locationStream => _locationController.stream;

  LocationService() {
    _initService();
  }

  void _initService() {
    // Start gentle simulation drift for offline radar and dashboard visualization
    _mockDriftTimer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (!_useLiveGps) {
        _fallbackLat += (0.00008 - (0.00016 * (timer.tick % 2)));
        _fallbackLon += (0.00012 - (0.00024 * ((timer.tick + 1) % 2)));
        _lastLocation = SafetyLocation(
          latitude: _fallbackLat,
          longitude: _fallbackLon,
          timestamp: DateTime.now(),
          isDemoFallback: true,
          statusDescription: 'FALLBACK (SIMULATED 9.53° N, 76.53° E)',
        );
        if (!_locationController.isClosed) {
          _locationController.add(_lastLocation);
        }
      }
    });
  }

  /// Request runtime location permissions cleanly
  Future<bool> requestLocationPermission() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return false;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          return false;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        return false;
      }

      return permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always;
    } catch (_) {
      // In testing environments or platforms without native geolocator
      return false;
    }
  }

  /// Check if device location service is enabled
  Future<bool> isLocationServiceEnabled() async {
    try {
      return await Geolocator.isLocationServiceEnabled();
    } catch (_) {
      return false;
    }
  }

  /// Open app or device location settings if permanently denied
  Future<bool> openSettings() async {
    try {
      return await Geolocator.openLocationSettings();
    } catch (_) {
      return false;
    }
  }

  /// Obtains the latest available location, falling back safely if unavailable
  Future<SafetyLocation> getCurrentLocation() async {
    try {
      final hasPermission = await requestLocationPermission();
      if (!hasPermission) {
        _lastLocation =
            SafetyLocation.demoFallback(reason: 'Permission Denied');
        return _lastLocation;
      }

      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 5),
      );

      _useLiveGps = true;
      _lastLocation = SafetyLocation(
        latitude: pos.latitude,
        longitude: pos.longitude,
        timestamp: pos.timestamp,
        isDemoFallback: false,
        statusDescription: 'LIVE GPS SATELLITE FIX',
        accuracy: pos.accuracy,
      );
      if (!_locationController.isClosed) {
        _locationController.add(_lastLocation);
      }
      return _lastLocation;
    } catch (e) {
      try {
        final lastPos = await Geolocator.getLastKnownPosition();
        if (lastPos != null) {
          _lastLocation = SafetyLocation(
            latitude: lastPos.latitude,
            longitude: lastPos.longitude,
            timestamp: lastPos.timestamp,
            isDemoFallback: false,
            statusDescription: 'LAST KNOWN GPS FIX',
            accuracy: lastPos.accuracy,
          );
          if (!_locationController.isClosed) {
            _locationController.add(_lastLocation);
          }
          return _lastLocation;
        }
      } catch (_) {}

      _lastLocation =
          SafetyLocation.demoFallback(reason: 'GPS Fix Timeout / Unavailable');
      return _lastLocation;
    }
  }

  /// Starts live location updates
  void startTracking() {
    _geolocatorSubscription?.cancel();
    try {
      _geolocatorSubscription = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 10,
        ),
      ).listen(
        (Position pos) {
          _useLiveGps = true;
          _lastLocation = SafetyLocation(
            latitude: pos.latitude,
            longitude: pos.longitude,
            timestamp: pos.timestamp,
            isDemoFallback: false,
            statusDescription: 'LIVE GPS SATELLITE STREAM',
            accuracy: pos.accuracy,
          );
          if (!_locationController.isClosed) {
            _locationController.add(_lastLocation);
          }
        },
        onError: (_) {
          _useLiveGps = false;
        },
      );
    } catch (_) {
      _useLiveGps = false;
    }
  }

  void stopTracking() {
    _geolocatorSubscription?.cancel();
    _geolocatorSubscription = null;
  }

  void dispose() {
    stopTracking();
    _mockDriftTimer?.cancel();
    _locationController.close();
  }
}
