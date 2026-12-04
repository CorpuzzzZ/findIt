import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/message_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/firestore_service.dart';
import '../../widgets/admin/admin_design_tokens.dart';
import '../../widgets/admin/admin_tactile.dart';
import '../../widgets/async_state_view.dart';
import '../chat/chat_screen.dart';

class AdminMessagesScreen extends StatefulWidget {
  const AdminMessagesScreen({super.key});

  @override
  State<AdminMessagesScreen> createState() => _AdminMessagesScreenState();
}

class _AdminMessagesScreenState extends State<AdminMessagesScreen>
    with SingleTickerProviderStateMixin {
  final FirestoreService _firestoreService = FirestoreService();
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  String _formatMessageTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inMinutes < 1) {
      return 'Just now';
    } else if (difference.inHours < 1) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inDays < 1 && now.day == dateTime.day) {
      return DateFormat('h:mm a').format(dateTime);
    } else {
      return DateFormat('MMM d, yyyy').format(dateTime);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;

    if (user == null) {
      return const Center(child: Text('Please log in as admin to view messages.'));
    }

    return Container(
      color: AdminTokens.canvas,
      child: Column(
        children: [
          Container(
            color: AdminTokens.surface,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: TabBar(
              controller: _tabController,
              labelColor: AdminTokens.primary,
              unselectedLabelColor: AdminTokens.textMuted,
              indicatorColor: AdminTokens.primary,
              indicatorSize: TabBarIndicatorSize.label,
              dividerColor: AdminTokens.border,
              labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              tabs: const [
                Tab(text: 'Reported Chats'),
                Tab(text: 'Office Direct Messages'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildReportedChatsView(),
                _buildDirectOfficeChatsView(user.id),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReportedChatsView() {
    return StreamBuilder<List<ChatConversationModel>>(
      stream: _firestoreService.streamAdminReportedConversations(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return AsyncErrorState(
            title: 'Unable to load reported chats',
            message: friendlyErrorMessage(snapshot.error),
            onRetry: () => setState(() {}),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final reportedChats = snapshot.data ?? [];

        if (reportedChats.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: const BoxDecoration(
                      color: AdminTokens.successTint,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.verified_user_outlined,
                      size: 36,
                      color: AdminTokens.success,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'No reported chats',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AdminTokens.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Community conversations stay private unless flagged for abuse review.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AdminTokens.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: reportedChats.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final chat = reportedChats[index];
            final pNames = chat.participantNames.values.join(' ↔ ');

            return AdminTactile(
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ChatScreen(
                      chatId: chat.id,
                      initialConversation: chat,
                    ),
                  ),
                );
              },
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AdminTokens.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AdminTokens.warning.withValues(alpha: 0.4)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const AdminStatusChip(
                          label: 'Flagged for Abuse',
                          color: AdminTokens.warning,
                          icon: Icons.flag_rounded,
                        ),
                        const Spacer(),
                        Text(
                          _formatMessageTime(chat.reportedAt ?? chat.lastMessageTime),
                          style: const TextStyle(fontSize: 11.5, color: AdminTokens.textMuted),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      pNames.isNotEmpty ? pNames : 'Reported Conversation',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: AdminTokens.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Reason: ${chat.reportReason ?? 'Unspecified'}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AdminTokens.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (chat.lastMessageText.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Last message: ${chat.lastMessageText}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AdminTokens.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildDirectOfficeChatsView(String adminId) {
    return StreamBuilder<List<ChatConversationModel>>(
      stream: _firestoreService.streamUserConversations(adminId),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return AsyncErrorState(
            title: 'Unable to load reported chats',
            message: friendlyErrorMessage(snapshot.error),
            onRetry: () => setState(() {}),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final directChats = snapshot.data ?? [];

        if (directChats.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: const BoxDecoration(
                      color: AdminTokens.primaryTint,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.support_agent_rounded,
                      size: 36,
                      color: AdminTokens.primary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'No direct office inquiries',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AdminTokens.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Messages with students regarding claims or office handovers appear here.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AdminTokens.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: directChats.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final chat = directChats[index];
            final otherName = chat.getOtherParticipantName(adminId);
            final unread = chat.getUnreadCount(adminId);
            final hasUnread = unread > 0;

            return AdminTactile(
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ChatScreen(
                      chatId: chat.id,
                      initialConversation: chat,
                    ),
                  ),
                );
              },
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AdminTokens.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: hasUnread
                        ? AdminTokens.primary.withValues(alpha: 0.35)
                        : AdminTokens.border,
                  ),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor:
                          hasUnread ? AdminTokens.primary : AdminTokens.surfaceSubtle,
                      child: Text(
                        otherName.isNotEmpty ? otherName[0].toUpperCase() : 'U',
                        style: TextStyle(
                          color: hasUnread ? Colors.white : AdminTokens.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  otherName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: hasUnread ? FontWeight.w800 : FontWeight.w700,
                                    fontSize: 14,
                                    color: AdminTokens.textPrimary,
                                  ),
                                ),
                              ),
                              Text(
                                _formatMessageTime(chat.lastMessageTime),
                                style: TextStyle(
                                  fontSize: 11,
                                  color: hasUnread
                                      ? AdminTokens.primary
                                      : AdminTokens.textMuted,
                                  fontWeight: hasUnread ? FontWeight.w700 : FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  chat.lastMessageText.isNotEmpty
                                      ? chat.lastMessageText
                                      : 'No messages yet',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: hasUnread
                                        ? AdminTokens.textPrimary
                                        : AdminTokens.textSecondary,
                                    fontWeight:
                                        hasUnread ? FontWeight.w600 : FontWeight.w400,
                                  ),
                                ),
                              ),
                              if (hasUnread) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AdminTokens.primary,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    '$unread',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
