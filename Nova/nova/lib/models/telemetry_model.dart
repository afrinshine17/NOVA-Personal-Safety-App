/// Diagnostic sensor and simulated AI telemetry model for NOVA.
///
/// Physiological vitals (heart rate and blood pressure) are deferred to future smartwatch integration
/// and are strictly excluded from operational safety telemetry.
class TelemetryModel {
  final double fallConfidence;
  final String fallStatus; // 'Safe', 'Fall Anomaly'
  final double voiceConfidence;
  final String voiceStatus; // 'Normal', 'Distress'
  final String routeStatus; // 'Safe Route', 'Route Deviation'
  final DateTime timestamp;
  final bool isSimulated;

  const TelemetryModel({
    required this.fallConfidence,
    required this.fallStatus,
    required this.voiceConfidence,
    required this.voiceStatus,
    required this.routeStatus,
    required this.timestamp,
    this.isSimulated = true,
  });

  factory TelemetryModel.initial() {
    return TelemetryModel(
      fallConfidence: 0.98,
      fallStatus: 'Safe',
      voiceConfidence: 0.95,
      voiceStatus: 'Normal',
      routeStatus: 'Safe Route',
      timestamp: DateTime.now(),
      isSimulated: true,
    );
  }

  TelemetryModel copyWith({
    double? fallConfidence,
    String? fallStatus,
    double? voiceConfidence,
    String? voiceStatus,
    String? routeStatus,
    DateTime? timestamp,
    bool? isSimulated,
  }) {
    return TelemetryModel(
      fallConfidence: fallConfidence ?? this.fallConfidence,
      fallStatus: fallStatus ?? this.fallStatus,
      voiceConfidence: voiceConfidence ?? this.voiceConfidence,
      voiceStatus: voiceStatus ?? this.voiceStatus,
      routeStatus: routeStatus ?? this.routeStatus,
      timestamp: timestamp ?? this.timestamp,
      isSimulated: isSimulated ?? this.isSimulated,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'fallConfidence': fallConfidence,
      'fallStatus': fallStatus,
      'voiceConfidence': voiceConfidence,
      'voiceStatus': voiceStatus,
      'routeStatus': routeStatus,
      'timestamp': timestamp.toIso8601String(),
      'isSimulated': isSimulated,
    };
  }

  factory TelemetryModel.fromJson(Map<String, dynamic> json) {
    // Note: Obsolete 'heartRate' entries in historical cache are safely ignored
    // and never interpreted as genuine physiological measurements.
    return TelemetryModel(
      fallConfidence: (json['fallConfidence'] as num?)?.toDouble() ?? 0.95,
      fallStatus: json['fallStatus'] as String? ?? 'Safe',
      voiceConfidence: (json['voiceConfidence'] as num?)?.toDouble() ?? 0.90,
      voiceStatus: json['voiceStatus'] as String? ?? 'Normal',
      routeStatus: json['routeStatus'] as String? ?? 'Safe Route',
      timestamp: json['timestamp'] != null
          ? DateTime.tryParse(json['timestamp'] as String) ?? DateTime.now()
          : DateTime.now(),
      isSimulated: json['isSimulated'] as bool? ?? true,
    );
  }
}
