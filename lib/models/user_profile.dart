class UserProfile {
  final String uid;
  final String email;
  String name;
  String? phone;
  final DateTime createdAt;
  DateTime? lastLogin;

  UserProfile({
    required this.uid,
    required this.email,
    required this.name,
    this.phone,
    required this.createdAt,
    this.lastLogin,
  });

  // Convert UserProfile to JSON for Firestore
  Map<String, dynamic> toJson() {
    return {
      'uid': uid,
      'email': email,
      'name': name,
      'phone': phone,
      'createdAt': createdAt.toIso8601String(),
      'lastLogin': lastLogin?.toIso8601String(),
    };
  }

  // Create UserProfile from Firestore
  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      uid: json['uid'] as String,
      email: json['email'] as String,
      name: json['name'] as String,
      phone: json['phone'] as String?,
      createdAt: DateTime.parse(json['createdAt'] as String),
      lastLogin: json['lastLogin'] != null
          ? DateTime.parse(json['lastLogin'] as String)
          : null,
    );
  }

  // Create a copy with updated fields
  UserProfile copyWith({
    String? uid,
    String? email,
    String? name,
    String? phone,
    DateTime? createdAt,
    DateTime? lastLogin,
  }) {
    return UserProfile(
      uid: uid ?? this.uid,
      email: email ?? this.email,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      createdAt: createdAt ?? this.createdAt,
      lastLogin: lastLogin ?? this.lastLogin,
    );
  }

  // Create UserProfile from Firebase User
  factory UserProfile.fromFirebaseUser(
    String uid,
    String email, {
    String? name,
    String? phone,
  }) {
    return UserProfile(
      uid: uid,
      email: email,
      name: name ?? email.split('@')[0],
      phone: phone,
      createdAt: DateTime.now(),
      lastLogin: DateTime.now(),
    );
  }
}
