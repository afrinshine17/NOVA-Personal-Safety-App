import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../constants/app_config.dart';
import '../../../models/emergency_contact_model.dart';
import '../../../services/emergency_sms_service.dart';
import '../../../providers/safety_provider.dart';
import '../../../utils/validators.dart';
import '../../../widgets/custom_button.dart';
import '../../../widgets/custom_text_field.dart';

class ContactsView extends StatefulWidget {
  const ContactsView({super.key});

  @override
  State<ContactsView> createState() => _ContactsViewState();
}

class _ContactsViewState extends State<ContactsView> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _relationshipController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _relationshipController.dispose();
    super.dispose();
  }

  void _showContactForm({
    EmergencyContactModel? contact,
    String? initialName,
    String? initialPhone,
  }) {
    if (contact != null) {
      _nameController.text = contact.name;
      _phoneController.text = contact.phoneNumber;
      _relationshipController.text = contact.relationship;
    } else {
      _nameController.text = initialName ?? '';
      _phoneController.text = initialPhone ?? '';
      _relationshipController.clear();
    }

    final isEdit = contact != null;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
            top: 24,
            left: 24,
            right: 24,
          ),
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isEdit ? 'Modify Contact' : 'New Emergency Contact',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 18),
                  CustomTextField(
                    controller: _nameController,
                    label: 'Contact Name',
                    prefixIcon: Icons.person_outline,
                    validator: Validators.validateName,
                  ),
                  const SizedBox(height: 14),
                  CustomTextField(
                    controller: _phoneController,
                    label: 'Phone Number',
                    prefixIcon: Icons.phone_outlined,
                    keyboardType: TextInputType.phone,
                    validator: Validators.validatePhone,
                  ),
                  const SizedBox(height: 14),
                  CustomTextField(
                    controller: _relationshipController,
                    label:
                        'Relationship (e.g. Spouse, Doctor, Sibling, Friend)',
                    prefixIcon: Icons.family_restroom,
                    validator: (val) =>
                        Validators.validateRequired(val, 'Relationship'),
                  ),
                  const SizedBox(height: 24),
                  CustomButton(
                    text: isEdit ? 'Save Changes' : 'Add Contact',
                    onPressed: () async {
                      if (!_formKey.currentState!.validate()) return;

                      final safetyProvider =
                          Provider.of<SafetyProvider>(context, listen: false);
                      final navigator = Navigator.of(context);
                      final messenger = ScaffoldMessenger.of(context);
                      bool success;

                      if (isEdit) {
                        final updated = contact.copyWith(
                          name: _nameController.text.trim(),
                          phoneNumber: _phoneController.text.trim(),
                          relationship: _relationshipController.text.trim(),
                        );
                        success = await safetyProvider.editContact(updated);
                      } else {
                        success = await safetyProvider.addNewContact(
                          name: _nameController.text.trim(),
                          phoneNumber: _phoneController.text.trim(),
                          relationship: _relationshipController.text.trim(),
                        );
                      }

                      if (mounted) {
                        if (success) {
                          navigator.pop();
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text(
                                isEdit
                                    ? 'Contact updated successfully'
                                    : 'Contact added successfully',
                              ),
                              backgroundColor: Colors.green,
                            ),
                          );
                        } else {
                          // Keep the form open, retaining user input
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text(
                                !safetyProvider.canAddContact && !isEdit
                                    ? 'Contact capacity limit reached (max ${AppConfig.maxEmergencyContacts}).'
                                    : 'Failed to save contact. Please verify details or if phone number already exists.',
                              ),
                              backgroundColor: Colors.red,
                            ),
                          );
                        }
                      }
                    },
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _showDeleteConfirmation(EmergencyContactModel contact) {
    final messenger = ScaffoldMessenger.of(context);
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Delete Emergency Contact'),
          content: Text(
              'Are you sure you want to remove ${contact.name} from your emergency safety circle?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(dialogContext);
                final safetyProvider =
                    Provider.of<SafetyProvider>(context, listen: false);
                final success = await safetyProvider.removeContact(contact.id);
                if (mounted && success) {
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(
                          'Removed ${contact.name} from emergency contacts.'),
                      backgroundColor: Colors.orange,
                      duration: const Duration(seconds: 3),
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              child:
                  const Text('Delete', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  Color _getBadgeColor(String relationship) {
    final lower = relationship.toLowerCase();
    if (lower.contains('spouse') ||
        lower.contains('partner') ||
        lower.contains('wife') ||
        lower.contains('husband')) {
      return const Color(0xFFD32F2F); // Red
    } else if (lower.contains('doctor') ||
        lower.contains('dr') ||
        lower.contains('physician') ||
        lower.contains('medic')) {
      return const Color(0xFF1976D2); // Blue
    } else if (lower.contains('sibling') ||
        lower.contains('brother') ||
        lower.contains('sister')) {
      return const Color(0xFF00897B); // Teal
    } else if (lower.contains('friend')) {
      return const Color(0xFF8E24AA); // Purple
    }
    return Colors.blueGrey;
  }

  void _showDeviceContactsPicker() async {
    final safetyProvider = Provider.of<SafetyProvider>(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);

    if (!safetyProvider.canAddContact) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.info, color: Colors.orange),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Limit Reached',
                  style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
              ),
            ],
          ),
          content: const SingleChildScrollView(
            child: Text(
              'Maximum contact limit reached (${AppConfig.maxEmergencyContacts} / ${AppConfig.maxEmergencyContacts}). Please remove an existing contact before importing a new one.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            )
          ],
        ),
      );
      return;
    }

    // Step 1: Explain permission
    final bool? proceed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.contacts, color: Colors.blue),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Device Contacts Access',
                style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
            ),
          ],
        ),
        content: const SingleChildScrollView(
          child: Text(
            'NOVA needs access to your device contacts to let you select and import an emergency contact.\n\nOnly the chosen contact\'s name and phone number will be stored locally on your device.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );

    if (proceed != true || !mounted) return;

    // Show loading
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    final contacts =
        await safetyProvider.deviceContactsService.getDeviceContacts();

    if (mounted) Navigator.pop(context); // Close loading indicator

    if (!mounted) return;

    if (contacts.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
              'No contacts found with valid phone numbers or permission was denied.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    // Show Contacts Picker Sheet
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        String searchQuery = '';
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final filtered = contacts.where((c) {
              return c.displayName
                      .toLowerCase()
                      .contains(searchQuery.toLowerCase()) ||
                  c.phoneNumbers.any((p) => p.contains(searchQuery));
            }).toList();

            return Container(
              height: MediaQuery.of(context).size.height * 0.75,
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Import from Phone Contacts',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 18),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(sheetCtx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    decoration: InputDecoration(
                      hintText: 'Search contacts...',
                      prefixIcon: const Icon(Icons.search),
                      filled: true,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onChanged: (val) {
                      setModalState(() => searchQuery = val);
                    },
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: filtered.isEmpty
                        ? const Center(
                            child: Text('No matching contacts found'))
                        : ListView.separated(
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) =>
                                const Divider(height: 1),
                            itemBuilder: (ctx, idx) {
                              final item = filtered[idx];
                              return ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: Theme.of(context)
                                      .primaryColor
                                      .withValues(alpha: 0.15),
                                  child: Text(
                                    item.displayName.isNotEmpty
                                        ? item.displayName[0].toUpperCase()
                                        : '?',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Theme.of(context).primaryColor,
                                    ),
                                  ),
                                ),
                                title: Text(item.displayName,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold)),
                                subtitle: Text(item.phoneNumbers.first),
                                trailing: const Icon(Icons.add_circle_outline,
                                    color: Colors.blue),
                                onTap: () async {
                                  Navigator.pop(sheetCtx);

                                  String chosenNumber = item.phoneNumbers.first;
                                  if (item.phoneNumbers.length > 1) {
                                    // Multiple numbers: ask user to pick one
                                    final picked = await showDialog<String>(
                                      context: context,
                                      builder: (pCtx) => SimpleDialog(
                                        title: Text(
                                            'Select Phone Number for ${item.displayName}'),
                                        children:
                                            item.phoneNumbers.map((phoneStr) {
                                          return SimpleDialogOption(
                                            onPressed: () =>
                                                Navigator.pop(pCtx, phoneStr),
                                            child: Text(phoneStr,
                                                style: const TextStyle(
                                                    fontSize: 16)),
                                          );
                                        }).toList(),
                                      ),
                                    );
                                    if (picked != null) {
                                      chosenNumber = picked;
                                    }
                                  }

                                  _showContactForm(
                                    initialName: item.displayName,
                                    initialPhone: chosenNumber,
                                  );
                                },
                              );
                            },
                          ),
                  ),
                ],
              ),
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
    final safetyProvider = Provider.of<SafetyProvider>(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Emergency Contacts',
            style: TextStyle(fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: Colors.transparent,
        actions: [
          IconButton(
            tooltip: 'Import from Phone Contacts',
            icon: const Icon(Icons.contacts),
            onPressed: _showDeviceContactsPicker,
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 10),
              // Contact Limit indicator
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: isDark ? Colors.black26 : Colors.grey.shade200,
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    )
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Emergency Contacts Capacity',
                            style: TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Maximum ${AppConfig.maxEmergencyContacts} contacts allowed per profile',
                            style: TextStyle(
                              fontSize: 11,
                              color: isDark
                                  ? Colors.grey.shade400
                                  : Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: theme.primaryColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${safetyProvider.contactsCount} / ${AppConfig.maxEmergencyContacts}',
                        style: TextStyle(
                          color: theme.primaryColor,
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Contact cards body
              Expanded(
                child: safetyProvider.isContactsLoading
                    ? const Center(child: CircularProgressIndicator())
                    : safetyProvider.contacts.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.people_outline,
                                    size: 80,
                                    color: Colors.grey.withValues(alpha: 0.35)),
                                const SizedBox(height: 16),
                                const Text(
                                  'Your Emergency Circle is Empty',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Add up to 5 immediate safety connections.',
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
                        : ListView.separated(
                            itemCount: safetyProvider.contacts.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              final contact = safetyProvider.contacts[index];
                              final badgeColor =
                                  _getBadgeColor(contact.relationship);

                              return Card(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 14),
                                  child: Row(
                                    children: [
                                      // Avatar Circle
                                      Container(
                                        width: 46,
                                        height: 46,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          gradient: LinearGradient(
                                            colors: [
                                              badgeColor.withValues(alpha: 0.4),
                                              badgeColor
                                            ],
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                          ),
                                        ),
                                        child: Center(
                                          child: Text(
                                            contact.name.isNotEmpty
                                                ? contact.name.characters.first
                                                    .toUpperCase()
                                                : '?',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 18,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    contact.name,
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 16,
                                                    ),
                                                  ),
                                                ),
                                                Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                      horizontal: 8,
                                                      vertical: 4),
                                                  decoration: BoxDecoration(
                                                    color:
                                                        badgeColor.withValues(
                                                            alpha: 0.12),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            8),
                                                  ),
                                                  child: Text(
                                                    contact.relationship
                                                        .toUpperCase(),
                                                    style: TextStyle(
                                                      color: badgeColor,
                                                      fontSize: 9,
                                                      fontWeight:
                                                          FontWeight.w900,
                                                      letterSpacing: 0.5,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 4),
                                            Row(
                                              children: [
                                                Text(
                                                  contact.phoneNumber,
                                                  style: TextStyle(
                                                    fontSize: 13,
                                                    color: isDark
                                                        ? Colors.grey.shade400
                                                        : Colors.grey.shade700,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                                const SizedBox(width: 6),
                                                if (EmergencySmsService
                                                        .validateAndNormalizePhoneNumber(
                                                            contact
                                                                .phoneNumber) !=
                                                    null)
                                                  const Icon(
                                                    Icons.check_circle_outline,
                                                    color: Colors.green,
                                                    size: 14,
                                                  )
                                                else
                                                  Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                        horizontal: 6,
                                                        vertical: 2),
                                                    decoration: BoxDecoration(
                                                      color: Colors.amber
                                                          .withValues(
                                                              alpha: 0.15),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              6),
                                                    ),
                                                    child: const Row(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        Icon(
                                                          Icons
                                                              .warning_amber_rounded,
                                                          color: Colors.amber,
                                                          size: 12,
                                                        ),
                                                        SizedBox(width: 3),
                                                        Text(
                                                          'Invalid Phone',
                                                          style: TextStyle(
                                                            color: Colors.amber,
                                                            fontSize: 10,
                                                            fontWeight:
                                                                FontWeight.bold,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      // Contextual menu for edit and delete
                                      PopupMenuButton<String>(
                                        onSelected: (val) {
                                          if (val == 'edit') {
                                            _showContactForm(contact: contact);
                                          } else if (val == 'delete') {
                                            _showDeleteConfirmation(contact);
                                          }
                                        },
                                        icon: Icon(
                                          Icons.more_vert,
                                          color: isDark
                                              ? Colors.white70
                                              : Colors.black54,
                                        ),
                                        itemBuilder: (context) => [
                                          const PopupMenuItem(
                                            value: 'edit',
                                            child: ListTile(
                                              leading:
                                                  Icon(Icons.edit, size: 20),
                                              title: Text('Edit Contact'),
                                              contentPadding: EdgeInsets.zero,
                                            ),
                                          ),
                                          const PopupMenuItem(
                                            value: 'delete',
                                            child: ListTile(
                                              leading: Icon(Icons.delete,
                                                  color: Colors.red, size: 20),
                                              title: Text('Delete',
                                                  style: TextStyle(
                                                      color: Colors.red)),
                                              contentPadding: EdgeInsets.zero,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          if (!safetyProvider.canAddContact) {
            // Section 9: When list contains 5 contacts, show Limit Reached dialog
            showDialog(
              context: context,
              builder: (ctx) => AlertDialog(
                title: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.info, color: Colors.orange),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Limit Reached',
                        style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                    ),
                  ],
                ),
                content: const SingleChildScrollView(
                  child: Text(
                    'Maximum contact limit reached (${AppConfig.maxEmergencyContacts} / ${AppConfig.maxEmergencyContacts}). Please remove an existing contact before adding a new one.',
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('OK'),
                  )
                ],
              ),
            );
          } else {
            _showContactForm();
          }
        },
        backgroundColor: theme.primaryColor,
        child: const Icon(Icons.person_add, color: Colors.white),
      ),
    );
  }
}
