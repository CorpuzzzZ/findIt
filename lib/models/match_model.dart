import 'package:cloud_firestore/cloud_firestore.dart';

class MatchModel {
  final String id;
  final String lostItemId;
  final String foundItemId;
  final String? foundItemSerialNumber;
  final String lostItemTitle;
  final String foundItemTitle;
  final String lostItemCategory;
  final String foundItemCategory;
  final String lostItemLocation;
  final String foundItemLocation;
  final String? lostItemPhoto;
  final String? foundItemPhoto;
  final String lostUserId;
  final String foundUserId;
  final DateTime lostIncidentDate;
  final DateTime foundIncidentDate;
  final int confidenceScore; // e.g. 45 to 98
  final List<String> matchReasons;
  final bool isDismissedByLost;
  final bool isDismissedByFound;
  final DateTime createdAt;

  const MatchModel({
    required this.id,
    required this.lostItemId,
    required this.foundItemId,
    this.foundItemSerialNumber,
    required this.lostItemTitle,
    required this.foundItemTitle,
    required this.lostItemCategory,
    required this.foundItemCategory,
    required this.lostItemLocation,
    required this.foundItemLocation,
    this.lostItemPhoto,
    this.foundItemPhoto,
    required this.lostUserId,
    required this.foundUserId,
    required this.lostIncidentDate,
    required this.foundIncidentDate,
    required this.confidenceScore,
    required this.matchReasons,
    this.isDismissedByLost = false,
    this.isDismissedByFound = false,
    required this.createdAt,
  });

  String get scoreLabel => '$confidenceScore% match';
  String get confidenceLabel => '$scoreLabel • Possible match';

  factory MatchModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    return MatchModel.fromMap(doc.data() ?? const {}, doc.id);
  }

  factory MatchModel.fromMap(Map<String, dynamic> map, String docId) {
    return MatchModel(
      id: docId,
      lostItemId: map['lostItemId'] as String? ?? '',
      foundItemId: map['foundItemId'] as String? ?? '',
      foundItemSerialNumber: map['foundItemSerialNumber'] as String?,
      lostItemTitle: map['lostItemTitle'] as String? ?? '',
      foundItemTitle: map['foundItemTitle'] as String? ?? '',
      lostItemCategory: map['lostItemCategory'] as String? ?? 'General',
      foundItemCategory: map['foundItemCategory'] as String? ?? 'General',
      lostItemLocation: map['lostItemLocation'] as String? ?? '',
      foundItemLocation: map['foundItemLocation'] as String? ?? '',
      lostItemPhoto: map['lostItemPhoto'] as String?,
      foundItemPhoto: map['foundItemPhoto'] as String?,
      lostUserId: map['lostUserId'] as String? ?? '',
      foundUserId: map['foundUserId'] as String? ?? '',
      lostIncidentDate: (map['lostIncidentDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      foundIncidentDate: (map['foundIncidentDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      confidenceScore: (map['confidenceScore'] as num?)?.toInt() ?? 0,
      matchReasons: (map['matchReasons'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      isDismissedByLost: map['isDismissedByLost'] as bool? ?? false,
      isDismissedByFound: map['isDismissedByFound'] as bool? ?? false,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'lostItemId': lostItemId,
      'foundItemId': foundItemId,
      'foundItemSerialNumber': foundItemSerialNumber,
      'lostItemTitle': lostItemTitle,
      'foundItemTitle': foundItemTitle,
      'lostItemCategory': lostItemCategory,
      'foundItemCategory': foundItemCategory,
      'lostItemLocation': lostItemLocation,
      'foundItemLocation': foundItemLocation,
      'lostItemPhoto': lostItemPhoto,
      'foundItemPhoto': foundItemPhoto,
      'lostUserId': lostUserId,
      'foundUserId': foundUserId,
      'lostIncidentDate': Timestamp.fromDate(lostIncidentDate),
      'foundIncidentDate': Timestamp.fromDate(foundIncidentDate),
      'confidenceScore': confidenceScore,
      'matchReasons': matchReasons,
      'isDismissedByLost': isDismissedByLost,
      'isDismissedByFound': isDismissedByFound,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  MatchModel copyWith({
    String? id,
    String? lostItemId,
    String? foundItemId,
    String? foundItemSerialNumber,
    String? lostItemTitle,
    String? foundItemTitle,
    String? lostItemCategory,
    String? foundItemCategory,
    String? lostItemLocation,
    String? foundItemLocation,
    String? lostItemPhoto,
    String? foundItemPhoto,
    String? lostUserId,
    String? foundUserId,
    DateTime? lostIncidentDate,
    DateTime? foundIncidentDate,
    int? confidenceScore,
    List<String>? matchReasons,
    bool? isDismissedByLost,
    bool? isDismissedByFound,
    DateTime? createdAt,
  }) {
    return MatchModel(
      id: id ?? this.id,
      lostItemId: lostItemId ?? this.lostItemId,
      foundItemId: foundItemId ?? this.foundItemId,
      foundItemSerialNumber: foundItemSerialNumber ?? this.foundItemSerialNumber,
      lostItemTitle: lostItemTitle ?? this.lostItemTitle,
      foundItemTitle: foundItemTitle ?? this.foundItemTitle,
      lostItemCategory: lostItemCategory ?? this.lostItemCategory,
      foundItemCategory: foundItemCategory ?? this.foundItemCategory,
      lostItemLocation: lostItemLocation ?? this.lostItemLocation,
      foundItemLocation: foundItemLocation ?? this.foundItemLocation,
      lostItemPhoto: lostItemPhoto ?? this.lostItemPhoto,
      foundItemPhoto: foundItemPhoto ?? this.foundItemPhoto,
      lostUserId: lostUserId ?? this.lostUserId,
      foundUserId: foundUserId ?? this.foundUserId,
      lostIncidentDate: lostIncidentDate ?? this.lostIncidentDate,
      foundIncidentDate: foundIncidentDate ?? this.foundIncidentDate,
      confidenceScore: confidenceScore ?? this.confidenceScore,
      matchReasons: matchReasons ?? this.matchReasons,
      isDismissedByLost: isDismissedByLost ?? this.isDismissedByLost,
      isDismissedByFound: isDismissedByFound ?? this.isDismissedByFound,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
