import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../providers/safety_provider.dart';
import '../../../utils/helpers.dart';

class ActivityView extends StatelessWidget {
  const ActivityView({super.key});

  IconData _getEventIcon(String action) {
    switch (action) {
      case 'SOS Activated':
        return Icons.warning_amber_rounded;
      case 'SOS Resolved':
        return Icons.verified_user;
      case 'Location Updated':
        return Icons.my_location;
      case 'Contact Added':
        return Icons.person_add_alt_1;
      case 'Contact Modified':
        return Icons.manage_accounts;
      case 'Contact Removed':
      case 'Contact Deleted':
        return Icons.person_remove;
      case 'Profile Updated':
        return Icons.badge;
      case 'Fall-anomaly alert':
      case 'Fall Anomaly Test':
      case 'Suspected Fall Detected':
      case 'Simulated Fall Anomaly':
        return Icons.personal_injury;
      case 'Fall Check Cancelled':
        return Icons.check_circle_outline;
      case 'Stationary Period Detected':
        return Icons.hourglass_bottom;
      case 'Movement Resumed':
        return Icons.directions_walk;
      case 'Safety Anomaly Flagged':
        return Icons.warning_amber_rounded;
      case 'Safety Check Confirmed':
        return Icons.health_and_safety;
      case 'Settings Changed':
        return Icons.tune;
      case 'SOS SMS Sent':
        return Icons.sms;
      case 'SOS SMS Failed':
        return Icons.sms_failed;
      case 'Test SMS Sent':
        return Icons.mark_email_read;
      case 'Test SMS Failed':
        return Icons.sms_failed;
      case 'SMS App Fallback':
        return Icons.open_in_new;
      case 'Login':
        return Icons.lock_open;
      case 'Logout':
        return Icons.power_settings_new;
      default:
        return Icons.info_outline;
    }
  }

  Color _getEventColor(String action) {
    switch (action) {
      case 'SOS Activated':
        return const Color(0xFFD32F2F); // Red
      case 'SOS Resolved':
        return const Color(0xFF2E7D32); // Safe Green
      case 'Location Updated':
        return const Color(0xFF1976D2); // Safety Blue
      case 'Contact Added':
        return const Color(0xFF00897B); // Teal
      case 'Contact Modified':
        return Colors.indigo;
      case 'Contact Removed':
      case 'Contact Deleted':
        return Colors.orange.shade800;
      case 'Profile Updated':
        return const Color(0xFF8E24AA); // AI Purple
      case 'Fall-anomaly alert':
      case 'Fall Anomaly Test':
      case 'Simulated Fall Anomaly':
        return Colors.amber.shade900;
      case 'Suspected Fall Detected':
        return const Color(0xFFD32F2F); // High alert Red
      case 'Fall Check Cancelled':
        return const Color(0xFF2E7D32); // Safe Green
      case 'Stationary Period Detected':
        return Colors.blueGrey;
      case 'Movement Resumed':
        return Colors.teal;
      case 'Safety Anomaly Flagged':
        return Colors.orange.shade800;
      case 'Safety Check Confirmed':
        return Colors.green;
      case 'Settings Changed':
        return Colors.blueGrey;
      case 'SOS SMS Sent':
        return const Color(0xFF00897B); // Teal
      case 'SOS SMS Failed':
        return const Color(0xFFD32F2F); // Red
      case 'Test SMS Sent':
        return Colors.cyan.shade700;
      case 'Test SMS Failed':
        return Colors.orange.shade800;
      case 'SMS App Fallback':
        return Colors.blue;
      case 'Login':
        return Colors.deepPurple;
      case 'Logout':
        return Colors.grey;
      default:
        return Colors.blueGrey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final safetyProvider = Provider.of<SafetyProvider>(context);
    final logs = safetyProvider.logs;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Activity Timeline',
            style: TextStyle(fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: Colors.transparent,
      ),
      body: SafeArea(
        child: safetyProvider.isLogsLoading
            ? const Center(child: CircularProgressIndicator())
            : logs.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.timeline,
                            size: 80,
                            color: Colors.grey.withValues(alpha: 0.35)),
                        const SizedBox(height: 16),
                        const Text(
                          'No Timeline Events Yet',
                          style: TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Activities like SOS alerts, location updates, and contact edits will appear here.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: isDark
                                ? Colors.grey.shade400
                                : Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 10),
                    itemCount: logs.length,
                    itemBuilder: (context, index) {
                      final log = logs[index];
                      final color = _getEventColor(log.action);
                      final icon = _getEventIcon(log.action);
                      final isLast = index == logs.length - 1;

                      return IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Vertical connecting line and event indicator dot
                            Column(
                              children: [
                                const SizedBox(height: 4),
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: color.withValues(alpha: 0.12),
                                    shape: BoxShape.circle,
                                    border: Border.all(color: color, width: 2),
                                  ),
                                  child: Center(
                                    child: Icon(icon, color: color, size: 18),
                                  ),
                                ),
                                if (!isLast)
                                  Expanded(
                                    child: Container(
                                      width: 2,
                                      color: color.withValues(alpha: 0.3),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(width: 16),
                            // Event Details Card
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 20.0),
                                child: Card(
                                  child: Padding(
                                    padding: const EdgeInsets.all(16.0),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text(
                                              log.action,
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 14,
                                                color: color,
                                              ),
                                            ),
                                            Text(
                                              Helpers.getElapsedTime(
                                                  log.timestamp),
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold,
                                                color: isDark
                                                    ? Colors.grey.shade400
                                                    : Colors.grey.shade600,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          log.details,
                                          style: TextStyle(
                                            fontSize: 13,
                                            height: 1.3,
                                            color: isDark
                                                ? Colors.grey.shade300
                                                : Colors.grey.shade800,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          Helpers.formatTimestamp(
                                              log.timestamp),
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: isDark
                                                ? Colors.grey.shade500
                                                : Colors.grey.shade500,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}
