import '../models/message_model.dart';
import '../services/firestore_service.dart';

/// Data-access repository for 1-to-1 conversations and real-time messages.
class ChatRepository {
  final FirestoreService _firestoreService;

  ChatRepository({FirestoreService? firestoreService})
      : _firestoreService = firestoreService ?? FirestoreService();

  Future<ChatConversationModel> getOrCreateConversation({
    required String currentUserId,
    required String currentUserName,
    required String otherUserId,
    required String otherUserName,
    String? itemId,
    String? itemTitle,
    String? itemPhoto,
    String? claimId,
  }) =>
      _firestoreService.getOrCreateConversation(
        currentUserId: currentUserId,
        currentUserName: currentUserName,
        otherUserId: otherUserId,
        otherUserName: otherUserName,
        itemId: itemId,
        itemTitle: itemTitle,
        itemPhoto: itemPhoto,
        claimId: claimId,
      );

  Stream<ChatConversationModel?> streamConversationById(String chatId) =>
      _firestoreService.streamConversationById(chatId);

  Stream<List<ChatConversationModel>> streamUserConversations(String userId) =>
      _firestoreService.streamUserConversations(userId);

  Stream<List<ChatConversationModel>> streamAdminReportedConversations() =>
      _firestoreService.streamAdminReportedConversations();

  Stream<List<MessageModel>> streamMessages(String chatId) =>
      _firestoreService.streamMessages(chatId);

  Future<void> sendMessage({
    required String chatId,
    required String senderId,
    required String senderName,
    required String text,
    String? attachmentUrl,
    String? relatedItemId,
    String? relatedItemTitle,
    required String recipientId,
  }) =>
      _firestoreService.sendMessage(
        chatId: chatId,
        senderId: senderId,
        senderName: senderName,
        text: text,
        attachmentUrl: attachmentUrl,
        relatedItemId: relatedItemId,
        relatedItemTitle: relatedItemTitle,
        recipientId: recipientId,
      );

  Future<void> markMessagesAsRead(String chatId, String currentUserId) =>
      _firestoreService.markMessagesAsRead(chatId, currentUserId);

  Future<void> reportConversation({
    required String chatId,
    required String reportedByUserId,
    required String reason,
  }) =>
      _firestoreService.reportChatForAbuse(
        chatId: chatId,
        reportedByUserId: reportedByUserId,
        reason: reason,
      );
}
