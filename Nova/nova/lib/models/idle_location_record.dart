class IdleLocationRecord {
  final String id;
  final String userId;
  final DateTime sessionStartTime;
  final DateTime thresholdExceededTime;
  final DateTime? sessionEndTime;
  final Duration totalStationaryDuration;
  final double latitude;
  final double longitude;
  final double accuracy;
  final String source; // e.g., 'GPS', 'CELL_NETWORK', 'DEMO_FALLBACK'
  final double motionConfidence; // 0.0 to 1.0 based on sensor stillness
  final bool isLive;
  final String?
      anomalyClassification; // null or 'EXTENDED_IDLE', 'FALL_INACTIVITY', etc.

  IdleLocationRecord({
    required this.id,
    required this.userId,
    required this.sessionStartTime,
    required this.thresholdExceededTime,
    this.sessionEndTime,
    required this.totalStationaryDuration,
    required this.latitude,
    required this.longitude,
    required this.accuracy,
    required this.source,
    required this.motionConfidence,
    required this.isLive,
    this.anomalyClassification,
  });

  IdleLocationRecord copyWith({
    String? id,
    String? userId,
    DateTime? sessionStartTime,
    DateTime? thresholdExceededTime,
    DateTime? sessionEndTime,
    Duration? totalStationaryDuration,
    double? latitude,
    double? longitude,
    double? accuracy,
    String? source,
    double? motionConfidence,
    bool? isLive,
    String? anomalyClassification,
  }) {
    return IdleLocationRecord(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      sessionStartTime: sessionStartTime ?? this.sessionStartTime,
      thresholdExceededTime:
          thresholdExceededTime ?? this.thresholdExceededTime,
      sessionEndTime: sessionEndTime ?? this.sessionEndTime,
      totalStationaryDuration:
          totalStationaryDuration ?? this.totalStationaryDuration,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      accuracy: accuracy ?? this.accuracy,
      source: source ?? this.source,
      motionConfidence: motionConfidence ?? this.motionConfidence,
      isLive: isLive ?? this.isLive,
      anomalyClassification:
          anomalyClassification ?? this.anomalyClassification,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userId': userId,
      'sessionStartTime': sessionStartTime.toIso8601String(),
      'thresholdExceededTime': thresholdExceededTime.toIso8601String(),
      'sessionEndTime': sessionEndTime?.toIso8601String(),
      'totalStationaryDurationSeconds': totalStationaryDuration.inSeconds,
      'latitude': latitude,
      'longitude': longitude,
      'accuracy': accuracy,
      'source': source,
      'motionConfidence': motionConfidence,
      'isLive': isLive,
      'anomalyClassification': anomalyClassification,
    };
  }

  factory IdleLocationRecord.fromJson(Map<String, dynamic> json) {
    return IdleLocationRecord(
      id: json['id'] as String,
      userId: json['userId'] as String,
      sessionStartTime: DateTime.parse(json['sessionStartTime'] as String),
      thresholdExceededTime:
          DateTime.parse(json['thresholdExceededTime'] as String),
      sessionEndTime: json['sessionEndTime'] != null
          ? DateTime.parse(json['sessionEndTime'] as String)
          : null,
      totalStationaryDuration: Duration(
          seconds:
              (json['totalStationaryDurationSeconds'] as num?)?.toInt() ?? 0),
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      accuracy: (json['accuracy'] as num?)?.toDouble() ?? 5.0,
      source: json['source'] as String? ?? 'GPS',
      motionConfidence: (json['motionConfidence'] as num?)?.toDouble() ?? 0.9,
      isLive: json['isLive'] as bool? ?? true,
      anomalyClassification: json['anomalyClassification'] as String?,
    );
  }
}
