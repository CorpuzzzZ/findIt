import 'package:cloud_firestore/cloud_firestore.dart';
import 'item_model.dart';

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

enum ClaimStatus {
  pending,
  verified,
  rejected,
  expired;

  String toMap() => name;

  String get displayName {
    switch (this) {
      case ClaimStatus.pending:
        return 'Pending review';
      case ClaimStatus.verified:
        return 'Verified';
      case ClaimStatus.rejected:
        return 'Rejected';
      case ClaimStatus.expired:
        return 'Expired (3 missed)';
    }
  }

  static ClaimStatus fromString(String? status) {
    switch (status) {
      case 'verified':
        return ClaimStatus.verified;
      case 'rejected':
        return ClaimStatus.rejected;
      case 'expired':
        return ClaimStatus.expired;
      case 'pending':
      case 'pending_review':
      default:
        return ClaimStatus.pending;
    }
  }
}

class HandoverAttemptRecord {
  final int attemptNumber;
  final String? location;
  final DateTime? scheduledTime;
  final String outcome;
  final String reason;
  final DateTime recordedAt;

  const HandoverAttemptRecord({
    required this.attemptNumber,
    this.location,
    this.scheduledTime,
    this.outcome = 'Missed',
    required this.reason,
    required this.recordedAt,
  });

  factory HandoverAttemptRecord.fromMap(Map<String, dynamic> map) {
    return HandoverAttemptRecord(
      attemptNumber: (map['attemptNumber'] as num?)?.toInt() ?? 1,
      location: map['location'] as String?,
      scheduledTime: (map['scheduledTime'] as Timestamp?)?.toDate(),
      outcome: map['outcome'] as String? ?? 'Missed',
      reason: map['reason'] as String? ?? '',
      recordedAt: (map['recordedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'attemptNumber': attemptNumber,
      'location': location,
      'scheduledTime':
          scheduledTime != null ? Timestamp.fromDate(scheduledTime!) : null,
      'outcome': outcome,
      'reason': reason,
      'recordedAt': Timestamp.fromDate(recordedAt),
    };
  }
}

class ClaimModel {
  final String id;
  final String itemId;
  final String itemTitle;
  final String? itemPhoto;
  final String itemCategory;
  final String itemLocation;
  final String finderUserId;
  final bool isHoldingOffice;
  final String claimantId;
  final String claimantName;
  final String? claimantEmail;
  final String? claimantContact;
  final String claimDescription;

  // Private Evidence Fields (Visible ONLY to claimant, finder, or office admin if isHoldingOffice)
  final String? marksOrScratches;
  final String? brandOrColorDetails;
  final String? contentsInside;
  final String? lockCodeOrPasscode;
  final List<String> proofPhotoUrls;

  final ClaimStatus status;
  final String? rejectionReason;
  final DateTime? handoverDateTime;
  final String? handoverLocation;
  final String? verifiedById;
  static const int maxHandoverAttempts = 3;

  final String? returnEvidencePhotoUrl;
  final DateTime? returnedAt;
  final int missedHandoverCount;
  final String? postExpiryCustody;
  final TurnoverStatus? turnoverStatus;
  final String? turnoverEvidencePhotoUrl;
  final DateTime? turnoverRequestedAt;
  final DateTime? turnoverAcceptedAt;
  final DateTime? turnoverCompletedAt;
  final List<HandoverAttemptRecord> handoverHistory;
  final DateTime createdAt;
  final DateTime? updatedAt;

  const ClaimModel({
    required this.id,
    required this.itemId,
    required this.itemTitle,
    this.itemPhoto,
    this.itemCategory = 'General',
    this.itemLocation = '',
    required this.finderUserId,
    this.isHoldingOffice = false,
    required this.claimantId,
    required this.claimantName,
    this.claimantEmail,
    this.claimantContact,
    required this.claimDescription,
    this.marksOrScratches,
    this.brandOrColorDetails,
    this.contentsInside,
    this.lockCodeOrPasscode,
    this.proofPhotoUrls = const [],
    this.status = ClaimStatus.pending,
    this.rejectionReason,
    this.handoverDateTime,
    this.handoverLocation,
    this.verifiedById,
    this.returnEvidencePhotoUrl,
    this.returnedAt,
    this.missedHandoverCount = 0,
    this.postExpiryCustody,
    this.turnoverStatus,
    this.turnoverEvidencePhotoUrl,
    this.turnoverRequestedAt,
    this.turnoverAcceptedAt,
    this.turnoverCompletedAt,
    this.handoverHistory = const [],
    required this.createdAt,
    this.updatedAt,
  });

  /// Privacy authorization rule:
  /// Evidence is visible ONLY to:
  /// 1. The claimant
  /// 2. The finder holding the item
  /// 3. The admin ONLY when the item is at the office desk
  bool canViewPrivateEvidence({
    required String currentUserId,
    required bool isAdmin,
  }) {
    if (currentUserId == claimantId) return true;
    if (currentUserId == finderUserId) return true;
    if (isAdmin && isHoldingOffice) return true;
    return false;
  }

  /// Return evidence photo is documentation visible strictly to the finder,
  /// the owner/claimant, and the admin (never shown in public listings or Home feed).
  bool canViewReturnEvidence({
    required String currentUserId,
    required bool isAdmin,
  }) {
    if (currentUserId.isNotEmpty &&
        (currentUserId == claimantId || currentUserId == finderUserId)) {
      return true;
    }
    return isAdmin;
  }

  factory ClaimModel.fromMap(Map<String, dynamic> map, String documentId) {
    return ClaimModel(
      id: documentId,
      itemId: map['itemId'] as String? ?? '',
      itemTitle: map['itemTitle'] as String? ?? '',
      itemPhoto: map['itemPhoto'] as String?,
      itemCategory: map['itemCategory'] as String? ?? 'General',
      itemLocation: map['itemLocation'] as String? ?? '',
      finderUserId: map['finderUserId'] as String? ?? '',
      isHoldingOffice: map['isHoldingOffice'] as bool? ?? false,
      claimantId: map['claimantId'] as String? ?? '',
      claimantName: map['claimantName'] as String? ?? '',
      claimantEmail: map['claimantEmail'] as String?,
      claimantContact: map['claimantContact'] as String?,
      claimDescription: map['claimDescription'] as String? ?? '',
      marksOrScratches: map['marksOrScratches'] as String?,
      brandOrColorDetails: map['brandOrColorDetails'] as String?,
      contentsInside: map['contentsInside'] as String?,
      lockCodeOrPasscode: map['lockCodeOrPasscode'] as String?,
      proofPhotoUrls: (map['proofPhotoUrls'] as List<dynamic>?)
              ?.where((e) => e != null)
              .map((e) => e.toString())
              .toList() ??
          [],
      status: ClaimStatus.fromString(map['status'] as String?),
      rejectionReason: map['rejectionReason'] as String?,
      handoverDateTime: (map['handoverDateTime'] as Timestamp?)?.toDate(),
      handoverLocation: map['handoverLocation'] as String?,
      verifiedById: map['verifiedById'] as String?,
      returnEvidencePhotoUrl: map['returnEvidencePhotoUrl'] as String?,
      returnedAt: (map['returnedAt'] as Timestamp?)?.toDate(),
      missedHandoverCount: (map['missedHandoverCount'] as num?)?.toInt() ?? 0,
      postExpiryCustody: map['postExpiryCustody'] as String?,
      turnoverStatus: TurnoverStatus.fromString(map['turnoverStatus'] as String?),
      turnoverEvidencePhotoUrl: map['turnoverEvidencePhotoUrl'] as String?,
      turnoverRequestedAt: (map['turnoverRequestedAt'] as Timestamp?)?.toDate(),
      turnoverAcceptedAt: (map['turnoverAcceptedAt'] as Timestamp?)?.toDate(),
      turnoverCompletedAt: (map['turnoverCompletedAt'] as Timestamp?)?.toDate(),
      handoverHistory: (map['handoverHistory'] as List<dynamic>?)
              ?.whereType<Map<String, dynamic>>()
              .map(HandoverAttemptRecord.fromMap)
              .toList() ??
          const [],
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'itemId': itemId,
      'itemTitle': itemTitle,
      'itemPhoto': itemPhoto,
      'itemCategory': itemCategory,
      'itemLocation': itemLocation,
      'finderUserId': finderUserId,
      'isHoldingOffice': isHoldingOffice,
      'claimantId': claimantId,
      'claimantName': claimantName,
      'claimantEmail': claimantEmail,
      'claimantContact': claimantContact,
      'claimDescription': claimDescription,
      'marksOrScratches': marksOrScratches,
      'brandOrColorDetails': brandOrColorDetails,
      'contentsInside': contentsInside,
      'lockCodeOrPasscode': lockCodeOrPasscode,
      'proofPhotoUrls': proofPhotoUrls,
      'status': status.toMap(),
      'rejectionReason': rejectionReason,
      'handoverDateTime': handoverDateTime != null ? Timestamp.fromDate(handoverDateTime!) : null,
      'handoverLocation': handoverLocation,
      'verifiedById': verifiedById,
      'returnEvidencePhotoUrl': returnEvidencePhotoUrl,
      'returnedAt': returnedAt != null ? Timestamp.fromDate(returnedAt!) : null,
      'missedHandoverCount': missedHandoverCount,
      'postExpiryCustody': postExpiryCustody,
      'turnoverStatus': turnoverStatus?.toMap(),
      'turnoverEvidencePhotoUrl': turnoverEvidencePhotoUrl,
      'turnoverRequestedAt': turnoverRequestedAt != null
          ? Timestamp.fromDate(turnoverRequestedAt!)
          : null,
      'turnoverAcceptedAt': turnoverAcceptedAt != null
          ? Timestamp.fromDate(turnoverAcceptedAt!)
          : null,
      'turnoverCompletedAt': turnoverCompletedAt != null
          ? Timestamp.fromDate(turnoverCompletedAt!)
          : null,
      'handoverHistory': handoverHistory.map((h) => h.toMap()).toList(),
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': updatedAt != null ? Timestamp.fromDate(updatedAt!) : null,
    };
  }

  ClaimModel copyWith({
    String? id,
    String? itemId,
    String? itemTitle,
    String? itemPhoto,
    String? itemCategory,
    String? itemLocation,
    String? finderUserId,
    bool? isHoldingOffice,
    String? claimantId,
    String? claimantName,
    String? claimantEmail,
    String? claimantContact,
    String? claimDescription,
    String? brandOrColorDetails,
    String? marksOrScratches,
    String? contentsInside,
    String? lockCodeOrPasscode,
    List<String>? proofPhotoUrls,
    ClaimStatus? status,
    String? rejectionReason,
    DateTime? handoverDateTime,
    String? handoverLocation,
    String? verifiedById,
    String? returnEvidencePhotoUrl,
    DateTime? returnedAt,
    int? missedHandoverCount,
    String? postExpiryCustody,
    TurnoverStatus? turnoverStatus,
    String? turnoverEvidencePhotoUrl,
    DateTime? turnoverRequestedAt,
    DateTime? turnoverAcceptedAt,
    DateTime? turnoverCompletedAt,
    List<HandoverAttemptRecord>? handoverHistory,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ClaimModel(
      id: id ?? this.id,
      itemId: itemId ?? this.itemId,
      itemTitle: itemTitle ?? this.itemTitle,
      itemPhoto: itemPhoto ?? this.itemPhoto,
      itemCategory: itemCategory ?? this.itemCategory,
      itemLocation: itemLocation ?? this.itemLocation,
      finderUserId: finderUserId ?? this.finderUserId,
      isHoldingOffice: isHoldingOffice ?? this.isHoldingOffice,
      claimantId: claimantId ?? this.claimantId,
      claimantName: claimantName ?? this.claimantName,
      claimantEmail: claimantEmail ?? this.claimantEmail,
      claimantContact: claimantContact ?? this.claimantContact,
      claimDescription: claimDescription ?? this.claimDescription,
      brandOrColorDetails: brandOrColorDetails ?? this.brandOrColorDetails,
      marksOrScratches: marksOrScratches ?? this.marksOrScratches,
      contentsInside: contentsInside ?? this.contentsInside,
      lockCodeOrPasscode: lockCodeOrPasscode ?? this.lockCodeOrPasscode,
      proofPhotoUrls: proofPhotoUrls ?? this.proofPhotoUrls,
      status: status ?? this.status,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      handoverDateTime: handoverDateTime ?? this.handoverDateTime,
      handoverLocation: handoverLocation ?? this.handoverLocation,
      verifiedById: verifiedById ?? this.verifiedById,
      returnEvidencePhotoUrl: returnEvidencePhotoUrl ?? this.returnEvidencePhotoUrl,
      returnedAt: returnedAt ?? this.returnedAt,
      missedHandoverCount: missedHandoverCount ?? this.missedHandoverCount,
      postExpiryCustody: postExpiryCustody ?? this.postExpiryCustody,
      turnoverStatus: turnoverStatus ?? this.turnoverStatus,
      turnoverEvidencePhotoUrl:
          turnoverEvidencePhotoUrl ?? this.turnoverEvidencePhotoUrl,
      turnoverRequestedAt: turnoverRequestedAt ?? this.turnoverRequestedAt,
      turnoverAcceptedAt: turnoverAcceptedAt ?? this.turnoverAcceptedAt,
      turnoverCompletedAt: turnoverCompletedAt ?? this.turnoverCompletedAt,
      handoverHistory: handoverHistory ?? this.handoverHistory,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  bool get isExpired => status == ClaimStatus.expired;

  /// True after all 3 handover attempts are missed until the finder explicitly
  /// chooses "Keep Holding Item" or "Turn Over to Office".
  bool get isAwaitingFinderDecision =>
      (status == ClaimStatus.expired ||
          missedHandoverCount >= maxHandoverAttempts) &&
      postExpiryCustody == null &&
      !isHoldingOffice &&
      returnedAt == null;

  bool get isTurnoverInProgress =>
      turnoverStatus == TurnoverStatus.requested ||
      turnoverStatus == TurnoverStatus.accepted ||
      turnoverStatus == TurnoverStatus.turnedOver;

  int get currentHandoverAttempt =>
      (missedHandoverCount + 1).clamp(1, maxHandoverAttempts);

  int get remainingHandoverAttempts =>
      (maxHandoverAttempts - missedHandoverCount).clamp(0, maxHandoverAttempts);

  String get handoverAttemptLabel =>
      'Handover attempt $currentHandoverAttempt of $maxHandoverAttempts';

  /// Returns true when this claim's item has been returned (either recorded via
  /// [returnedAt] or the verified claim's item reached Returned/Closed).
  bool isReturnedForStatus(ItemStatus? itemStatus) {
    if (returnedAt != null) return true;
    if (status == ClaimStatus.verified &&
        (itemStatus == ItemStatus.returned || itemStatus == ItemStatus.closed)) {
      return true;
    }
    return false;
  }

  /// Partitions [claims] into active, pending, verified, returned, and rejected lists.
  /// Returned claims are sorted newest first by return date (falling back to updatedAt/createdAt).
  static ({
    List<ClaimModel> active,
    List<ClaimModel> pending,
    List<ClaimModel> verified,
    List<ClaimModel> returned,
    List<ClaimModel> rejected,
  }) partitionForTabs(
    List<ClaimModel> claims,
    Map<String, ItemStatus> itemStatuses,
  ) {
    final active = <ClaimModel>[];
    final pending = <ClaimModel>[];
    final verified = <ClaimModel>[];
    final returned = <ClaimModel>[];
    final rejected = <ClaimModel>[];

    for (final c in claims) {
      final isRet = c.isReturnedForStatus(itemStatuses[c.itemId]);
      if (isRet) {
        returned.add(c);
      } else {
        switch (c.status) {
          case ClaimStatus.pending:
            active.add(c);
            pending.add(c);
            break;
          case ClaimStatus.verified:
            active.add(c);
            verified.add(c);
            break;
          case ClaimStatus.rejected:
            active.add(c);
            rejected.add(c);
            break;
          case ClaimStatus.expired:
            if (c.isAwaitingFinderDecision) {
              active.add(c);
            }
            rejected.add(c);
            break;
        }
      }
    }

    returned.sort((a, b) {
      final aDate = a.returnedAt ?? a.updatedAt ?? a.createdAt;
      final bDate = b.returnedAt ?? b.updatedAt ?? b.createdAt;
      return bDate.compareTo(aDate);
    });

    return (
      active: active,
      pending: pending,
      verified: verified,
      returned: returned,
      rejected: rejected,
    );
  }

  /// Returns the user's active claim (pending or verified) for [itemId], if any.
  /// Rejected claims do not count as active so the user can submit a new claim.
  static ClaimModel? activeClaimForItem(List<ClaimModel> claims, String itemId) {
    for (final c in claims) {
      if (c.itemId == itemId &&
          (c.status == ClaimStatus.pending || c.status == ClaimStatus.verified)) {
        return c;
      }
    }
    return null;
  }
}
