import 'package:battery_plus/battery_plus.dart';

class Helpers {
  Helpers._();

  static final Battery _battery = Battery();

  /// Fetches device battery level using battery_plus
  static Future<int> getBatteryLevel() async {
    try {
      return await _battery.batteryLevel;
    } catch (_) {
      return 85; // Fallback mock value in case of platform channel issues
    }
  }

  /// Formats date for display in logs
  static String formatTimestamp(DateTime dateTime) {
    final hour = dateTime.hour.toString().padLeft(2, '0');
    final minute = dateTime.minute.toString().padLeft(2, '0');
    final second = dateTime.second.toString().padLeft(2, '0');
    return '$hour:$minute:$second - ${dateTime.day}/${dateTime.month}/${dateTime.year}';
  }

  /// Returns time elapsed string
  static String getElapsedTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inSeconds < 60) {
      return 'just now';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    } else {
      return '${difference.inDays}d ago';
    }
  }
}
