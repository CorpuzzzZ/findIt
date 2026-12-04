import 'package:cloud_firestore/cloud_firestore.dart';

enum TurnoverStatus {
  requested,
  accepted,
  turnedOver,
  completed,
  declined;

  String toMap() {
    switch (this) {
      case TurnoverStatus.turnedOver:
        return 'turned_over';
      default:
        return name;
    }
  }

  String get displayName {
    switch (this) {
      case TurnoverStatus.requested:
        return 'Requested';
      case TurnoverStatus.accepted:
        return 'Accepted by office';
      case TurnoverStatus.turnedOver:
        return 'Turned over';
      case TurnoverStatus.completed:
        return 'Completed';
      case TurnoverStatus.declined:
        return 'Declined';
    }
  }

  static TurnoverStatus? fromString(String? value) {
    switch (value) {
      case 'requested':
        return TurnoverStatus.requested;
      case 'accepted':
        return TurnoverStatus.accepted;
      case 'turned_over':
        return TurnoverStatus.turnedOver;
      case 'completed':
        return TurnoverStatus.completed;
      case 'declined':
        return TurnoverStatus.declined;
      default:
        return null;
    }
  }
}

/// Represents the office custody turnover state of an item or claim.
class TurnoverRecord {
  final String entityId;
  final TurnoverStatus? status;
  final String? evidencePhotoUrl;
  final DateTime? requestedAt;
  final DateTime? acceptedAt;
  final DateTime? completedAt;

  const TurnoverRecord({
    required this.entityId,
    this.status,
    this.evidencePhotoUrl,
    this.requestedAt,
    this.acceptedAt,
    this.completedAt,
  });

  factory TurnoverRecord.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return TurnoverRecord.fromMap(doc.data() ?? const {}, doc.id);
  }

  factory TurnoverRecord.fromMap(Map<String, dynamic> map, String entityId) {
    return TurnoverRecord(
      entityId: entityId,
      status: TurnoverStatus.fromString(map['turnoverStatus'] as String?),
      evidencePhotoUrl: map['turnoverEvidencePhotoUrl'] as String?,
      requestedAt: (map['turnoverRequestedAt'] as Timestamp?)?.toDate(),
      acceptedAt: (map['turnoverAcceptedAt'] as Timestamp?)?.toDate(),
      completedAt: (map['turnoverCompletedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'turnoverStatus': status?.toMap(),
      'turnoverEvidencePhotoUrl': evidencePhotoUrl,
      'turnoverRequestedAt':
          requestedAt != null ? Timestamp.fromDate(requestedAt!) : null,
      'turnoverAcceptedAt':
          acceptedAt != null ? Timestamp.fromDate(acceptedAt!) : null,
      'turnoverCompletedAt':
          completedAt != null ? Timestamp.fromDate(completedAt!) : null,
    };
  }
}
