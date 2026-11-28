import 'package:cloud_firestore/cloud_firestore.dart';

class MessageModel {
  final String id;
  final String chatId;
  final String senderId;
  final String senderName;
  final String text;
  final String? attachmentUrl;
  final String? relatedItemId;
  final String? relatedItemTitle;
  final bool isRead;
  final DateTime createdAt;

  const MessageModel({
    required this.id,
    required this.chatId,
    required this.senderId,
    required this.senderName,
    required this.text,
    this.attachmentUrl,
    this.relatedItemId,
    this.relatedItemTitle,
    this.isRead = false,
    required this.createdAt,
  });

  factory MessageModel.fromMap(Map<String, dynamic> map, String documentId) {
    return MessageModel(
      id: documentId,
      chatId: map['chatId'] as String? ?? '',
      senderId: map['senderId'] as String? ?? '',
      senderName: map['senderName'] as String? ?? '',
      text: map['text'] as String? ?? '',
      attachmentUrl: map['attachmentUrl'] as String?,
      relatedItemId: map['relatedItemId'] as String?,
      relatedItemTitle: map['relatedItemTitle'] as String?,
      isRead: map['isRead'] as bool? ?? false,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'chatId': chatId,
      'senderId': senderId,
      'senderName': senderName,
      'text': text,
      'attachmentUrl': attachmentUrl,
      if (relatedItemId != null) 'relatedItemId': relatedItemId,
      if (relatedItemTitle != null) 'relatedItemTitle': relatedItemTitle,
      'isRead': isRead,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}

class ChatConversationModel {
  final String id;
  final List<String> participantIds;
  final Map<String, String> participantNames;
  final String lastMessageText;
  final DateTime lastMessageTime;
  final String lastMessageSenderId;
  final String? relatedItemId;
  final String? relatedItemTitle;
  final String? relatedItemPhoto;
  final String? relatedClaimId;
  final bool isReportedForAbuse;
  final String? reportedByUserId;
  final String? reportReason;
  final DateTime? reportedAt;
  final Map<String, int> unreadCounts;
  final DateTime createdAt;

  const ChatConversationModel({
    required this.id,
    required this.participantIds,
    required this.participantNames,
    required this.lastMessageText,
    required this.lastMessageTime,
    this.lastMessageSenderId = '',
    this.relatedItemId,
    this.relatedItemTitle,
    this.relatedItemPhoto,
    this.relatedClaimId,
    this.isReportedForAbuse = false,
    this.reportedByUserId,
    this.reportReason,
    this.reportedAt,
    this.unreadCounts = const {},
    required this.createdAt,
  });

  factory ChatConversationModel.fromMap(Map<String, dynamic> map, String documentId) {
    return ChatConversationModel(
      id: documentId,
      participantIds: (map['participantIds'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      participantNames: (map['participantNames'] as Map<String, dynamic>?)?.map((k, v) => MapEntry(k, v.toString())) ?? {},
      lastMessageText: map['lastMessageText'] as String? ?? '',
      lastMessageTime: (map['lastMessageTime'] as Timestamp?)?.toDate() ?? DateTime.now(),
      lastMessageSenderId: map['lastMessageSenderId'] as String? ?? '',
      relatedItemId: map['relatedItemId'] as String?,
      relatedItemTitle: map['relatedItemTitle'] as String?,
      relatedItemPhoto: map['relatedItemPhoto'] as String?,
      relatedClaimId: map['relatedClaimId'] as String?,
      isReportedForAbuse: map['isReportedForAbuse'] as bool? ?? false,
      reportedByUserId: map['reportedByUserId'] as String?,
      reportReason: map['reportReason'] as String?,
      reportedAt: (map['reportedAt'] as Timestamp?)?.toDate(),
      unreadCounts: (map['unreadCounts'] as Map<String, dynamic>?)?.map(
            (k, v) => MapEntry(k, (v as num?)?.toInt() ?? 0),
          ) ??
          {},
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'participantIds': participantIds,
      'participantNames': participantNames,
      'lastMessageText': lastMessageText,
      'lastMessageTime': Timestamp.fromDate(lastMessageTime),
      'lastMessageSenderId': lastMessageSenderId,
      'relatedItemId': relatedItemId,
      'relatedItemTitle': relatedItemTitle,
      'relatedItemPhoto': relatedItemPhoto,
      'relatedClaimId': relatedClaimId,
      'isReportedForAbuse': isReportedForAbuse,
      'reportedByUserId': reportedByUserId,
      'reportReason': reportReason,
      'reportedAt': reportedAt != null ? Timestamp.fromDate(reportedAt!) : null,
      'unreadCounts': unreadCounts,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  /// Privacy rule enforcement:
  /// - Only the participants involved can read the chat.
  /// - Admins CANNOT read private chats UNLESS the chat has been reported for abuse.
  bool canUserAccess({required String userId, required bool isAdmin}) {
    if (participantIds.contains(userId)) {
      return true;
    }
    if (isAdmin && isReportedForAbuse) {
      return true;
    }
    return false;
  }

  /// Get the other participant's ID for a given user
  String getOtherParticipantId(String currentUserId) {
    return participantIds.firstWhere((id) => id != currentUserId, orElse: () => '');
  }

  /// Get the other participant's display name
  String getOtherParticipantName(String currentUserId) {
    final otherId = getOtherParticipantId(currentUserId);
    return participantNames[otherId] ?? 'Community Member';
  }

  /// Get unread count for a given user
  int getUnreadCount(String currentUserId) {
    return unreadCounts[currentUserId] ?? 0;
  }

  /// Deterministic canonical conversation ID for a pair of users.
  static String canonicalChatId(String userA, String userB) {
    final sorted = [userA, userB]..sort();
    return 'chat_${sorted[0]}_${sorted[1]}';
  }

  /// Merges duplicate conversations for the same pair of users into one row
  /// per person, combining unread counts and keeping the latest non-empty
  /// message preview and timestamp.
  static List<ChatConversationModel> deduplicateByPerson(
    List<ChatConversationModel> conversations,
    String currentUserId,
  ) {
    final grouped = <String, List<ChatConversationModel>>{};
    for (final c in conversations) {
      final otherId = c.getOtherParticipantId(currentUserId);
      final key = otherId.isNotEmpty ? otherId : c.id;
      grouped.putIfAbsent(key, () => []).add(c);
    }

    final merged = <ChatConversationModel>[];
    for (final entry in grouped.entries) {
      final list = entry.value;
      if (list.length == 1) {
        merged.add(list.first);
        continue;
      }

      final canonicalId = entry.key != list.first.id
          ? canonicalChatId(currentUserId, entry.key)
          : list.first.id;
      final canonical = list.firstWhere(
        (c) => c.id == canonicalId,
        orElse: () => list.first,
      );

      // Prefer the newest non-empty message preview; fall back to newest overall.
      final withText = list.where((c) => c.lastMessageText.trim().isNotEmpty).toList()
        ..sort((a, b) => b.lastMessageTime.compareTo(a.lastMessageTime));
      final byTime = [...list]
        ..sort((a, b) => b.lastMessageTime.compareTo(a.lastMessageTime));
      final latest = withText.isNotEmpty ? withText.first : byTime.first;

      final combinedUnread = <String, int>{};
      final combinedNames = <String, String>{};
      bool anyReported = false;
      String? reportedBy;
      String? reportReason;
      DateTime? reportedAt;
      DateTime earliestCreated = list.first.createdAt;

      for (final c in list) {
        for (final u in c.unreadCounts.entries) {
          combinedUnread[u.key] = (combinedUnread[u.key] ?? 0) + u.value;
        }
        for (final n in c.participantNames.entries) {
          if (n.value.trim().isNotEmpty) {
            combinedNames[n.key] = n.value;
          }
        }
        if (c.isReportedForAbuse) {
          anyReported = true;
          reportedBy ??= c.reportedByUserId;
          reportReason ??= c.reportReason;
          reportedAt ??= c.reportedAt;
        }
        if (c.createdAt.isBefore(earliestCreated)) {
          earliestCreated = c.createdAt;
        }
      }

      merged.add(ChatConversationModel(
        id: canonical.id,
        participantIds: canonical.participantIds,
        participantNames: combinedNames.isNotEmpty ? combinedNames : canonical.participantNames,
        lastMessageText: latest.lastMessageText,
        lastMessageTime: latest.lastMessageTime,
        lastMessageSenderId: latest.lastMessageSenderId,
        relatedItemId: latest.relatedItemId ?? canonical.relatedItemId,
        relatedItemTitle: latest.relatedItemTitle ?? canonical.relatedItemTitle,
        relatedItemPhoto: latest.relatedItemPhoto ?? canonical.relatedItemPhoto,
        relatedClaimId: latest.relatedClaimId ?? canonical.relatedClaimId,
        isReportedForAbuse: anyReported,
        reportedByUserId: reportedBy,
        reportReason: reportReason,
        reportedAt: reportedAt,
        unreadCounts: combinedUnread,
        createdAt: earliestCreated,
      ));
    }

    merged.sort((a, b) => b.lastMessageTime.compareTo(a.lastMessageTime));
    return merged;
  }
}
