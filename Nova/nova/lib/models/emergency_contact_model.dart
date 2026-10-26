class EmergencyContactModel {
  final String id;
  final String userId;
  final String name;
  final String phoneNumber;
  final String relationship;
  final DateTime createdAt;

  EmergencyContactModel({
    required String id,
    required this.userId,
    required this.name,
    required this.phoneNumber,
    required this.relationship,
    required this.createdAt,
  }) : id = (id.isNotEmpty)
            ? id
            : 'c_${phoneNumber.replaceAll(RegExp(r'\D'), '')}_${name.replaceAll(RegExp(r'\s+'), '_')}';

  factory EmergencyContactModel.fromJson(
      Map<String, dynamic> json, String docId) {
    final String resolvedId = (docId.isNotEmpty)
        ? docId
        : ((json['id'] as String?)?.isNotEmpty == true
            ? json['id'] as String
            : 'contact_${(json['phoneNumber'] as String? ?? '').replaceAll(RegExp(r'\D'), '')}_${json['name']}');

    return EmergencyContactModel(
      id: resolvedId,
      userId: json['userId'] as String? ?? '',
      name: json['name'] as String? ?? '',
      phoneNumber: json['phoneNumber'] as String? ?? '',
      relationship: json['relationship'] as String? ?? 'Friend',
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String)
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userId': userId,
      'name': name,
      'phoneNumber': phoneNumber,
      'relationship': relationship,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  EmergencyContactModel copyWith({
    String? id,
    String? userId,
    String? name,
    String? phoneNumber,
    String? relationship,
    DateTime? createdAt,
  }) {
    return EmergencyContactModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      relationship: relationship ?? this.relationship,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
