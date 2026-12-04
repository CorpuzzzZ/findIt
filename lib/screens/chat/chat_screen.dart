import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:image_picker/image_picker.dart';
import '../../models/message_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/firestore_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/admin/admin_design_tokens.dart';
import '../../widgets/async_state_view.dart';
import '../items/item_details_screen.dart';
import '../claims/claim_details_screen.dart';
import '../../widgets/app_image.dart';

class ChatScreen extends StatefulWidget {
  final String chatId;
  final ChatConversationModel? initialConversation;
  final String? contextItemId;
  final String? contextItemTitle;

  const ChatScreen({
    super.key,
    required this.chatId,
    this.initialConversation,
    this.contextItemId,
    this.contextItemTitle,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final StorageService _storageService = StorageService();
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  XFile? _selectedAttachment;
  Uint8List? _selectedAttachmentBytes;
  bool _isSending = false;
  String _uploadProgressText = '';
  int _previousMessageCount = 0;

  @override
  void initState() {
    super.initState();
    _markRead();
  }

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _markRead() {
    final user = context.read<AuthProvider>().currentUser;
    if (user != null) {
      _firestoreService.markMessagesAsRead(widget.chatId, user.id);
    }
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent + 80,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _pickAttachment() async {
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1600,
      );
      if (picked != null) {
        final bytes = await picked.readAsBytes();
        setState(() {
          _selectedAttachment = picked;
          _selectedAttachmentBytes = bytes;
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyErrorMessage(e, fallback: 'Unable to select image. Please try again.'))),
      );
    }
  }

  void _clearAttachment() {
    setState(() {
      _selectedAttachment = null;
      _selectedAttachmentBytes = null;
    });
  }

  Future<void> _handleSend(ChatConversationModel conversation) async {
    final text = _textController.text.trim();
    if (text.isEmpty && _selectedAttachment == null) return;

    final user = context.read<AuthProvider>().currentUser;
    if (user == null) return;

    final recipientId = conversation.getOtherParticipantId(user.id);

    setState(() {
      _isSending = true;
      _uploadProgressText = _selectedAttachment != null ? 'Uploading photo...' : 'Sending...';
    });

    try {
      String? attachmentUrl;
      if (_selectedAttachment != null) {
        attachmentUrl = await _storageService.uploadChatAttachment(
          file: _selectedAttachment!,
          chatId: widget.chatId,
          senderId: user.id,
        );
      }

      await _firestoreService.sendMessage(
        chatId: widget.chatId,
        senderId: user.id,
        senderName: user.fullName,
        text: text,
        attachmentUrl: attachmentUrl,
        relatedItemId: widget.contextItemId,
        relatedItemTitle: widget.contextItemTitle,
        recipientId: recipientId,
      );

      _textController.clear();
      _clearAttachment();

      // Delay to let Firestore push and scroll
      Future.delayed(const Duration(milliseconds: 150), _scrollToBottom);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyErrorMessage(e, fallback: 'Unable to send message. Please try again.'))),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
          _uploadProgressText = '';
        });
      }
    }
  }

  Future<void> _handleReportChat(ChatConversationModel conversation) async {
    final user = context.read<AuthProvider>().currentUser;
    if (user == null) return;

    final reasonController = TextEditingController();
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Report Conversation', style: TextStyle(fontWeight: FontWeight.w700)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Reporting this chat allows Lost & Found administrators to review the messages for harassment, fraud, or violations of community guidelines.',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.4),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: reasonController,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: 'Describe the violation or concern...',
                  filled: true,
                  fillColor: AppColors.surfaceVariant,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: AppColors.borderLight),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
              onPressed: () {
                if (reasonController.text.trim().isEmpty) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(content: Text('Please provide a reason for the report.')),
                  );
                  return;
                }
                Navigator.of(ctx).pop(true);
              },
              child: const Text('Submit Report', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );

      if (confirmed == true && reasonController.text.trim().isNotEmpty) {
        try {
          await _firestoreService.reportChatForAbuse(
            chatId: widget.chatId,
            reportedByUserId: user.id,
            reason: reasonController.text.trim(),
          );
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Report submitted. Admin moderators will review this conversation.'),
              backgroundColor: AppColors.primary,
            ),
          );
        } catch (e) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(friendlyErrorMessage(e, fallback: 'Unable to submit report. Please try again.'))),
          );
        }
      }
    } finally {
      reasonController.dispose();
    }
  }

  void _showImageModal(String imageUrl) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(12),
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            InteractiveViewer(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: AppImage(
                  url: imageUrl,
                  fit: BoxFit.contain,
                ),
              ),
            ),
            IconButton(
              icon: const CircleAvatar(
                backgroundColor: Colors.black54,
                child: Icon(Icons.close, color: Colors.white, size: 20),
              ),
              onPressed: () => Navigator.of(ctx).pop(),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = context.watch<AuthProvider>().currentUser;

    if (currentUser == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Chat')),
        body: const Center(child: Text('Please log in to participate in chat.')),
      );
    }

    return StreamBuilder<ChatConversationModel?>(
      stream: _firestoreService.streamConversationById(widget.chatId),
      initialData: widget.initialConversation,
      builder: (context, conversationSnapshot) {
        if (conversationSnapshot.hasError) {
          return Scaffold(
            appBar: AppBar(title: const Text('Chat')),
            body: AsyncErrorState(
              title: 'Unable to load conversation',
              message: friendlyErrorMessage(conversationSnapshot.error),
              onRetry: () => setState(() {}),
            ),
          );
        }
        final conversation = conversationSnapshot.data;

        if (conversationSnapshot.connectionState == ConnectionState.waiting && conversation == null) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (conversation == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Conversation')),
            body: const Center(child: Text('Conversation not found or has been removed.')),
          );
        }

        // Strict Privacy Authorization:
        // Admins CANNOT read private chats unless reported for abuse.
        final isAdmin = currentUser.role == UserRole.admin;
        final hasAccess = conversation.canUserAccess(userId: currentUser.id, isAdmin: isAdmin);

        if (!hasAccess) {
          return Scaffold(
            backgroundColor: AdminTokens.canvas,
            appBar: AppBar(
              title: const Text('Private Conversation'),
            ),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceWhite,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.lock_rounded, size: 60, color: AppColors.primary),
                      SizedBox(height: AppSpacing.md),
                      Text(
                        'End-to-End Private Chat',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textHeading),
                      ),
                      SizedBox(height: AppSpacing.sm),
                      Text(
                        'This chat is strictly private between the finder and the claimant. In accordance with privacy rules, administrators cannot inspect private chats unless flagged for abuse.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.4),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }

        final otherParticipantName = conversation.getOtherParticipantName(currentUser.id);
        final otherParticipantInitials = otherParticipantName.isNotEmpty
            ? otherParticipantName.substring(0, 1).toUpperCase()
            : 'U';

        return Scaffold(
          backgroundColor: AdminTokens.canvas,
          appBar: AppBar(
            titleSpacing: 0,
            title: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: AppColors.primary,
                  child: Text(
                    otherParticipantInitials,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        otherParticipantName,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (conversation.relatedItemTitle != null && conversation.relatedItemTitle!.isNotEmpty)
                        Text(
                          'Re: ${conversation.relatedItemTitle}',
                          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert_rounded),
                onSelected: (value) {
                  if (value == 'report') {
                    _handleReportChat(conversation);
                  } else if (value == 'item' && conversation.relatedItemId != null) {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ItemDetailsScreen(itemId: conversation.relatedItemId!),
                      ),
                    );
                  } else if (value == 'claim' && conversation.relatedClaimId != null) {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ClaimDetailsScreen(claimId: conversation.relatedClaimId!),
                      ),
                    );
                  }
                },
                itemBuilder: (ctx) => [
                  if (conversation.relatedItemId != null)
                    const PopupMenuItem(
                      value: 'item',
                      child: Row(
                        children: [
                          Icon(Icons.inventory_2_outlined, size: 18, color: AppColors.primary),
                          SizedBox(width: 8),
                          Text('View Related Item'),
                        ],
                      ),
                    ),
                  if (conversation.relatedClaimId != null)
                    const PopupMenuItem(
                      value: 'claim',
                      child: Row(
                        children: [
                          Icon(Icons.verified_outlined, size: 18, color: AppColors.success),
                          SizedBox(width: 8),
                          Text('View Claim Details'),
                        ],
                      ),
                    ),
                  PopupMenuItem(
                    value: 'report',
                    child: Row(
                      children: [
                        Icon(
                          Icons.flag_outlined,
                          size: 18,
                          color: conversation.isReportedForAbuse ? AppColors.warning : AppColors.danger,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          conversation.isReportedForAbuse ? 'Reported (Under Review)' : 'Report for Abuse',
                          style: TextStyle(
                            color: conversation.isReportedForAbuse ? AppColors.warning : AppColors.danger,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          body: Column(
            children: [
              // Mandatory Policy Banner: Chat does NOT replace claim verification
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.primarySurface,
                  border: Border(
                    bottom: BorderSide(color: AppColors.primary.withValues(alpha: 0.15)),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.shield_outlined, size: 16, color: AppColors.primary),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Chat does not replace claim verification. Submit and verify claims via the official flow before handover.',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                          height: 1.3,
                        ),
                      ),
                    ),
                    if (conversation.relatedItemId != null)
                      TextButton(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ItemDetailsScreen(itemId: conversation.relatedItemId!),
                            ),
                          );
                        },
                        child: const Text('Claim flow', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                      ),
                  ],
                ),
              ),

              // Reported indicator banner if flagged
              if (conversation.isReportedForAbuse)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  color: AppColors.warning.withValues(alpha: 0.12),
                  child: Row(
                    children: [
                      const Icon(Icons.warning_amber_rounded, size: 15, color: AppColors.warning),
                      const SizedBox(width: 6),
                      const Expanded(
                        child: Text(
                          'This conversation has been reported for review by administrators.',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.warning),
                        ),
                      ),
                    ],
                  ),
                ),

              // Messages Stream
              Expanded(
                child: StreamBuilder<List<MessageModel>>(
                  stream: _firestoreService.streamMessages(widget.chatId),
                  builder: (context, msgSnapshot) {
                    if (msgSnapshot.connectionState == ConnectionState.waiting && !msgSnapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    final messages = msgSnapshot.data ?? [];

                    if (messages.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.xl),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(18),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceWhite,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: AppColors.borderLight),
                                ),
                                child: const Icon(
                                  Icons.chat_bubble_outline_rounded,
                                  size: 44,
                                  color: AppColors.inactiveGrey,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.md),
                              const Text(
                                'No messages yet',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textHeading,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Say hello to $otherParticipantName and coordinate your questions or handover.',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textSecondary,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    // Schedule scroll to bottom only on new messages or initial load
                    if (messages.length > _previousMessageCount) {
                      _previousMessageCount = messages.length;
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (_scrollController.hasClients) {
                          _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
                        }
                        _markRead();
                      });
                    } else if (messages.length < _previousMessageCount) {
                      _previousMessageCount = messages.length;
                    }

                    final timeFormat = DateFormat('h:mm a');

                    return ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.md),
                      itemCount: messages.length,
                      itemBuilder: (context, index) {
                        final msg = messages[index];
                        final isMe = msg.senderId == currentUser.id;

                        return Align(
                          alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            constraints: BoxConstraints(
                              maxWidth: MediaQuery.of(context).size.width * 0.76,
                            ),
                            decoration: BoxDecoration(
                              color: isMe ? AppColors.primary : AppColors.surfaceWhite,
                              borderRadius: BorderRadius.only(
                                topLeft: const Radius.circular(16),
                                topRight: const Radius.circular(16),
                                bottomLeft: isMe ? const Radius.circular(16) : const Radius.circular(3),
                                bottomRight: isMe ? const Radius.circular(3) : const Radius.circular(16),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.04),
                                  blurRadius: 4,
                                  offset: const Offset(0, 1),
                                ),
                              ],
                              border: isMe ? null : Border.all(color: AppColors.borderLight),
                            ),
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                              children: [
                                if (msg.relatedItemTitle != null && msg.relatedItemTitle!.isNotEmpty) ...[
                                  Container(
                                    margin: const EdgeInsets.only(bottom: 6),
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: isMe
                                          ? Colors.white.withValues(alpha: 0.18)
                                          : AppColors.primarySurface,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      'Re: ${msg.relatedItemTitle}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: isMe ? Colors.white : AppColors.primaryDark,
                                      ),
                                    ),
                                  ),
                                ],
                                // Photo attachment if present
                                if (msg.attachmentUrl != null && msg.attachmentUrl!.isNotEmpty) ...[
                                  GestureDetector(
                                    onTap: () => _showImageModal(msg.attachmentUrl!),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(10),
                                      child: Container(
                                        height: 180,
                                        width: double.infinity,
                                        color: isMe ? Colors.white12 : AppColors.surfaceVariant,
                                        child: AppImage(
                                          url: msg.attachmentUrl!,
                                          fit: BoxFit.cover,
                                          errorWidget: const Center(
                                            child: Icon(Icons.broken_image_rounded, color: AppColors.inactiveGrey),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (msg.text.isNotEmpty) const SizedBox(height: 8),
                                ],

                                // Message text
                                if (msg.text.isNotEmpty)
                                  Text(
                                    msg.text,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: isMe ? Colors.white : AppColors.textHeading,
                                      height: 1.35,
                                    ),
                                  ),

                                const SizedBox(height: 4),

                                // Timestamp + Read checkmark
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      timeFormat.format(msg.createdAt),
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: isMe ? Colors.white70 : AppColors.inactiveGrey,
                                      ),
                                    ),
                                    if (isMe) ...[
                                      const SizedBox(width: 4),
                                      Icon(
                                        msg.isRead ? Icons.done_all_rounded : Icons.done_rounded,
                                        size: 13,
                                        color: msg.isRead ? Colors.lightBlueAccent : Colors.white70,
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),

              // Uploading indicator
              if (_isSending && _uploadProgressText.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  color: AppColors.surfaceWhite,
                  child: Row(
                    children: [
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        _uploadProgressText,
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),

              // Selected attachment preview above input
              if (_selectedAttachmentBytes != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  color: AppColors.surfaceWhite,
                  child: Row(
                    children: [
                      Stack(
                        alignment: Alignment.topRight,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.memory(
                              _selectedAttachmentBytes!,
                              width: 60,
                              height: 60,
                              fit: BoxFit.cover,
                            ),
                          ),
                          GestureDetector(
                            onTap: _clearAttachment,
                            child: const CircleAvatar(
                              radius: 10,
                              backgroundColor: Colors.black87,
                              child: Icon(Icons.close, size: 12, color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'Photo attached. Ready to send.',
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ),
                    ],
                  ),
                ),

              // Bottom Input Bar
              SafeArea(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceWhite,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        offset: const Offset(0, -1),
                        blurRadius: 4,
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      // Photo attachment button on the left of input box
                      IconButton(
                        onPressed: _isSending ? null : _pickAttachment,
                        icon: const Icon(Icons.photo_camera_back_outlined, color: AppColors.primary, size: 24),
                        tooltip: 'Attach photo',
                      ),
                      Expanded(
                        child: TextField(
                          controller: _textController,
                          textCapitalization: TextCapitalization.sentences,
                          minLines: 1,
                          maxLines: 4,
                          decoration: InputDecoration(
                            hintText: 'Type a message...',
                            hintStyle: const TextStyle(fontSize: 14, color: AppColors.inactiveGrey),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            fillColor: AppColors.background,
                            filled: true,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: BorderSide(color: AppColors.borderLight),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: BorderSide(color: AppColors.borderLight),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: const BorderSide(color: AppColors.primary),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      // Send Button
                      IconButton(
                        onPressed: _isSending ? null : () => _handleSend(conversation),
                        icon: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: const BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.send_rounded, color: Colors.white, size: 18),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
