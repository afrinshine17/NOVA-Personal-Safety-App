class UserModel {
  final String uid;
  final String username;
  final String name;
  final String email;
  final String phone;
  final DateTime createdAt;

  UserModel({
    required this.uid,
    String? username,
    required this.name,
    required this.email,
    required this.phone,
    required this.createdAt,
  }) : username = (username != null && username.trim().isNotEmpty)
            ? username.trim()
            : name.toLowerCase().replaceAll(RegExp(r'\s+'), '_');

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final rawName = json['name'] as String? ?? '';
    final defaultUsername =
        rawName.toLowerCase().replaceAll(RegExp(r'\s+'), '_');
    return UserModel(
      uid: json['uid'] as String? ?? '',
      username: json['username'] as String? ?? defaultUsername,
      name: rawName,
      email: json['email'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String)
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'uid': uid,
      'username': username,
      'name': name,
      'email': email,
      'phone': phone,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  UserModel copyWith({
    String? uid,
    String? username,
    String? name,
    String? email,
    String? phone,
    DateTime? createdAt,
  }) {
    return UserModel(
      uid: uid ?? this.uid,
      username: username ?? this.username,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
