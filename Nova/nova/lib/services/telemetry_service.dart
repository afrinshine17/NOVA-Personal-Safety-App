import 'dart:async';
import 'dart:math';
import '../models/telemetry_model.dart';

class TelemetryService {
  final Random _random = Random();
  Timer? _telemetryTimer;
  final StreamController<TelemetryModel> _telemetryController =
      StreamController<TelemetryModel>.broadcast();
  final List<String> _consoleLogs = [];
  final StreamController<List<String>> _consoleController =
      StreamController<List<String>>.broadcast();

  TelemetryModel _currentTelemetry = TelemetryModel.initial();
  bool _isDeterministicForTests = false;
  bool _isMonitoringActive = false;
  bool _smartFallDetectionEnabled = true;

  // Callback when an anomaly is automatically detected
  void Function(TelemetryModel)? onAnomalyDetected;

  TelemetryModel get currentTelemetry => _currentTelemetry;
  Stream<TelemetryModel> get telemetryStream => _telemetryController.stream;
  List<String> get consoleLogs => List.unmodifiable(_consoleLogs);
  Stream<List<String>> get consoleLogsStream => _consoleController.stream;
  bool get isMonitoringActive => _isMonitoringActive;
  bool get smartFallDetectionEnabled => _smartFallDetectionEnabled;

  void setDeterministicMode(bool deterministic) {
    _isDeterministicForTests = deterministic;
  }

  void setSmartDetectionEnabled(bool enabled) {
    _smartFallDetectionEnabled = enabled;
  }

  /// Starts periodic simulated telemetry streaming (~5 second intervals)
  void startMonitoring() {
    if (_isMonitoringActive) return;
    _isMonitoringActive = true;

    addConsoleLog('NOVA Diagnostic Telemetry Engine started [Simulated Mode]');
    addConsoleLog('Offline sensor simulation pipeline connected');
    addConsoleLog(
        '[INFO] Smartwatch health monitoring is reserved for future integration.');

    _telemetryTimer?.cancel();
    _telemetryTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      generateTick();
    });
  }

  void stopMonitoring() {
    _telemetryTimer?.cancel();
    _telemetryTimer = null;
    _isMonitoringActive = false;
    addConsoleLog('NOVA Diagnostic Telemetry Engine paused');
  }

  /// Generates a single tick of operational telemetry (excluding physiological vitals)
  TelemetryModel generateTick({bool forceAnomaly = false}) {
    double fallConf;
    String fallStat;
    double voiceConf;
    String voiceStat;
    String route;

    if (_isDeterministicForTests) {
      fallConf = forceAnomaly ? 0.94 : 0.98;
      fallStat = forceAnomaly ? 'Fall Anomaly' : 'Safe';
      voiceConf = 0.92;
      voiceStat = 'Normal';
      route = 'Safe Route';
    } else {
      if (forceAnomaly) {
        fallConf = 0.92 + (_random.nextDouble() * 0.07);
        fallStat = 'Fall Anomaly';
      } else {
        // Automatic anomaly only if smart detection enabled
        final shouldSpike =
            _smartFallDetectionEnabled && (_random.nextDouble() < 0.08);
        fallStat = shouldSpike ? 'Fall Anomaly' : 'Safe';
        fallConf = shouldSpike
            ? (0.88 + (_random.nextDouble() * 0.10))
            : (0.95 + (_random.nextDouble() * 0.04));
      }

      voiceConf = 0.82 + (_random.nextDouble() * 0.16);
      voiceStat = (voiceConf > 0.95 && _random.nextDouble() < 0.10)
          ? 'Distress'
          : 'Normal';
      route = _random.nextDouble() < 0.05
          ? 'Route Deviation Warning'
          : 'Safe Route';
    }

    _currentTelemetry = TelemetryModel(
      fallConfidence: fallConf.clamp(0.0, 1.0),
      fallStatus: fallStat,
      voiceConfidence: voiceConf.clamp(0.0, 1.0),
      voiceStatus: voiceStat,
      routeStatus: route,
      timestamp: DateTime.now(),
      isSimulated: true,
    );

    if (!_telemetryController.isClosed) {
      _telemetryController.add(_currentTelemetry);
    }

    // Log operational sensor metrics to console (no simulated heart rate / BPM)
    final timeStr =
        _currentTelemetry.timestamp.toIso8601String().substring(11, 19);
    addConsoleLog(
        '[$timeStr] Fall Scan: ${_currentTelemetry.fallStatus} (${(_currentTelemetry.fallConfidence * 100).toStringAsFixed(1)}%)');
    addConsoleLog(
        '[$timeStr] Voice Diagnostic: ${_currentTelemetry.voiceStatus} (${(_currentTelemetry.voiceConfidence * 100).toStringAsFixed(1)}%)');
    addConsoleLog('[$timeStr] Route Track: ${_currentTelemetry.routeStatus}');

    if (_currentTelemetry.fallStatus == 'Fall Anomaly' &&
        onAnomalyDetected != null) {
      onAnomalyDetected!(_currentTelemetry);
    }

    return _currentTelemetry;
  }

  void addConsoleLog(String message) {
    _consoleLogs.insert(0, message);
    if (_consoleLogs.length > 50) {
      _consoleLogs.removeRange(50, _consoleLogs.length);
    }
    if (!_consoleController.isClosed) {
      _consoleController.add(List.unmodifiable(_consoleLogs));
    }
  }

  void dispose() {
    _telemetryTimer?.cancel();
    _telemetryController.close();
    _consoleController.close();
  }
}
