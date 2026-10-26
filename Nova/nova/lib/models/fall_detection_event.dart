class FallDetectionEvent {
  final String id;
  final String userId;
  final DateTime timestamp;
  final double peakImpactG; // Peak acceleration in G or m/s^2
  final double rotationalVelocity; // rad/s
  final double confidenceScore; // 0.0 to 1.0 based on combined heuristic rules
  final bool isSimulated;
  final bool userAcknowledged;
  final String
      outcome; // 'PENDING_RESPONSE', 'SAFE_CANCELLED', 'HELP_CONFIRMED', 'AUTO_ESCALATED', 'NOT_FOUND'
  final double? latitude;
  final double? longitude;
  final double? locationAccuracy;

  FallDetectionEvent({
    required this.id,
    required this.userId,
    required this.timestamp,
    required this.peakImpactG,
    required this.rotationalVelocity,
    required this.confidenceScore,
    this.isSimulated = false,
    this.userAcknowledged = false,
    this.outcome = 'PENDING_RESPONSE',
    this.latitude,
    this.longitude,
    this.locationAccuracy,
  });

  FallDetectionEvent copyWith({
    String? id,
    String? userId,
    DateTime? timestamp,
    double? peakImpactG,
    double? rotationalVelocity,
    double? confidenceScore,
    bool? isSimulated,
    bool? userAcknowledged,
    String? outcome,
    double? latitude,
    double? longitude,
    double? locationAccuracy,
  }) {
    return FallDetectionEvent(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      timestamp: timestamp ?? this.timestamp,
      peakImpactG: peakImpactG ?? this.peakImpactG,
      rotationalVelocity: rotationalVelocity ?? this.rotationalVelocity,
      confidenceScore: confidenceScore ?? this.confidenceScore,
      isSimulated: isSimulated ?? this.isSimulated,
      userAcknowledged: userAcknowledged ?? this.userAcknowledged,
      outcome: outcome ?? this.outcome,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      locationAccuracy: locationAccuracy ?? this.locationAccuracy,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userId': userId,
      'timestamp': timestamp.toIso8601String(),
      'peakImpactG': peakImpactG,
      'rotationalVelocity': rotationalVelocity,
      'confidenceScore': confidenceScore,
      'isSimulated': isSimulated,
      'userAcknowledged': userAcknowledged,
      'outcome': outcome,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      if (locationAccuracy != null) 'locationAccuracy': locationAccuracy,
    };
  }

  factory FallDetectionEvent.fromJson(Map<String, dynamic> json) {
    return FallDetectionEvent(
      id: json['id'] as String,
      userId: json['userId'] as String,
      timestamp: DateTime.parse(json['timestamp'] as String),
      peakImpactG: (json['peakImpactG'] as num).toDouble(),
      rotationalVelocity: (json['rotationalVelocity'] as num).toDouble(),
      confidenceScore: (json['confidenceScore'] as num).toDouble(),
      isSimulated: json['isSimulated'] as bool? ?? false,
      userAcknowledged: json['userAcknowledged'] as bool? ?? false,
      outcome: json['outcome'] as String? ?? 'PENDING_RESPONSE',
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      locationAccuracy: (json['locationAccuracy'] as num?)?.toDouble(),
    );
  }
}
