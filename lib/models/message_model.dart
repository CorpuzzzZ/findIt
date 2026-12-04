import 'package:cloud_firestore/cloud_firestore.dart';
export 'conversation_model.dart';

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

  factory MessageModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return MessageModel.fromMap(doc.data() ?? const {}, doc.id);
  }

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
