import 'package:flutter/foundation.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import '../services/emergency_sms_service.dart';

class DeviceContactItem {
  final String id;
  final String displayName;
  final List<String> phoneNumbers;

  DeviceContactItem({
    required this.id,
    required this.displayName,
    required this.phoneNumbers,
  });
}

/// Service handling device contact picker and native contact list querying
class DeviceContactsService {
  /// Queries or requests READ_CONTACTS permission
  Future<bool> requestPermission() async {
    try {
      final status =
          await FlutterContacts.permissions.request(PermissionType.read);
      return status == PermissionStatus.granted;
    } catch (e) {
      debugPrint('[DeviceContactsService] permission request error: $e');
      return false;
    }
  }

  /// Opens the native system contact picker directly
  Future<DeviceContactItem?> pickContactFromNativePicker() async {
    try {
      final contact = await FlutterContacts.native.showPicker(
        properties: {ContactProperty.phone},
      );
      if (contact == null) return null;

      final numbers = contact.phones
          .map((p) => p.number.trim())
          .where((phoneNum) =>
              EmergencySmsService.validateAndNormalizePhoneNumber(phoneNum) !=
              null)
          .toList();

      final contactName = contact.displayName ?? 'Unnamed Contact';
      final contactId =
          contact.id ?? DateTime.now().millisecondsSinceEpoch.toString();

      return DeviceContactItem(
        id: contactId,
        displayName: contactName,
        phoneNumbers: numbers,
      );
    } catch (e) {
      debugPrint('[DeviceContactsService] native picker error: $e');
      return null;
    }
  }

  /// Fetches available device contacts with phone numbers
  Future<List<DeviceContactItem>> getDeviceContacts() async {
    try {
      final hasPerm = await requestPermission();
      if (!hasPerm) return [];

      final contacts = await FlutterContacts.getAll(
        properties: {ContactProperty.phone},
      );

      final List<DeviceContactItem> results = [];

      for (final c in contacts) {
        final numbers = c.phones
            .map((p) => p.number.trim())
            .where((phoneNum) =>
                EmergencySmsService.validateAndNormalizePhoneNumber(phoneNum) !=
                null)
            .toList();

        final name = c.displayName;
        if (numbers.isNotEmpty && name != null && name.trim().isNotEmpty) {
          results.add(DeviceContactItem(
            id: c.id ?? DateTime.now().millisecondsSinceEpoch.toString(),
            displayName: name.trim(),
            phoneNumbers: numbers,
          ));
        }
      }

      // Sort alphabetically
      results.sort((a, b) =>
          a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()));
      return results;
    } catch (e) {
      debugPrint('[DeviceContactsService] fetch error: $e');
      return [];
    }
  }
}
