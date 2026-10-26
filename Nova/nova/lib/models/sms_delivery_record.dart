/// Status of an emergency SOS SMS delivery attempt.
enum SmsDeliveryStatus {
  pending,
  submitted,
  failed,
  fallbackOpened,
  deliveryConfirmed,
  unknown,
}

/// Record tracking SMS delivery to an individual emergency contact recipient.
class SmsDeliveryRecord {
  final String recipientName;
  final String phoneNumber;
  final SmsDeliveryStatus status;
  final DateTime timestamp;
  final String? errorMessage;
  final String incidentId;
  final bool isSimulated;

  const SmsDeliveryRecord({
    required this.recipientName,
    required this.phoneNumber,
    required this.status,
    required this.timestamp,
    this.errorMessage,
    required this.incidentId,
    this.isSimulated = false,
  });

  /// Masks recipient phone number for safe diagnostic and UI logging
  /// Example: "+1 555-0199" -> "+1 555-***99"
  String get maskedPhoneNumber {
    final clean = phoneNumber.trim();
    if (clean.length <= 4) return '***';
    final startLen = (clean.length > 8) ? 4 : 2;
    const endLen = 2;
    final prefix = clean.substring(0, startLen);
    final suffix = clean.substring(clean.length - endLen);
    return '$prefix***$suffix';
  }

  String get statusDisplay {
    switch (status) {
      case SmsDeliveryStatus.pending:
        return 'Pending';
      case SmsDeliveryStatus.submitted:
        return isSimulated ? 'Simulated Dispatched' : 'Submitted to Carrier';
      case SmsDeliveryStatus.failed:
        return 'Failed: ${errorMessage ?? "Error"}';
      case SmsDeliveryStatus.fallbackOpened:
        return 'Fallback App Opened';
      case SmsDeliveryStatus.deliveryConfirmed:
        return 'Delivered';
      case SmsDeliveryStatus.unknown:
        return 'Status Unknown';
    }
  }

  Map<String, dynamic> toJson() {
    return {
      'recipientName': recipientName,
      'phoneNumber': phoneNumber,
      'status': status.name,
      'timestamp': timestamp.toIso8601String(),
      'errorMessage': errorMessage,
      'incidentId': incidentId,
      'isSimulated': isSimulated,
    };
  }

  factory SmsDeliveryRecord.fromJson(Map<String, dynamic> json) {
    return SmsDeliveryRecord(
      recipientName: json['recipientName'] as String? ?? 'Contact',
      phoneNumber: json['phoneNumber'] as String? ?? '',
      status: SmsDeliveryStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => SmsDeliveryStatus.unknown,
      ),
      timestamp: json['timestamp'] != null
          ? DateTime.tryParse(json['timestamp'] as String) ?? DateTime.now()
          : DateTime.now(),
      errorMessage: json['errorMessage'] as String?,
      incidentId: json['incidentId'] as String? ?? '',
      isSimulated: json['isSimulated'] as bool? ?? false,
    );
  }

  SmsDeliveryRecord copyWith({
    String? recipientName,
    String? phoneNumber,
    SmsDeliveryStatus? status,
    DateTime? timestamp,
    String? errorMessage,
    String? incidentId,
    bool? isSimulated,
  }) {
    return SmsDeliveryRecord(
      recipientName: recipientName ?? this.recipientName,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      status: status ?? this.status,
      timestamp: timestamp ?? this.timestamp,
      errorMessage: errorMessage ?? this.errorMessage,
      incidentId: incidentId ?? this.incidentId,
      isSimulated: isSimulated ?? this.isSimulated,
    );
  }
}
