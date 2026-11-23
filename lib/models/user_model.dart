import 'package:cloud_firestore/cloud_firestore.dart';

enum UserRole {
  user,
  admin;

  String toMap() => name;

  static UserRole fromString(String? role) {
    if (role == 'admin') return UserRole.admin;
    return UserRole.user;
  }
}

class UserModel {
  final String id;
  final String email;
  final String firstName;
  final String? middleName;
  final String lastName;
  final String? schoolOrCommunityId;
  final UserRole role;
  final bool isActive;
  final String? photoUrl;
  final DateTime createdAt;
  final DateTime? lastLoginAt;

  const UserModel({
    required this.id,
    required this.email,
    required this.firstName,
    this.middleName,
    required this.lastName,
    this.schoolOrCommunityId,
    this.role = UserRole.user,
    this.isActive = true,
    this.photoUrl,
    required this.createdAt,
    this.lastLoginAt,
  });

  String get fullName {
    if (middleName != null && middleName!.isNotEmpty) {
      return '$firstName $middleName $lastName';
    }
    return '$firstName $lastName';
  }

  String get initials {
    final first = firstName.isNotEmpty ? firstName[0].toUpperCase() : '';
    final last = lastName.isNotEmpty ? lastName[0].toUpperCase() : '';
    return '$first$last';
  }

  bool get isAdmin => role == UserRole.admin;

  factory UserModel.fromMap(Map<String, dynamic> map, String documentId) {
    return UserModel(
      id: documentId,
      email: map['email'] as String? ?? '',
      firstName: map['firstName'] as String? ?? '',
      middleName: map['middleName'] as String?,
      lastName: map['lastName'] as String? ?? '',
      schoolOrCommunityId: map['schoolOrCommunityId'] as String?,
      role: UserRole.fromString(map['role'] as String?),
      isActive: map['isActive'] as bool? ?? true,
      photoUrl: map['photoUrl'] as String?,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      lastLoginAt: (map['lastLoginAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'email': email,
      'firstName': firstName,
      'middleName': middleName,
      'lastName': lastName,
      'schoolOrCommunityId': schoolOrCommunityId,
      'role': role.toMap(),
      'isActive': isActive,
      'photoUrl': photoUrl,
      'createdAt': Timestamp.fromDate(createdAt),
      'lastLoginAt': lastLoginAt != null ? Timestamp.fromDate(lastLoginAt!) : null,
    };
  }

  UserModel copyWith({
    String? id,
    String? email,
    String? firstName,
    String? middleName,
    String? lastName,
    String? schoolOrCommunityId,
    UserRole? role,
    bool? isActive,
    String? photoUrl,
    DateTime? createdAt,
    DateTime? lastLoginAt,
  }) {
    return UserModel(
      id: id ?? this.id,
      email: email ?? this.email,
      firstName: firstName ?? this.firstName,
      middleName: middleName ?? this.middleName,
      lastName: lastName ?? this.lastName,
      schoolOrCommunityId: schoolOrCommunityId ?? this.schoolOrCommunityId,
      role: role ?? this.role,
      isActive: isActive ?? this.isActive,
      photoUrl: photoUrl ?? this.photoUrl,
      createdAt: createdAt ?? this.createdAt,
      lastLoginAt: lastLoginAt ?? this.lastLoginAt,
    );
  }
}
