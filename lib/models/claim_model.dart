import 'package:cloud_firestore/cloud_firestore.dart';

enum ClaimStatus {
  pending,
  verified,
  rejected;

  String toMap() => name;

  String get displayName {
    switch (this) {
      case ClaimStatus.pending:
        return 'Pending review';
      case ClaimStatus.verified:
        return 'Verified';
      case ClaimStatus.rejected:
        return 'Rejected';
    }
  }

  static ClaimStatus fromString(String? status) {
    switch (status) {
      case 'verified':
        return ClaimStatus.verified;
      case 'rejected':
        return ClaimStatus.rejected;
      case 'pending':
      case 'pending_review':
      default:
        return ClaimStatus.pending;
    }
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
      proofPhotoUrls: (map['proofPhotoUrls'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      status: ClaimStatus.fromString(map['status'] as String?),
      rejectionReason: map['rejectionReason'] as String?,
      handoverDateTime: (map['handoverDateTime'] as Timestamp?)?.toDate(),
      handoverLocation: map['handoverLocation'] as String?,
      verifiedById: map['verifiedById'] as String?,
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
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
