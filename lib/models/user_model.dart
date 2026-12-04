import 'package:cloud_firestore/cloud_firestore.dart';
import 'badge_model.dart';
export 'badge_model.dart';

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
  final int reunionsHelped;
  final Map<String, EarnedBadgeRecord> earnedBadges;
  final List<String> fcmTokens;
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
    this.reunionsHelped = 0,
    this.earnedBadges = const {},
    this.fcmTokens = const [],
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

  factory UserModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    return UserModel.fromMap(doc.data() ?? const {}, doc.id);
  }

  factory UserModel.fromMap(Map<String, dynamic> map, String documentId) {
    final rawBadges = map['earnedBadges'] as Map<String, dynamic>?;
    final parsedBadges = <String, EarnedBadgeRecord>{};
    if (rawBadges != null) {
      for (final entry in rawBadges.entries) {
        if (entry.value is Map<String, dynamic>) {
          parsedBadges[entry.key] = EarnedBadgeRecord.fromMap(
            entry.value as Map<String, dynamic>,
            entry.key,
          );
        }
      }
    }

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
      reunionsHelped: (map['reunionsHelped'] as num?)?.toInt() ?? 0,
      earnedBadges: parsedBadges,
      fcmTokens: (map['fcmTokens'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .where((e) => e.isNotEmpty)
              .toList() ??
          const [],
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
      'reunionsHelped': reunionsHelped,
      'earnedBadges': earnedBadges.map((k, v) => MapEntry(k, v.toMap())),
      'fcmTokens': fcmTokens,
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
    int? reunionsHelped,
    Map<String, EarnedBadgeRecord>? earnedBadges,
    List<String>? fcmTokens,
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
      reunionsHelped: reunionsHelped ?? this.reunionsHelped,
      earnedBadges: earnedBadges ?? this.earnedBadges,
      fcmTokens: fcmTokens ?? this.fcmTokens,
      createdAt: createdAt ?? this.createdAt,
      lastLoginAt: lastLoginAt ?? this.lastLoginAt,
    );
  }
}
