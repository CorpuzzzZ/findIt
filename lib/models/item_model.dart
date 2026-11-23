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

enum ItemStatus {
  reported,
  possibleMatch,
  claimed,
  verified,
  returned,
  closed,
  flagged;

  String toMap() {
    switch (this) {
      case ItemStatus.possibleMatch:
        return 'possible_match';
      default:
        return name;
    }
  }

  static ItemStatus fromString(String? status) {
    switch (status) {
      case 'possible_match':
        return ItemStatus.possibleMatch;
      case 'claimed':
        return ItemStatus.claimed;
      case 'verified':
        return ItemStatus.verified;
      case 'returned':
        return ItemStatus.returned;
      case 'closed':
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

  /// Ordered flow: Reported -> Possible match -> Claimed -> Verified -> Returned -> Closed
  static const List<ItemStatus> orderedFlow = [
    ItemStatus.reported,
    ItemStatus.possibleMatch,
    ItemStatus.claimed,
    ItemStatus.verified,
    ItemStatus.returned,
    ItemStatus.closed,
  ];

  int get flowIndex => orderedFlow.indexOf(this);

  ItemStatus? get nextStatus {
    final idx = flowIndex;
    if (idx >= 0 && idx < orderedFlow.length - 1) {
      return orderedFlow[idx + 1];
    }
    return null;
  }

  /// Validates if transitioning from `this` to `target` follows the strict flow
  bool canTransitionTo(ItemStatus target) {
    if (this == target) return true;
    if (target == ItemStatus.flagged) return true; // Can be flagged at any point
    if (this == ItemStatus.flagged) return true; // Flag can be cleared to resume
    if (target == ItemStatus.closed) return true; // Can be closed at any point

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
  });

  bool get isLost => type == ItemType.lost;
  bool get isFound => type == ItemType.found;

  factory ItemModel.fromMap(Map<String, dynamic> map, String documentId) {
    return ItemModel(
      id: documentId,
      type: ItemType.fromString(map['type'] as String?),
      title: map['title'] as String? ?? '',
      category: map['category'] as String? ?? 'General',
      description: map['description'] as String? ?? '',
      location: map['location'] as String? ?? '',
      incidentDateTime: (map['incidentDateTime'] as Timestamp?)?.toDate() ?? DateTime.now(),
      photoUrls: (map['photoUrls'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      isHoldingOffice: map['isHoldingOffice'] as bool? ?? false,
      privateDetails: map['privateDetails'] as String?,
      contactDetails: map['contactDetails'] as String?,
      status: ItemStatus.fromString(map['status'] as String?),
      isFlagged: map['isFlagged'] as bool? ?? (map['status'] == 'flagged'),
      flagReason: map['flagReason'] as String?,
      userId: map['userId'] as String? ?? '',
      userName: map['userName'] as String?,
      userEmail: map['userEmail'] as String?,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate(),
      matchedCount: map['matchedCount'] as int? ?? 0,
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
    );
  }
}
