import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/emergency_contact_model.dart';
import '../models/sms_delivery_record.dart';

/// Service responsible for dispatching emergency SOS SMS alerts and test notifications.
/// Communicates with Android native telephony layer via MethodChannel `com.nova.safety/sms`
/// with graceful fallback to native SMS messaging apps and simulated testing modes.
class EmergencySmsService {
  static const MethodChannel _channel = MethodChannel('com.nova.safety/sms');

  final bool isSimulatedMode;

  EmergencySmsService({this.isSimulatedMode = false});

  /// Normalizes and validates phone numbers.
  /// Strips formatting characters (spaces, hyphens, parentheses).
  /// Returns normalized string or null if invalid.
  static String? validateAndNormalizePhoneNumber(String rawNumber) {
    final trimmed = rawNumber.trim();
    if (trimmed.isEmpty) return null;

    // Preserve leading '+' for international format, strip all other non-digits
    final hasPlus = trimmed.startsWith('+');
    final digitsOnly = trimmed.replaceAll(RegExp(r'\D'), '');

    if (digitsOnly.length < 7 || digitsOnly.length > 15) {
      return null;
    }

    return hasPlus ? '+$digitsOnly' : digitsOnly;
  }

  /// Checks if device has cellular telephony hardware capable of sending SMS
  Future<bool> canSendSms() async {
    if (isSimulatedMode || kIsWeb) return true;
    try {
      final bool? result = await _channel.invokeMethod<bool>('canSendSms');
      return result ?? false;
    } catch (e) {
      debugPrint('[EmergencySmsService] canSendSms error: $e');
      return false;
    }
  }

  /// Checks if SEND_SMS runtime permission has been granted
  Future<bool> hasSmsPermission() async {
    if (isSimulatedMode || kIsWeb) return true;
    try {
      final bool? result =
          await _channel.invokeMethod<bool>('hasSmsPermission');
      return result ?? false;
    } catch (e) {
      debugPrint('[EmergencySmsService] hasSmsPermission error: $e');
      return false;
    }
  }

  /// Requests Android SEND_SMS runtime permission
  Future<bool> requestSmsPermission() async {
    if (isSimulatedMode || kIsWeb) return true;
    try {
      final bool? result =
          await _channel.invokeMethod<bool>('requestSmsPermission');
      return result ?? false;
    } catch (e) {
      debugPrint('[EmergencySmsService] requestSmsPermission error: $e');
      return false;
    }
  }

  /// Constructs standard emergency SOS message text.
  /// If [isFallbackLocation] is true or coordinates are null, explicitly indicates
  /// that live GPS is unavailable and omits fabricated map coordinates.
  /// Constructs standard emergency SOS message text.
  /// If [isFallbackLocation] is true or coordinates are null, explicitly indicates
  /// that live GPS is unavailable and omits fabricated map coordinates.
  static String buildEmergencyMessage({
    required String userName,
    required DateTime timestamp,
    required String incidentId,
    double? latitude,
    double? longitude,
    bool isFallbackLocation = false,
    bool isLocationStale = false,
    DateTime? locationTimestamp,
    double? accuracy,
  }) {
    final buffer = StringBuffer();
    buffer.writeln('🚨 NOVA EMERGENCY SOS ALERT');
    buffer.writeln('User: $userName');
    buffer.writeln('URGENT: I require immediate emergency assistance.');

    if (latitude != null && longitude != null && !isFallbackLocation) {
      final latStr = latitude.toStringAsFixed(6);
      final lngStr = longitude.toStringAsFixed(6);
      final locType =
          isLocationStale ? 'LAST KNOWN LOCATION' : 'CURRENT LOCATION';
      buffer.writeln('$locType: https://maps.google.com/?q=$latStr,$lngStr');
      if (accuracy != null && accuracy > 0) {
        buffer.writeln('Accuracy: ±${accuracy.toStringAsFixed(1)}m');
      }
      if (locationTimestamp != null && isLocationStale) {
        buffer.writeln(
            'Recorded: ${locationTimestamp.toLocal().toString().split('.').first}');
      }
    } else {
      buffer.writeln('Location: Live GPS unavailable at time of alert.');
    }

    buffer.writeln(
        'Incident Time: ${timestamp.toLocal().toString().split('.').first}');
    buffer.write('Ref: #$incidentId');

    return buffer.toString();
  }

  /// Constructs explicitly marked diagnostic test SMS message text
  static String buildTestMessage({
    required String userName,
    required DateTime timestamp,
  }) {
    final buffer = StringBuffer();
    buffer.writeln('🧪 NOVA EMERGENCY SMS TEST');
    buffer.writeln('Sender: $userName');
    buffer.writeln(
        'NOTICE: This is an automated TEST from the NOVA Personal Safety system.');
    buffer.writeln('No actual emergency has occurred.');
    buffer.writeln(
        'Test Timestamp: ${timestamp.toLocal().toString().split('.').first}');
    buffer.write(
        'Ref: #TEST-${timestamp.millisecondsSinceEpoch.toRadixString(16).toUpperCase()}');
    return buffer.toString();
  }

  /// Sends direct SMS via Android SmsManager
  Future<SmsDeliveryRecord> sendDirectSms({
    required String recipientName,
    required String rawPhoneNumber,
    required String message,
    required String incidentId,
  }) async {
    final normalized = validateAndNormalizePhoneNumber(rawPhoneNumber);
    if (normalized == null) {
      return SmsDeliveryRecord(
        recipientName: recipientName,
        phoneNumber: rawPhoneNumber,
        status: SmsDeliveryStatus.failed,
        timestamp: DateTime.now(),
        errorMessage: 'Invalid or missing phone number format',
        incidentId: incidentId,
        isSimulated: isSimulatedMode,
      );
    }

    if (isSimulatedMode) {
      await Future.delayed(const Duration(milliseconds: 200));
      return SmsDeliveryRecord(
        recipientName: recipientName,
        phoneNumber: normalized,
        status: SmsDeliveryStatus.submitted,
        timestamp: DateTime.now(),
        incidentId: incidentId,
        isSimulated: true,
      );
    }

    try {
      final Map<dynamic, dynamic>? res =
          await _channel.invokeMethod<Map<dynamic, dynamic>>('sendDirectSms', {
        'phoneNumber': normalized,
        'message': message,
      });

      final statusStr = res?['status'] as String? ?? 'unknown';
      final errorStr = res?['error'] as String?;

      if (statusStr == 'submitted') {
        return SmsDeliveryRecord(
          recipientName: recipientName,
          phoneNumber: normalized,
          status: SmsDeliveryStatus.submitted,
          timestamp: DateTime.now(),
          incidentId: incidentId,
          isSimulated: false,
        );
      } else {
        return SmsDeliveryRecord(
          recipientName: recipientName,
          phoneNumber: normalized,
          status: SmsDeliveryStatus.failed,
          timestamp: DateTime.now(),
          errorMessage: errorStr ?? 'Direct SMS transmission failed',
          incidentId: incidentId,
          isSimulated: false,
        );
      }
    } on PlatformException catch (pe) {
      return SmsDeliveryRecord(
        recipientName: recipientName,
        phoneNumber: normalized,
        status: SmsDeliveryStatus.failed,
        timestamp: DateTime.now(),
        errorMessage: pe.message ?? pe.code,
        incidentId: incidentId,
        isSimulated: false,
      );
    } catch (e) {
      return SmsDeliveryRecord(
        recipientName: recipientName,
        phoneNumber: normalized,
        status: SmsDeliveryStatus.failed,
        timestamp: DateTime.now(),
        errorMessage: e.toString(),
        incidentId: incidentId,
        isSimulated: false,
      );
    }
  }

  /// Opens native SMS composer for a single recipient
  Future<bool> openComposerForRecipient({
    required String rawPhoneNumber,
    required String message,
  }) async {
    final normalized = validateAndNormalizePhoneNumber(rawPhoneNumber);
    if (normalized == null) return false;
    if (isSimulatedMode) return true;

    try {
      final res =
          await _channel.invokeMethod<Map<dynamic, dynamic>>('openSmsApp', {
        'phoneNumber': normalized,
        'message': message,
      });
      return res?['status'] == 'composer_opened' ||
          res?['status'] == 'fallback_opened';
    } catch (e) {
      debugPrint('[EmergencySmsService] openComposerForRecipient error: $e');
      return false;
    }
  }

  /// Opens native messaging app as fallback prefilled with recipients and message
  Future<bool> openFallbackSmsApp({
    required List<String> phoneNumbers,
    required String message,
  }) async {
    if (phoneNumbers.isEmpty) return false;
    final firstNum = phoneNumbers.first;
    return openComposerForRecipient(
      rawPhoneNumber: firstNum,
      message: message,
    );
  }

  /// Dispatches emergency SOS SMS to all eligible contacts in sequence,
  /// collecting individual delivery records without letting single contact failures abort others.
  Future<List<SmsDeliveryRecord>> dispatchEmergencySosSms({
    required String userName,
    required DateTime timestamp,
    required String incidentId,
    required List<EmergencyContactModel> contacts,
    double? latitude,
    double? longitude,
    bool isFallbackLocation = false,
  }) async {
    final message = buildEmergencyMessage(
      userName: userName,
      timestamp: timestamp,
      incidentId: incidentId,
      latitude: latitude,
      longitude: longitude,
      isFallbackLocation: isFallbackLocation,
    );

    final List<SmsDeliveryRecord> records = [];

    for (final contact in contacts.take(5)) {
      final record = await sendDirectSms(
        recipientName: contact.name,
        rawPhoneNumber: contact.phoneNumber,
        message: message,
        incidentId: incidentId,
      );
      records.add(record);
    }

    return records;
  }
}
