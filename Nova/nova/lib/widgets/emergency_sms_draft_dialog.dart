import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/emergency_contact_model.dart';
import '../models/sms_delivery_record.dart';
import '../providers/auth_provider.dart';
import '../providers/safety_provider.dart';
import '../services/emergency_sms_service.dart';
import '../services/location_service.dart';

enum SmsDraftPhase {
  preparing,
  reviewing,
  openingMessages,
  awaitingUserReturn,
  completedOrCancelled,
}

enum LocationStatusType {
  liveGps,
  lastKnown,
  unavailable,
}

/// Modal dialog for reviewing recipients, editing emergency SOS SMS draft,
/// acquiring bounded location, launching native Android SMS composer per contact,
/// and recording user-reported delivery outcomes.
class EmergencySmsDraftDialog extends StatefulWidget {
  final String incidentId;
  final VoidCallback? onCancel;
  final ValueChanged<List<SmsDeliveryRecord>>? onCompleted;

  const EmergencySmsDraftDialog({
    super.key,
    required this.incidentId,
    this.onCancel,
    this.onCompleted,
  });

  @override
  State<EmergencySmsDraftDialog> createState() =>
      _EmergencySmsDraftDialogState();
}

class _EmergencySmsDraftDialogState extends State<EmergencySmsDraftDialog> {
  SmsDraftPhase _phase = SmsDraftPhase.preparing;
  LocationStatusType _locationStatus = LocationStatusType.unavailable;

  late TextEditingController _messageController;
  final Set<String> _selectedContactIds = {};
  final List<SmsDeliveryRecord> _completedDeliveries = [];
  final List<EmergencyContactModel> _pendingQueue = [];

  SafetyLocation? _resolvedLocation;
  EmergencyContactModel? _currentContactInFlight;
  String _statusMessage = 'Preparing emergency draft...';
  bool _isLaunching = false;

  String _contactKey(EmergencyContactModel contact) {
    if (contact.id.isNotEmpty) return contact.id;
    if (contact.phoneNumber.isNotEmpty) {
      return 'phone_${contact.phoneNumber.replaceAll(RegExp(r'\s+'), '')}';
    }
    return 'name_${contact.name}';
  }

  @override
  void initState() {
    super.initState();
    _messageController = TextEditingController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _prepareWorkflow();
    });
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  /// Bounded asynchronous preparation (GPS timeout, contact retrieval, message generation)
  Future<void> _prepareWorkflow() async {
    final safetyProvider = Provider.of<SafetyProvider>(context, listen: false);
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    setState(() {
      _phase = SmsDraftPhase.preparing;
      _statusMessage = 'Acquiring GPS coordinates...';
    });

    try {
      // 1. Fast check of existing position, then bounded acquisition (max 3s)
      SafetyLocation loc = safetyProvider.currentLocation;
      try {
        loc = await safetyProvider.locationService
            .getCurrentLocation()
            .timeout(const Duration(seconds: 3));
      } catch (_) {
        loc = safetyProvider.locationService.lastLocation;
      }

      _resolvedLocation = loc;

      if (!loc.isDemoFallback && loc.latitude != 0.0 && loc.longitude != 0.0) {
        _locationStatus = LocationStatusType.liveGps;
      } else if (loc.isDemoFallback) {
        final last = safetyProvider.locationService.lastLocation;
        if (!last.isDemoFallback && last.latitude != 0.0) {
          _resolvedLocation = last;
          _locationStatus = LocationStatusType.lastKnown;
        } else {
          _locationStatus = LocationStatusType.unavailable;
        }
      } else {
        _locationStatus = LocationStatusType.unavailable;
      }

      // 2. Select all valid contacts by default
      _selectedContactIds.clear();
      for (final contact in safetyProvider.contacts) {
        if (EmergencySmsService.validateAndNormalizePhoneNumber(
                contact.phoneNumber) !=
            null) {
          _selectedContactIds.add(_contactKey(contact));
        }
      }

      // 3. Build initial editable SMS message
      final userName = authProvider.currentUser?.name ?? 'NOVA User';
      final isStale = _locationStatus == LocationStatusType.lastKnown;
      final isUnavailable = _locationStatus == LocationStatusType.unavailable;

      final initialText = EmergencySmsService.buildEmergencyMessage(
        userName: userName,
        timestamp: DateTime.now(),
        incidentId: widget.incidentId,
        latitude: isUnavailable ? null : _resolvedLocation?.latitude,
        longitude: isUnavailable ? null : _resolvedLocation?.longitude,
        isFallbackLocation: isUnavailable,
        isLocationStale: isStale,
        locationTimestamp: _resolvedLocation?.timestamp,
        accuracy: _resolvedLocation?.accuracy,
      );

      _messageController.text = initialText;

      if (mounted) {
        setState(() {
          _phase = SmsDraftPhase.reviewing;
        });
      }
    } catch (e) {
      // Guaranteed recovery to reviewing phase on any error
      if (mounted) {
        _messageController.text = EmergencySmsService.buildEmergencyMessage(
          userName: authProvider.currentUser?.name ?? 'NOVA User',
          timestamp: DateTime.now(),
          incidentId: widget.incidentId,
          isFallbackLocation: true,
        );
        setState(() {
          _locationStatus = LocationStatusType.unavailable;
          _phase = SmsDraftPhase.reviewing;
        });
      }
    }
  }

  /// Launches Android native SMS composer for the next pending contact
  Future<void> _launchComposerForNextContact() async {
    if (_pendingQueue.isEmpty) {
      _finishWorkflow();
      return;
    }

    final contact = _pendingQueue.first;
    _currentContactInFlight = contact;

    setState(() {
      _phase = SmsDraftPhase.openingMessages;
      _statusMessage = 'Opening Messages app for ${contact.name}...';
      _isLaunching = true;
    });

    final safetyProvider = Provider.of<SafetyProvider>(context, listen: false);

    // Launch Android ACTION_SENDTO with smsto:
    final success = await safetyProvider.smsService.openComposerForRecipient(
      rawPhoneNumber: contact.phoneNumber,
      message: _messageController.text,
    );

    if (mounted) {
      _isLaunching = false;
      if (success) {
        setState(() {
          _phase = SmsDraftPhase.awaitingUserReturn;
        });
      } else {
        // Record failed launch
        _completedDeliveries.add(SmsDeliveryRecord(
          recipientName: contact.name,
          phoneNumber: contact.phoneNumber,
          status: SmsDeliveryStatus.failed,
          timestamp: DateTime.now(),
          errorMessage: 'Could not open native SMS application',
          incidentId: widget.incidentId,
        ));
        _pendingQueue.removeAt(0);

        if (_pendingQueue.isNotEmpty) {
          setState(() {
            _phase = SmsDraftPhase.awaitingUserReturn;
          });
        } else {
          _finishWorkflow();
        }
      }
    }
  }

  /// User confirms outcome after returning from the native Messages application
  void _recordContactOutcome(SmsDeliveryStatus status, {String? notes}) {
    if (_currentContactInFlight == null) return;

    final contact = _currentContactInFlight!;
    _completedDeliveries.add(SmsDeliveryRecord(
      recipientName: contact.name,
      phoneNumber: contact.phoneNumber,
      status: status,
      timestamp: DateTime.now(),
      errorMessage: notes,
      incidentId: widget.incidentId,
    ));

    _pendingQueue.removeAt(0);
    _currentContactInFlight = null;

    if (_pendingQueue.isNotEmpty) {
      setState(() {
        _phase = SmsDraftPhase.reviewing;
      });
    } else {
      _finishWorkflow();
    }
  }

  /// Finalizes the workflow, records timeline logs, and closes the dialog
  void _finishWorkflow() {
    setState(() {
      _phase = SmsDraftPhase.completedOrCancelled;
    });

    final safetyProvider = Provider.of<SafetyProvider>(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    // Record timeline log
    final sentCount = _completedDeliveries
        .where((d) =>
            d.status == SmsDeliveryStatus.submitted ||
            d.status == SmsDeliveryStatus.fallbackOpened ||
            d.status == SmsDeliveryStatus.deliveryConfirmed)
        .length;

    safetyProvider.recordCompletedSmsDispatch(
      incidentId: widget.incidentId,
      deliveries: _completedDeliveries,
    );

    navigator.pop();
    widget.onCompleted?.call(_completedDeliveries);

    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Emergency SOS recorded. SMS drafted for ${_completedDeliveries.length} recipient(s) ($sentCount sent/opened).',
        ),
        backgroundColor: Colors.red.shade700,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final safetyProvider = Provider.of<SafetyProvider>(context);

    final validContacts = safetyProvider.contacts.where((c) {
      return EmergencySmsService.validateAndNormalizePhoneNumber(
              c.phoneNumber) !=
          null;
    }).toList();

    final selectedContacts = validContacts
        .where((c) => _selectedContactIds.contains(_contactKey(c)))
        .toList();

    final allSelected = validContacts.isNotEmpty &&
        selectedContacts.length == validContacts.length;

    if (_phase == SmsDraftPhase.preparing) {
      return PopScope(
        canPop: true,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) widget.onCancel?.call();
        },
        child: AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 16),
              const CircularProgressIndicator(color: Colors.red),
              const SizedBox(height: 20),
              Text(
                _statusMessage,
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              const Text(
                'NOVA is acquiring fresh satellite coordinates and checking contact records.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 12),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                widget.onCancel?.call();
              },
              child: const Text('Cancel SOS Preparation'),
            ),
          ],
        ),
      );
    }

    if (_phase == SmsDraftPhase.openingMessages) {
      return AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 16),
            const CircularProgressIndicator(color: Colors.red),
            const SizedBox(height: 20),
            Text(
              _statusMessage,
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(
              'Your device Messages app is opening with recipient and emergency text.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 12),
          ],
        ),
      );
    }

    if (_phase == SmsDraftPhase.awaitingUserReturn &&
        _currentContactInFlight != null) {
      final contact = _currentContactInFlight!;
      return PopScope(
        canPop: true,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) widget.onCancel?.call();
        },
        child: AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.blue.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.mark_email_read,
                    color: Colors.blue, size: 24),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SMS Sent Confirmation',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      '${contact.name} (${contact.phoneNumber})',
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ],
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color:
                      isDark ? const Color(0xFF2A2A2A) : Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'Did you press Send in the Messages app? Confirming helps NOVA record accurate emergency timeline logs without falsely assuming delivery.',
                  style: TextStyle(fontSize: 13, height: 1.4),
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () =>
                    _recordContactOutcome(SmsDeliveryStatus.submitted),
                icon: const Icon(Icons.check_circle,
                    color: Colors.white, size: 18),
                label: const Text('Yes, Message Sent',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => _recordContactOutcome(
                    SmsDeliveryStatus.unknown,
                    notes: 'User returned without sending'),
                icon: const Icon(Icons.cancel_outlined, size: 18),
                label: const Text('Cancelled / Not Sent'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => _recordContactOutcome(
                    SmsDeliveryStatus.unknown,
                    notes: 'Unsure'),
                child: const Text('Unsure / Skip Contact',
                    style: TextStyle(color: Colors.grey)),
              ),
            ],
          ),
        ),
      );
    }

    // Default Reviewing Phase UI
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && _phase != SmsDraftPhase.completedOrCancelled) {
          widget.onCancel?.call();
        }
      },
      child: AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20),
        actionsPadding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child:
                  const Icon(Icons.send_to_mobile, color: Colors.red, size: 22),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Emergency SOS Dispatch',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    'Incident Ref: #${widget.incidentId.length > 8 ? widget.incidentId.substring(0, 8).toUpperCase() : widget.incidentId.toUpperCase()}',
                    style: TextStyle(
                      fontSize: 11,
                      color:
                          isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.65,
            maxWidth: 480,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildLocationStatusBanner(isDark),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Emergency Recipients (${selectedContacts.length}/${validContacts.length})',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: validContacts.isEmpty
                          ? null
                          : () {
                              setState(() {
                                if (allSelected) {
                                  _selectedContactIds.clear();
                                } else {
                                  _selectedContactIds.clear();
                                  for (final c in validContacts) {
                                    _selectedContactIds.add(_contactKey(c));
                                  }
                                }
                              });
                            },
                      child: Text(
                        allSelected ? 'Deselect All' : 'Select All',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: isDark
                              ? Colors.blue.shade300
                              : Colors.blue.shade700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (validContacts.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                      border:
                          Border.all(color: Colors.red.withValues(alpha: 0.3)),
                    ),
                    child: Text(
                      'No emergency contacts registered with phone numbers. Add contacts from the Contacts tab to enable automated SMS.',
                      style:
                          TextStyle(color: Colors.red.shade400, fontSize: 12),
                    ),
                  )
                else
                  Column(
                    children: validContacts.map((contact) {
                      final contactKey = _contactKey(contact);
                      final isSelected =
                          _selectedContactIds.contains(contactKey);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: InkWell(
                          onTap: () {
                            setState(() {
                              if (isSelected) {
                                _selectedContactIds.remove(contactKey);
                              } else {
                                _selectedContactIds.add(contactKey);
                              }
                            });
                          },
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? (isDark
                                      ? Colors.blue.withValues(alpha: 0.15)
                                      : Colors.blue.shade50)
                                  : (isDark
                                      ? const Color(0xFF252525)
                                      : Colors.grey.shade100),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isSelected
                                    ? Colors.blue.shade400
                                    : (isDark
                                        ? Colors.grey.shade800
                                        : Colors.grey.shade300),
                              ),
                            ),
                            child: Row(
                              children: [
                                Checkbox(
                                  value: isSelected,
                                  activeColor: Colors.blue,
                                  materialTapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  visualDensity: VisualDensity.compact,
                                  onChanged: (val) {
                                    setState(() {
                                      if (val == true) {
                                        _selectedContactIds.add(contactKey);
                                      } else {
                                        _selectedContactIds.remove(contactKey);
                                      }
                                    });
                                  },
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        contact.name,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: isSelected
                                              ? FontWeight.bold
                                              : FontWeight.w600,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${contact.phoneNumber} • ${contact.relationship}',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: isDark
                                              ? Colors.grey.shade400
                                              : Colors.grey.shade600,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                const SizedBox(height: 12),
                const Text(
                  'Editable Emergency SOS Message',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _messageController,
                  maxLines: 5,
                  minLines: 3,
                  style: const TextStyle(fontSize: 12, height: 1.4),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor:
                        isDark ? const Color(0xFF2A2A2A) : Colors.grey.shade100,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade400),
                    ),
                    contentPadding: const EdgeInsets.all(12),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _isLaunching
                ? null
                : () {
                    Navigator.pop(context);
                    widget.onCancel?.call();
                  },
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            onPressed: (selectedContacts.isEmpty || _isLaunching)
                ? null
                : () {
                    _pendingQueue.clear();
                    _pendingQueue.addAll(selectedContacts);
                    _launchComposerForNextContact();
                  },
            icon: _isLaunching
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.sms_outlined, size: 18),
            label: Text(
              selectedContacts.length > 1
                  ? 'Open Messages (${selectedContacts.length})'
                  : 'Open Messages',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLocationStatusBanner(bool isDark) {
    Color bannerColor;
    IconData icon;
    String text;

    switch (_locationStatus) {
      case LocationStatusType.liveGps:
        bannerColor = Colors.green;
        icon = Icons.my_location;
        final lat = _resolvedLocation?.latitude.toStringAsFixed(5) ?? '0.0';
        final lon = _resolvedLocation?.longitude.toStringAsFixed(5) ?? '0.0';
        final acc = _resolvedLocation?.accuracy != null
            ? ' (±${_resolvedLocation!.accuracy.toStringAsFixed(1)}m)'
            : '';
        text = 'Live GPS Coordinates: [$lat, $lon]$acc';
        break;
      case LocationStatusType.lastKnown:
        bannerColor = Colors.orange;
        icon = Icons.history_toggle_off;
        final lat = _resolvedLocation?.latitude.toStringAsFixed(5) ?? '0.0';
        final lon = _resolvedLocation?.longitude.toStringAsFixed(5) ?? '0.0';
        text = 'Last Known Coordinates: [$lat, $lon] (Live GPS fix timed out)';
        break;
      case LocationStatusType.unavailable:
        bannerColor = Colors.grey;
        icon = Icons.location_off;
        text =
            'Location Unavailable: Live GPS not acquired (Omitted from text)';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: bannerColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: bannerColor.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(icon, color: bannerColor, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: isDark ? bannerColor.shade200 : bannerColor.shade900,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

extension on Color {
  Color get shade200 => this;
  Color get shade900 => this;
}
