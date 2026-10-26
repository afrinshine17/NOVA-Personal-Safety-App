class AnomalyRecord {
  final String id;
  final String userId;
  final DateTime timestamp;
  final String
      cause; // e.g. 'EXTENDED_IDLE_STATIONARY', 'POST_FALL_INACTIVITY', 'ROUTE_DEVIATION'
  final String severity; // 'LOW', 'MEDIUM', 'HIGH', 'CRITICAL'
  final String explanation;
  final double? latitude;
  final double? longitude;
  final Duration? duration;
  final bool userAcknowledged;
  final String? userResponse; // 'SAFE', 'HELP_REQUESTED', 'UNRESPONSIVE'

  AnomalyRecord({
    required this.id,
    required this.userId,
    required this.timestamp,
    required this.cause,
    required this.severity,
    required this.explanation,
    this.latitude,
    this.longitude,
    this.duration,
    this.userAcknowledged = false,
    this.userResponse,
  });

  AnomalyRecord copyWith({
    String? id,
    String? userId,
    DateTime? timestamp,
    String? cause,
    String? severity,
    String? explanation,
    double? latitude,
    double? longitude,
    Duration? duration,
    bool? userAcknowledged,
    String? userResponse,
  }) {
    return AnomalyRecord(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      timestamp: timestamp ?? this.timestamp,
      cause: cause ?? this.cause,
      severity: severity ?? this.severity,
      explanation: explanation ?? this.explanation,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      duration: duration ?? this.duration,
      userAcknowledged: userAcknowledged ?? this.userAcknowledged,
      userResponse: userResponse ?? this.userResponse,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userId': userId,
      'timestamp': timestamp.toIso8601String(),
      'cause': cause,
      'severity': severity,
      'explanation': explanation,
      'latitude': latitude,
      'longitude': longitude,
      'durationSeconds': duration?.inSeconds,
      'userAcknowledged': userAcknowledged,
      'userResponse': userResponse,
    };
  }

  factory AnomalyRecord.fromJson(Map<String, dynamic> json) {
    return AnomalyRecord(
      id: json['id'] as String,
      userId: json['userId'] as String,
      timestamp: DateTime.parse(json['timestamp'] as String),
      cause: json['cause'] as String,
      severity: json['severity'] as String,
      explanation: json['explanation'] as String,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      duration: json['durationSeconds'] != null
          ? Duration(seconds: (json['durationSeconds'] as num).toInt())
          : null,
      userAcknowledged: json['userAcknowledged'] as bool? ?? false,
      userResponse: json['userResponse'] as String?,
    );
  }
}
