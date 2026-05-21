import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  final String uid;
  final String name;
  final String email;
  final String role; // 'admin' or 'auditor'
  final String teamId;
  final DateTime createdAt;
  final bool isActive;
  final String fcmToken;
  final DateTime lastLoginAt;

  UserModel({
    required this.uid,
    required this.name,
    required this.email,
    required this.role,
    required this.teamId,
    required this.createdAt,
    this.isActive = true,
    this.fcmToken = '',
    required this.lastLoginAt,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      uid: json['uid'] ?? '',
      name: json['name'] ?? '',
      email: json['email'] ?? '',
      role: json['role'] ?? 'auditor',
      teamId: json['teamId'] ?? '',
      createdAt: (json['createdAt'] as Timestamp).toDate(),
      isActive: json['isActive'] ?? true,
      fcmToken: json['fcmToken'] ?? '',
      lastLoginAt: (json['lastLoginAt'] as Timestamp).toDate(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'uid': uid,
      'name': name,
      'email': email,
      'role': role,
      'teamId': teamId,
      'createdAt': Timestamp.fromDate(createdAt),
      'isActive': isActive,
      'fcmToken': fcmToken,
      'lastLoginAt': Timestamp.fromDate(lastLoginAt),
    };
  }

  UserModel copyWith({
    String? uid,
    String? name,
    String? email,
    String? role,
    String? teamId,
    DateTime? createdAt,
    bool? isActive,
    String? fcmToken,
    DateTime? lastLoginAt,
  }) {
    return UserModel(
      uid: uid ?? this.uid,
      name: name ?? this.name,
      email: email ?? this.email,
      role: role ?? this.role,
      teamId: teamId ?? this.teamId,
      createdAt: createdAt ?? this.createdAt,
      isActive: isActive ?? this.isActive,
      fcmToken: fcmToken ?? this.fcmToken,
      lastLoginAt: lastLoginAt ?? this.lastLoginAt,
    );
  }

  factory UserModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return UserModel.fromJson(data);
  }
}

