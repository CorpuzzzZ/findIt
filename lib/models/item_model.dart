import 'package:cloud_firestore/cloud_firestore.dart';

enum ItemType {
  lost,
  found;

  String toMap() => name;

  static ItemType fromString(String? type) {
    if (type == 'found') return ItemType.found;
    return ItemType.lost;
  }
}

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

enum ItemStatus {
  reported,
  possibleMatch,
  verifiedAwaitingClaim,
  claimed,
  verified,
  returned,
  closed,
  flagged;

  String toMap() {
    switch (this) {
      case ItemStatus.possibleMatch:
        return 'possible_match';
      case ItemStatus.verifiedAwaitingClaim:
        return 'verified_awaiting_claim';
      default:
        return name;
    }
  }

  static ItemStatus fromString(String? status) {
    switch (status?.trim().toLowerCase()) {
      case 'possible_match':
      case 'possiblematch':
      case 'possible match':
        return ItemStatus.possibleMatch;
      case 'verified_awaiting_claim':
      case 'verifiedawaitingclaim':
      case 'verified — awaiting claim':
      case 'verified - awaiting claim':
        return ItemStatus.verifiedAwaitingClaim;
      case 'claimed':
        return ItemStatus.claimed;
      case 'verified':
        return ItemStatus.verified;
      case 'returned':
        return ItemStatus.returned;
      case 'closed':
      case 'resolved':
      case 'solved':
        return ItemStatus.closed;
      case 'flagged':
        return ItemStatus.flagged;
      case 'reported':
      default:
        return ItemStatus.reported;
    }
  }

  String get displayName {
    switch (this) {
      case ItemStatus.reported:
        return 'Reported';
      case ItemStatus.possibleMatch:
        return 'Possible match';
      case ItemStatus.verifiedAwaitingClaim:
        return 'Verified — awaiting claim';
      case ItemStatus.claimed:
        return 'Claimed';
      case ItemStatus.verified:
        return 'Verified';
      case ItemStatus.returned:
        return 'Returned';
      case ItemStatus.closed:
        return 'Closed';
      case ItemStatus.flagged:
        return 'Flagged';
    }
  }

  /// Ordered flow for found items:
  /// Reported -> Possible match -> Verified — awaiting claim -> Claimed -> Verified -> Returned -> Closed
  static const List<ItemStatus> orderedFlow = [
    ItemStatus.reported,
    ItemStatus.possibleMatch,
    ItemStatus.verifiedAwaitingClaim,
    ItemStatus.claimed,
    ItemStatus.verified,
    ItemStatus.returned,
    ItemStatus.closed,
  ];

  /// Ordered flow for lost items (excludes Verified — awaiting claim, which is for found items only):
  /// Reported -> Possible match -> Claimed -> Verified -> Returned -> Closed
  static const List<ItemStatus> lostOrderedFlow = [
    ItemStatus.reported,
    ItemStatus.possibleMatch,
    ItemStatus.claimed,
    ItemStatus.verified,
    ItemStatus.returned,
    ItemStatus.closed,
  ];

  static List<ItemStatus> flowForType(ItemType type) =>
      type == ItemType.lost ? lostOrderedFlow : orderedFlow;

  int get flowIndex => orderedFlow.indexOf(this);

  ItemStatus? get nextStatus {
    final idx = flowIndex;
    if (idx >= 0 && idx < orderedFlow.length - 1) {
      return orderedFlow[idx + 1];
    }
    return null;
  }

  ItemStatus? nextStatusForType(ItemType type) {
    final flow = flowForType(type);
    final idx = flow.indexOf(this);
    if (idx >= 0 && idx < flow.length - 1) {
      return flow[idx + 1];
    }
    return null;
  }

  /// Validates if transitioning from `this` to `target` follows the allowed flow
  bool canTransitionTo(ItemStatus target) {
    if (this == target) return true;
    if (target == ItemStatus.flagged) return true; // Can be flagged at any point
    if (this == ItemStatus.flagged) return true; // Flag can be cleared to resume
    if (target == ItemStatus.closed) return true; // Can be closed at any point

    // Allow verifying directly from reported or possibleMatch
    if ((this == ItemStatus.reported || this == ItemStatus.possibleMatch) &&
        target == ItemStatus.verifiedAwaitingClaim) {
      return true;
    }

    // Allow direct claim from reported, possibleMatch, or verifiedAwaitingClaim
    if ((this == ItemStatus.reported ||
            this == ItemStatus.possibleMatch ||
            this == ItemStatus.verifiedAwaitingClaim) &&
        target == ItemStatus.claimed) {
      return true;
    }

    // Rollback transitions when an admin rejects a claim
    if (this == ItemStatus.claimed &&
        (target == ItemStatus.reported ||
            target == ItemStatus.possibleMatch ||
            target == ItemStatus.verifiedAwaitingClaim)) {
      return true;
    }

    final currentIndex = flowIndex;
    final targetIndex = target.flowIndex;

    // Must be the immediate next step in the flow
    return currentIndex != -1 && targetIndex == currentIndex + 1;
  }
}

class ItemModel {
  final String id;
  final ItemType type;
  final String title;
  final String category;
  final String description;
  final String location;
  final DateTime incidentDateTime;
  final List<String> photoUrls;
  final bool isHoldingOffice; // If item is deposited at office / admin desk
  final String? privateDetails; // Confidential info used for ownership verification
  final String? lockScreenDetails; // Confidential Electronics-only lock screen / passcode pattern
  final String? contactDetails; // Private phone/email for office communication
  final ItemStatus status;
  final bool isFlagged;
  final String? flagReason;
  final String userId;
  final String? userName;
  final String? userEmail;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final int matchedCount;
  final String? verifiedByRole; // 'finder' or 'admin'
  final String? verifiedById;
  final DateTime? verifiedAt;
  final TurnoverStatus? turnoverStatus;
  final String? turnoverEvidencePhotoUrl;
  final DateTime? turnoverRequestedAt;
  final DateTime? turnoverAcceptedAt;
  final DateTime? turnoverCompletedAt;
  final String? serialNumber;

  const ItemModel({
    required this.id,
    required this.type,
    required this.title,
    required this.category,
    required this.description,
    required this.location,
    required this.incidentDateTime,
    this.photoUrls = const [],
    this.isHoldingOffice = false,
    this.privateDetails,
    this.lockScreenDetails,
    this.contactDetails,
    this.status = ItemStatus.reported,
    this.isFlagged = false,
    this.flagReason,
    required this.userId,
    this.userName,
    this.userEmail,
    required this.createdAt,
    this.updatedAt,
    this.matchedCount = 0,
    this.verifiedByRole,
    this.verifiedById,
    this.verifiedAt,
    this.turnoverStatus,
    this.turnoverEvidencePhotoUrl,
    this.turnoverRequestedAt,
    this.turnoverAcceptedAt,
    this.turnoverCompletedAt,
    this.serialNumber,
  });

  /// Formats a sequential found-item serial number, e.g. "FND-2026-0001".
  static String formatSerialNumber(int year, int sequence) =>
      'FND-$year-${sequence.toString().padLeft(4, '0')}';

  bool get isLost => type == ItemType.lost;
  bool get isFound => type == ItemType.found;
  bool get isFinished => status == ItemStatus.returned || status == ItemStatus.closed;
  bool get canFinderEdit =>
      !isFinished &&
      !(isFound && (isHoldingOffice || turnoverStatus == TurnoverStatus.completed));

  String get verifiedHolderLabel {
    if (verifiedByRole == 'admin' || (verifiedByRole == null && isHoldingOffice)) {
      return 'Verified by admin — at the office';
    }
    return 'Verified by finder';
  }

  factory ItemModel.fromMap(Map<String, dynamic> map, String documentId) {
    return ItemModel(
      id: documentId,
      type: ItemType.fromString(map['type'] as String?),
      title: map['title'] as String? ?? '',
      category: map['category'] as String? ?? 'General',
      description: map['description'] as String? ?? '',
      location: map['location'] as String? ?? '',
      incidentDateTime: (map['incidentDateTime'] as Timestamp?)?.toDate() ?? DateTime.now(),
      photoUrls: (map['photoUrls'] as List<dynamic>?)
              ?.where((e) => e != null)
              .map((e) => e.toString())
              .toList() ??
          [],
      isHoldingOffice: map['isHoldingOffice'] as bool? ?? false,
      privateDetails: map['privateDetails'] as String?,
      lockScreenDetails: map['lockScreenDetails'] as String?,
      contactDetails: map['contactDetails'] as String?,
      status: ((map['isResolved'] as bool? ?? false) || (map['isSolved'] as bool? ?? false))
          ? ItemStatus.closed
          : ItemStatus.fromString(map['status'] as String?),
      isFlagged: map['isFlagged'] as bool? ?? (map['status'] == 'flagged'),
      flagReason: map['flagReason'] as String?,
      userId: map['userId'] as String? ?? '',
      userName: map['userName'] as String?,
      userEmail: map['userEmail'] as String?,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate(),
      matchedCount: (map['matchedCount'] as num?)?.toInt() ?? 0,
      verifiedByRole: map['verifiedByRole'] as String?,
      verifiedById: map['verifiedById'] as String?,
      verifiedAt: (map['verifiedAt'] as Timestamp?)?.toDate(),
      turnoverStatus: TurnoverStatus.fromString(map['turnoverStatus'] as String?),
      turnoverEvidencePhotoUrl: map['turnoverEvidencePhotoUrl'] as String?,
      turnoverRequestedAt: (map['turnoverRequestedAt'] as Timestamp?)?.toDate(),
      turnoverAcceptedAt: (map['turnoverAcceptedAt'] as Timestamp?)?.toDate(),
      turnoverCompletedAt: (map['turnoverCompletedAt'] as Timestamp?)?.toDate(),
      serialNumber: map['serialNumber'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'type': type.toMap(),
      'title': title,
      'category': category,
      'description': description,
      'location': location,
      'incidentDateTime': Timestamp.fromDate(incidentDateTime),
      'photoUrls': photoUrls,
      'isHoldingOffice': isHoldingOffice,
      'privateDetails': privateDetails,
      'lockScreenDetails': lockScreenDetails,
      'contactDetails': contactDetails,
      'status': status.toMap(),
      'isFlagged': isFlagged,
      'flagReason': flagReason,
      'userId': userId,
      'userName': userName,
      'userEmail': userEmail,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': updatedAt != null ? Timestamp.fromDate(updatedAt!) : null,
      'matchedCount': matchedCount,
      'verifiedByRole': verifiedByRole,
      'verifiedById': verifiedById,
      'verifiedAt': verifiedAt != null ? Timestamp.fromDate(verifiedAt!) : null,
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
      'serialNumber': serialNumber,
    };
  }

  ItemModel copyWith({
    String? id,
    ItemType? type,
    String? title,
    String? category,
    String? description,
    String? location,
    DateTime? incidentDateTime,
    List<String>? photoUrls,
    bool? isHoldingOffice,
    String? privateDetails,
    String? lockScreenDetails,
    bool clearLockScreenDetails = false,
    String? contactDetails,
    ItemStatus? status,
    bool? isFlagged,
    String? flagReason,
    String? userId,
    String? userName,
    String? userEmail,
    DateTime? createdAt,
    DateTime? updatedAt,
    int? matchedCount,
    String? verifiedByRole,
    String? verifiedById,
    DateTime? verifiedAt,
    TurnoverStatus? turnoverStatus,
    String? turnoverEvidencePhotoUrl,
    DateTime? turnoverRequestedAt,
    DateTime? turnoverAcceptedAt,
    DateTime? turnoverCompletedAt,
    String? serialNumber,
  }) {
    return ItemModel(
      id: id ?? this.id,
      type: type ?? this.type,
      title: title ?? this.title,
      category: category ?? this.category,
      description: description ?? this.description,
      location: location ?? this.location,
      incidentDateTime: incidentDateTime ?? this.incidentDateTime,
      photoUrls: photoUrls ?? this.photoUrls,
      isHoldingOffice: isHoldingOffice ?? this.isHoldingOffice,
      privateDetails: privateDetails ?? this.privateDetails,
      lockScreenDetails: clearLockScreenDetails ? null : (lockScreenDetails ?? this.lockScreenDetails),
      contactDetails: contactDetails ?? this.contactDetails,
      status: status ?? this.status,
      isFlagged: isFlagged ?? this.isFlagged,
      flagReason: flagReason ?? this.flagReason,
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      userEmail: userEmail ?? this.userEmail,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      matchedCount: matchedCount ?? this.matchedCount,
      verifiedByRole: verifiedByRole ?? this.verifiedByRole,
      verifiedById: verifiedById ?? this.verifiedById,
      verifiedAt: verifiedAt ?? this.verifiedAt,
      turnoverStatus: turnoverStatus ?? this.turnoverStatus,
      turnoverEvidencePhotoUrl:
          turnoverEvidencePhotoUrl ?? this.turnoverEvidencePhotoUrl,
      turnoverRequestedAt: turnoverRequestedAt ?? this.turnoverRequestedAt,
      turnoverAcceptedAt: turnoverAcceptedAt ?? this.turnoverAcceptedAt,
      turnoverCompletedAt: turnoverCompletedAt ?? this.turnoverCompletedAt,
      serialNumber: serialNumber ?? this.serialNumber,
    );
  }
}
