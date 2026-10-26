import 'sms_delivery_record.dart';

/// Represents an emergency incident record in the NOVA safety network.
class IncidentModel {
  final String id;
  final String userId;
  final double latitude;
  final double longitude;
  final DateTime timestamp;
  final String status; // 'ACTIVE', 'RESOLVED', 'CANCELLED'
  final String type; // 'MANUAL_SOS', 'FALL_DETECTION', 'AI_ANOMALY'
  final DateTime? resolvedAt;
  final bool isSimulated;
  final List<SmsDeliveryRecord> smsDeliveries;

  IncidentModel({
    required this.id,
    required this.userId,
    required this.latitude,
    required this.longitude,
    required this.timestamp,
    this.status = 'ACTIVE',
    this.type = 'MANUAL_SOS',
    this.resolvedAt,
    this.isSimulated = true,
    this.smsDeliveries = const [],
  });

  bool get isActive => status == 'ACTIVE';
  bool get isResolved => status == 'RESOLVED';

  IncidentModel copyWith({
    String? id,
    String? userId,
    double? latitude,
    double? longitude,
    DateTime? timestamp,
    String? status,
    String? type,
    DateTime? resolvedAt,
    bool? isSimulated,
    List<SmsDeliveryRecord>? smsDeliveries,
  }) {
    return IncidentModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      timestamp: timestamp ?? this.timestamp,
      status: status ?? this.status,
      type: type ?? this.type,
      resolvedAt: resolvedAt ?? this.resolvedAt,
      isSimulated: isSimulated ?? this.isSimulated,
      smsDeliveries: smsDeliveries ?? this.smsDeliveries,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userId': userId,
      'latitude': latitude,
      'longitude': longitude,
      'timestamp': timestamp.toIso8601String(),
      'status': status,
      'type': type,
      if (resolvedAt != null) 'resolvedAt': resolvedAt!.toIso8601String(),
      'isSimulated': isSimulated,
      'smsDeliveries': smsDeliveries.map((s) => s.toJson()).toList(),
    };
  }

  factory IncidentModel.fromJson(Map<String, dynamic> json,
      [String? idFallback]) {
    return IncidentModel(
      id: json['id'] as String? ?? idFallback ?? '',
      userId: json['userId'] as String? ?? '',
      latitude: (json['latitude'] as num?)?.toDouble() ?? 9.53,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 76.53,
      timestamp: json['timestamp'] != null
          ? DateTime.tryParse(json['timestamp'] as String) ?? DateTime.now()
          : DateTime.now(),
      status: json['status'] as String? ?? 'ACTIVE',
      type: json['type'] as String? ?? 'MANUAL_SOS',
      resolvedAt: json['resolvedAt'] != null
          ? DateTime.tryParse(json['resolvedAt'] as String)
          : null,
      isSimulated: json['isSimulated'] as bool? ?? true,
      smsDeliveries: (json['smsDeliveries'] as List<dynamic>?)
              ?.map((item) =>
                  SmsDeliveryRecord.fromJson(item as Map<String, dynamic>))
              .toList() ??
          const [],
    );
  }
}
