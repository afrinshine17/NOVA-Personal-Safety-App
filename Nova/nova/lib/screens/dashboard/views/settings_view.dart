import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../constants/app_config.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/safety_provider.dart';
import '../../../providers/theme_provider.dart';
import '../../../utils/validators.dart';
import '../../../widgets/custom_text_field.dart';
import '../../auth/login_screen.dart';

class SettingsView extends StatelessWidget {
  const SettingsView({super.key});

  void _showEditProfileDialog(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final user = authProvider.currentUser;
    final formKey = GlobalKey<FormState>();
    final usernameController =
        TextEditingController(text: user?.username ?? '');
    final nameController = TextEditingController(text: user?.name ?? '');
    final emailController = TextEditingController(text: user?.email ?? '');
    final phoneController = TextEditingController(text: user?.phone ?? '');

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(
            children: [
              Icon(Icons.edit, color: Color(0xFF1976D2)),
              SizedBox(width: 8),
              Text('Edit Safety Profile'),
            ],
          ),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CustomTextField(
                    controller: usernameController,
                    label: 'Username / Handle',
                    prefixIcon: Icons.alternate_email,
                    validator: Validators.validateUsername,
                  ),
                  const SizedBox(height: 12),
                  CustomTextField(
                    controller: nameController,
                    label: 'Full Name',
                    prefixIcon: Icons.person_outline,
                    validator: Validators.validateName,
                  ),
                  const SizedBox(height: 12),
                  CustomTextField(
                    controller: emailController,
                    label: 'Email Address (Login)',
                    prefixIcon: Icons.email_outlined,
                    keyboardType: TextInputType.emailAddress,
                    validator: Validators.validateEmail,
                  ),
                  const SizedBox(height: 12),
                  CustomTextField(
                    controller: phoneController,
                    label: 'Phone Number',
                    prefixIcon: Icons.phone_outlined,
                    keyboardType: TextInputType.phone,
                    validator: Validators.validatePhone,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                Navigator.pop(ctx);
                final success = await authProvider.updateProfile(
                  username: usernameController.text.trim(),
                  name: nameController.text.trim(),
                  email: emailController.text.trim(),
                  phone: phoneController.text.trim(),
                );
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        success
                            ? 'Profile updated successfully!'
                            : (authProvider.errorMessage ??
                                'Failed to update profile.'),
                      ),
                      backgroundColor: success ? Colors.green : Colors.red,
                    ),
                  );
                }
              },
              child: const Text('Save Changes',
                  style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  void _showLogoutDialog(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    showDialog(
      context: context,
      builder: (BuildContext dContext) {
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Confirm Logout'),
          content: const Text(
            'Are you sure you want to end your active security safety tracking session and sign out?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dContext),
              child: Text('Cancel',
                  style: TextStyle(
                      color: isDark ? Colors.white60 : Colors.black54)),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(dContext); // Close dialog

                // 1. Wipe active user subscriptions and timers
                Provider.of<SafetyProvider>(context, listen: false)
                    .clearUserSession();

                // 2. Fire Auth logout and clear session persistence
                await Provider.of<AuthProvider>(context, listen: false)
                    .signOut();

                if (context.mounted) {
                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(builder: (ctx) => const LoginScreen()),
                    (route) => false,
                  );
                }
              },
              style:
                  ElevatedButton.styleFrom(backgroundColor: theme.primaryColor),
              child:
                  const Text('Logout', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  void _showTestSmsDialog(BuildContext context) {
    final safetyProvider = Provider.of<SafetyProvider>(context, listen: false);
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final contacts = safetyProvider.contacts;
    final userName = authProvider.currentUser?.name ?? 'Alex Mercer';
    final messenger = ScaffoldMessenger.of(context);

    if (contacts.isEmpty) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.info_outline, color: Colors.blue),
              SizedBox(width: 8),
              Text('No Contacts Found'),
            ],
          ),
          content: const Text(
            'Please add at least one emergency contact before sending a test SMS.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }

    String selectedContactId = contacts.first.id;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setState) {
            final selectedContact = contacts.firstWhere(
              (c) => c.id == selectedContactId,
              orElse: () => contacts.first,
            );

            return AlertDialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
              title: const Row(
                children: [
                  Icon(Icons.science_outlined, color: Colors.purple),
                  SizedBox(width: 8),
                  Text('Test Emergency SMS'),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Explicit Test Transmission',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'This sends an explicitly marked test message to verify direct Android SMS delivery without triggering an emergency.',
                    style: TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 16),
                  const Text('Select Recipient:',
                      style:
                          TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade400),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: selectedContactId,
                        isExpanded: true,
                        items: contacts.map((c) {
                          return DropdownMenuItem<String>(
                            value: c.id,
                            child: Text('${c.name} (${c.relationship})'),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setState(() => selectedContactId = val);
                          }
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.purple.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.phone_android,
                            size: 18, color: Colors.purple),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Target: ${selectedContact.phoneNumber}',
                            style: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    final record = await safetyProvider.sendTestSms(
                      recipientName: selectedContact.name,
                      rawPhoneNumber: selectedContact.phoneNumber,
                      userName: userName,
                    );
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(
                          'Test SMS to ${record.recipientName} (${record.maskedPhoneNumber}): ${record.statusDisplay}',
                        ),
                        backgroundColor: record.errorMessage == null
                            ? Colors.green
                            : Colors.red,
                        duration: const Duration(seconds: 4),
                      ),
                    );
                  },
                  style:
                      ElevatedButton.styleFrom(backgroundColor: Colors.purple),
                  child: const Text('Send Test SMS',
                      style: TextStyle(color: Colors.white)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final authProvider = Provider.of<AuthProvider>(context);
    final safetyProvider = Provider.of<SafetyProvider>(context);
    final themeProvider = Provider.of<ThemeProvider>(context);

    final user = authProvider.currentUser;
    final String name = user?.name ?? 'Safety User';
    final String username = user?.username ?? 'alex_mercer';
    final String email = user?.email ?? 'user@safety.com';
    final String phone = user?.phone ?? '+1 555-0199';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings & Preferences',
            style: TextStyle(fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: Colors.transparent,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 11.1 Profile Card with Avatar & Edit Button
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [
                              theme.primaryColor,
                              theme.colorScheme.secondary
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                        child: const Center(
                          child:
                              Icon(Icons.person, color: Colors.white, size: 28),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 17),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '@$username',
                              style: TextStyle(
                                fontSize: 13,
                                color: theme.primaryColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              email,
                              style: TextStyle(
                                fontSize: 12,
                                color: isDark
                                    ? Colors.grey.shade400
                                    : Colors.grey.shade600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              phone,
                              style: TextStyle(
                                fontSize: 12,
                                color: isDark
                                    ? Colors.grey.shade400
                                    : Colors.grey.shade600,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => _showEditProfileDialog(context),
                        icon: const Icon(Icons.edit_outlined),
                        color: theme.colorScheme.secondary,
                        tooltip: 'Edit Profile',
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),
              const Padding(
                padding: EdgeInsets.only(left: 8.0, bottom: 8.0),
                child: Text(
                  'APPEARANCE & THEME',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey,
                      letterSpacing: 0.5),
                ),
              ),

              // 11.2 Theme Selection Switch
              Card(
                child: SwitchListTile(
                  secondary:
                      Icon(Icons.dark_mode_outlined, color: theme.primaryColor),
                  title: const Text('Dark Theme Mode',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  subtitle:
                      const Text('Switches between light and dark palettes'),
                  value: themeProvider.isDarkMode,
                  onChanged: (val) {
                    themeProvider.toggleTheme(val);
                  },
                ),
              ),

              const SizedBox(height: 18),
              const Padding(
                padding: EdgeInsets.only(left: 8.0, bottom: 8.0),
                child: Text(
                  'SAFETY & SENSOR TRIGGERS',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey,
                      letterSpacing: 0.5),
                ),
              ),

              // 11.3 Smart Detection Triggers
              Card(
                child: SwitchListTile(
                  secondary: Icon(Icons.flash_on_outlined,
                      color: Colors.purple.shade600),
                  title: const Text('Smart Detection Triggers',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  subtitle: const Text(
                      'Enables automatic background fall anomaly scans'),
                  value: safetyProvider.emergencyTriggerEnabled,
                  onChanged: (val) {
                    safetyProvider.toggleEmergencyTrigger(val);
                  },
                ),
              ),
              const SizedBox(height: 12),

              // 11.4 Safety Notifications Switch
              Card(
                child: SwitchListTile(
                  secondary: Icon(Icons.notifications_active_outlined,
                      color: theme.colorScheme.secondary),
                  title: const Text('Safety Push Notices',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  subtitle: const Text(
                      'Local notifications for simulated SOS and status updates'),
                  value: safetyProvider.notificationsEnabled,
                  onChanged: (val) {
                    safetyProvider.toggleNotifications(val);
                  },
                ),
              ),
              const SizedBox(height: 12),

              // Automatic SOS SMS Alerts Switch
              Card(
                child: SwitchListTile(
                  secondary: const Icon(Icons.sms_outlined, color: Colors.teal),
                  title: const Text('Automatic SOS SMS Alerts',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  subtitle: const Text(
                      'Directly dispatches emergency SMS alerts to your contacts upon SOS trigger. Standard carrier charges may apply.'),
                  value: safetyProvider.autoSmsAlertsEnabled,
                  onChanged: (val) {
                    safetyProvider.toggleAutoSmsAlerts(val);
                  },
                ),
              ),
              const SizedBox(height: 12),

              // Stationary Location Monitoring Switch (Section 5)
              Card(
                child: SwitchListTile(
                  secondary:
                      const Icon(Icons.hourglass_bottom, color: Colors.blue),
                  title: const Text('Stationary Location Monitoring',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  subtitle: const Text(
                      'Monitors and records when device remains motionless for more than 5 minutes to detect unusual inactivity.'),
                  value: safetyProvider.idleLocationMonitoringEnabled,
                  onChanged: (val) {
                    safetyProvider.toggleIdleLocationMonitoring(val);
                  },
                ),
              ),
              const SizedBox(height: 12),

              // Test Emergency SMS Card
              Card(
                child: ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.purple.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.science_outlined,
                        color: Colors.purple),
                  ),
                  title: const Text('Test Emergency SMS Alert',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  subtitle: const Text(
                      'Send an explicitly marked test SMS to a contact without triggering an emergency.'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _showTestSmsDialog(context),
                ),
              ),

              const SizedBox(height: 24),
              const Padding(
                padding: EdgeInsets.only(left: 8.0, bottom: 8.0),
                child: Text(
                  'SYSTEM INFORMATION',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey,
                      letterSpacing: 0.5),
                ),
              ),

              // 11.5 About Card with Version v1.0.0+1
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.health_and_safety,
                              color: theme.primaryColor, size: 24),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text(
                              'NOVA — Personal Safety System',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 14),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: theme.primaryColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              AppConfig.appVersion,
                              style: TextStyle(
                                color: theme.primaryColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Offline-capable emergency response platform featuring simulated fall anomaly detection, GPS tracking, and instant safety incident workflows.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: isDark
                              ? Colors.grey.shade400
                              : Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // 11.5 Logout Action
              Card(
                color: theme.primaryColor.withValues(alpha: 0.08),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                      color: theme.primaryColor.withValues(alpha: 0.3)),
                ),
                child: ListTile(
                  leading: const Icon(Icons.exit_to_app, color: Colors.red),
                  title: const Text(
                    'Logout from Session',
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.red,
                        fontSize: 15),
                  ),
                  trailing:
                      const Icon(Icons.keyboard_arrow_right, color: Colors.red),
                  onTap: () => _showLogoutDialog(context),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
