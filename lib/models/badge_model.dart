import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// Persisted achievement badge record stored per user in Firestore (`users/{uid}.earnedBadges`).
class EarnedBadgeRecord {
  final String id;
  final DateTime earnedAt;
  final String earnedAction;

  const EarnedBadgeRecord({
    required this.id,
    required this.earnedAt,
    required this.earnedAction,
  });

  factory EarnedBadgeRecord.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return EarnedBadgeRecord.fromMap(doc.data() ?? const {}, doc.id);
  }

  factory EarnedBadgeRecord.fromMap(Map<String, dynamic> map, String id) {
    return EarnedBadgeRecord(
      id: id,
      earnedAt: (map['earnedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      earnedAction: map['earnedAction'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'earnedAt': Timestamp.fromDate(earnedAt),
      'earnedAction': earnedAction,
    };
  }
}

/// Presentation-ready badge entity computed from user activity and persisted badge records.
class FinderBadge {
  final String id;
  final String title;
  final String description;
  final String condition;
  final IconData icon;
  final Color color;
  final bool earned;
  final String? earnedDetails;
  final int currentProgress;
  final int targetProgress;
  final String progressUnit;

  const FinderBadge({
    required this.id,
    required this.title,
    required this.description,
    required this.condition,
    required this.icon,
    required this.color,
    required this.earned,
    this.earnedDetails,
    required this.currentProgress,
    required this.targetProgress,
    required this.progressUnit,
  });

  double get progressRatio {
    if (targetProgress <= 0) return earned ? 1.0 : 0.0;
    return (currentProgress / targetProgress).clamp(0.0, 1.0);
  }

  String get progressText => '$currentProgress of $targetProgress $progressUnit';
}
