import 'package:cloud_firestore/cloud_firestore.dart';

enum AuditAction {
  userDeactivated,
  userActivated,
  roleChanged,
  postRemoved,
  postFlagged,
  postUnflagged,
  claimVerified,
  claimRejected;

  String toMap() => name;

  String get displayName {
    switch (this) {
      case AuditAction.userDeactivated:
        return 'User deactivated';
      case AuditAction.userActivated:
        return 'User activated';
      case AuditAction.roleChanged:
        return 'Role changed';
      case AuditAction.postRemoved:
        return 'Post removed';
      case AuditAction.postFlagged:
        return 'Post flagged';
      case AuditAction.postUnflagged:
        return 'Post unflagged';
      case AuditAction.claimVerified:
        return 'Claim verified';
      case AuditAction.claimRejected:
        return 'Claim rejected';
    }
  }

  static AuditAction fromString(String? value) {
    for (final action in AuditAction.values) {
      if (action.name == value) return action;
    }
    return AuditAction.postFlagged;
  }
}

class AuditLogModel {
  final String id;
  final String adminId;
  final String adminName;
  final AuditAction action;
  final String targetId;
  final String targetName;
  final String? details;
  final DateTime createdAt;

  const AuditLogModel({
    required this.id,
    required this.adminId,
    required this.adminName,
    required this.action,
    required this.targetId,
    required this.targetName,
    this.details,
    required this.createdAt,
  });

  factory AuditLogModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return AuditLogModel.fromMap(doc.data() ?? const {}, doc.id);
  }

  factory AuditLogModel.fromMap(Map<String, dynamic> map, String documentId) {
    return AuditLogModel(
      id: documentId,
      adminId: map['adminId'] as String? ?? '',
      adminName: map['adminName'] as String? ?? '',
      action: AuditAction.fromString(map['action'] as String?),
      targetId: map['targetId'] as String? ?? '',
      targetName: map['targetName'] as String? ?? '',
      details: map['details'] as String?,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'adminId': adminId,
      'adminName': adminName,
      'action': action.toMap(),
      'targetId': targetId,
      'targetName': targetName,
      'details': details,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}
