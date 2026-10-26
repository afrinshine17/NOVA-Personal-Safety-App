class ActivityLogModel {
  final String id;
  final String userId;
  final String
      action; // SOS Activated, Location Updated, Contact Added, Login, Logout
  final String details;
  final DateTime timestamp;

  ActivityLogModel({
    required this.id,
    required this.userId,
    required this.action,
    required this.details,
    required this.timestamp,
  });

  factory ActivityLogModel.fromJson(Map<String, dynamic> json, String docId) {
    return ActivityLogModel(
      id: docId,
      userId: json['userId'] as String? ?? '',
      action: json['action'] as String? ?? 'General Action',
      details: json['details'] as String? ?? '',
      timestamp: json['timestamp'] != null
          ? DateTime.parse(json['timestamp'] as String)
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'userId': userId,
      'action': action,
      'details': details,
      'timestamp': timestamp.toIso8601String(),
    };
  }
}
