import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

class SafetyNotice {
  final String title;
  final String body;
  final DateTime timestamp;
  final bool isHighPriority;
  final String? eventId;

  SafetyNotice({
    required this.title,
    required this.body,
    DateTime? timestamp,
    this.isHighPriority = false,
    this.eventId,
  }) : timestamp = timestamp ?? DateTime.now();
}

class NotificationService {
  static const MethodChannel _channel =
      MethodChannel('com.nova.safety/notifications');

  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;

  StreamController<SafetyNotice> _noticeStreamController =
      StreamController<SafetyNotice>.broadcast();

  StreamController<Map<String, String>> _notificationTapController =
      StreamController<Map<String, String>>.broadcast();

  Stream<SafetyNotice> get onNoticeDispatched {
    if (_noticeStreamController.isClosed) {
      _noticeStreamController = StreamController<SafetyNotice>.broadcast();
    }
    return _noticeStreamController.stream;
  }

  Stream<Map<String, String>> get onNotificationTapped {
    if (_notificationTapController.isClosed) {
      _notificationTapController =
          StreamController<Map<String, String>>.broadcast();
    }
    return _notificationTapController.stream;
  }

  NotificationService._internal() {
    _channel.setMethodCallHandler(_handleNativeMethodCall);
  }

  Map<String, String>? _pendingPayload;

  Future<dynamic> _handleNativeMethodCall(MethodCall call) async {
    if (call.method == 'onNotificationTapped') {
      try {
        final raw = call.arguments;
        if (raw is Map) {
          final mapped =
              raw.map((k, v) => MapEntry(k.toString(), v?.toString() ?? ''));
          if (_notificationTapController.isClosed) {
            _notificationTapController =
                StreamController<Map<String, String>>.broadcast();
          }
          _notificationTapController.add(mapped);
        }
      } catch (e) {
        debugPrint(
            '[NotificationService] onNotificationTapped handler error: $e');
      }
    }
    return null;
  }

  /// Requests notification permission where supported (Android 13+ / iOS)
  Future<bool> requestNotificationPermission() async {
    if (kIsWeb) return true;
    try {
      final status = await Permission.notification.status;
      if (status.isDenied) {
        final result = await Permission.notification.request();
        return result.isGranted;
      }
      return status.isGranted;
    } catch (_) {
      return true;
    }
  }

  /// Dispatches an in-app safety notification and optionally updates native Android notifications
  void dispatchNotice({
    required String title,
    required String body,
    bool isHighPriority = false,
    String? eventId,
  }) {
    if (_noticeStreamController.isClosed) {
      _noticeStreamController = StreamController<SafetyNotice>.broadcast();
    }
    final notice = SafetyNotice(
      title: title,
      body: body,
      isHighPriority: isHighPriority,
      eventId: eventId,
    );
    _noticeStreamController.add(notice);

    if (!kIsWeb && isHighPriority) {
      showFallAlert(
        eventId: eventId ?? 'sos_alert',
        title: title,
        body: body,
      );
    }
  }

  /// Displays persistent Android ongoing foreground monitoring notification
  Future<void> showOngoingMonitoring({
    String title = 'NOVA Safety Active',
    String body = 'Background fall & stationary location monitoring active',
  }) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod('showOngoingMonitoringNotification', {
        'title': title,
        'body': body,
      });
    } catch (e) {
      debugPrint('[NotificationService] showOngoingMonitoring error: $e');
    }
  }

  /// Cancels ongoing monitoring notification
  Future<void> cancelOngoingMonitoring() async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod('cancelOngoingMonitoringNotification');
    } catch (e) {
      debugPrint('[NotificationService] cancelOngoingMonitoring error: $e');
    }
  }

  /// Displays high-priority fall alert notification with PendingIntent to event review
  Future<void> showFallAlert({
    required String eventId,
    required String title,
    required String body,
  }) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod('showFallAlertNotification', {
        'eventId': eventId,
        'title': title,
        'body': body,
      });
    } catch (e) {
      debugPrint('[NotificationService] showFallAlert error: $e');
    }
  }

  /// Cancels fall alert notification
  Future<void> cancelFallAlert() async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod('cancelFallAlertNotification');
    } catch (e) {
      debugPrint('[NotificationService] cancelFallAlert error: $e');
    }
  }

  /// Checks if the app was launched by tapping a fall alert notification
  Future<Map<String, String>?> getLaunchNotification() async {
    if (_pendingPayload != null) {
      final p = _pendingPayload;
      _pendingPayload = null;
      return p;
    }
    if (kIsWeb) return null;
    try {
      final res = await _channel
          .invokeMapMethod<String, String>('getLaunchNotification');
      return res;
    } catch (e) {
      debugPrint('[NotificationService] getLaunchNotification error: $e');
      return null;
    }
  }

  void dispose() {
    if (!_noticeStreamController.isClosed) {
      _noticeStreamController.close();
    }
    if (!_notificationTapController.isClosed) {
      _notificationTapController.close();
    }
  }
}
