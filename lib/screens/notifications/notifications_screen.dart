import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/notification_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/firestore_service.dart';
import '../../services/notification_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/admin/admin_design_tokens.dart';
import '../../widgets/async_state_view.dart';
import '../claims/claim_details_screen.dart';
import '../claims/claims_to_review_screen.dart';
import '../matches/match_details_screen.dart';

class NotificationsScreen extends StatelessWidget {
  final FirestoreService? firestoreService;

  const NotificationsScreen({
    super.key,
    this.firestoreService,
  });

  FirestoreService get _service => firestoreService ?? FirestoreService();

  String _formatTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inSeconds < 60) {
      return 'Just now';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    } else if (difference.inDays < 7) {
      return '${difference.inDays}d ago';
    } else {
      return DateFormat('MMM d, y').format(dateTime);
    }
  }

  IconData _getIconForType(NotificationType type) {
    switch (type) {
      case NotificationType.match:
        return Icons.auto_awesome_rounded;
      case NotificationType.claim:
        return Icons.verified_rounded;
      case NotificationType.handover:
        return Icons.room_service_rounded;
      case NotificationType.message:
        return Icons.chat_bubble_rounded;
      case NotificationType.system:
        return Icons.notifications_active_rounded;
    }
  }

  Future<void> _handleNotificationTap(BuildContext context, NotificationModel notif) async {
    final refId = notif.referenceId;
    if (refId == null || refId.isEmpty) return;

    switch (notif.type) {
      case NotificationType.match:
        if (refId.contains('_')) {
          try {
            final match = await NotificationService().getMatchById(refId);
            if (match != null && context.mounted) {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => MatchDetailsScreen(match: match)),
              );
              return;
            }
          } catch (_) {}
        }
        if (context.mounted) {
          Navigator.of(context).pushNamed('/item-details', arguments: refId);
        }
        break;
      case NotificationType.claim:
      case NotificationType.handover:
        final currentUser = context.read<AuthProvider>().currentUser;
        if (notif.type == NotificationType.claim && currentUser != null) {
          try {
            final claim = await _service.getClaimById(refId);
            if (!context.mounted) return;
            if (claim != null && claim.finderUserId == currentUser.id) {
              final nav = Navigator.of(context);
              nav.push(MaterialPageRoute(builder: (_) => const ClaimsToReviewScreen()));
              nav.push(
                MaterialPageRoute(
                  builder: (_) => ClaimDetailsScreen(
                    claimId: claim.id,
                    initialClaim: claim,
                  ),
                ),
              );
              return;
            }
          } catch (_) {}
        }
        if (context.mounted) {
          Navigator.of(context).pushNamed('/claim-details', arguments: refId);
        }
        break;
      case NotificationType.message:
        Navigator.of(context).pushNamed('/chat', arguments: refId);
        break;
      case NotificationType.system:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = context.watch<AuthProvider>().currentUser;

    return Scaffold(
      backgroundColor: AdminTokens.canvas,
      appBar: AppBar(
        title: const Text('Notifications'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          if (currentUser != null)
            TextButton(
              onPressed: () async {
                await _service.markAllNotificationsAsRead(currentUser.id);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('All notifications marked as read')),
                  );
                }
              },
              child: const Text('Mark all read'),
            ),
        ],
      ),
      body: currentUser == null
          ? const Center(child: Text('Please sign in to view notifications'))
          : StreamBuilder<List<NotificationModel>>(
              stream: _service.streamUserNotifications(currentUser.id),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return AsyncErrorState(
                    title: 'Unable to load notifications',
                    message: friendlyErrorMessage(snapshot.error),
                    onRetry: () => Navigator.of(context).pushReplacement(
                      MaterialPageRoute(builder: (_) => const NotificationsScreen()),
                    ),
                  );
                }
                if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                final notifications = snapshot.data ?? [];

                if (notifications.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(AppSpacing.lg),
                            decoration: const BoxDecoration(
                              color: AppColors.surfaceVariant,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.notifications_none_rounded,
                              size: 48,
                              color: AppColors.inactiveGrey,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          const Text(
                            'No notifications yet',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textHeading,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          const Text(
                            'You will be notified when matches are found, claims are submitted, or you receive messages.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14,
                              color: AppColors.textSecondary,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  itemCount: notifications.length,
                  separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (context, index) {
                    final item = notifications[index];
                    final isUnread = !item.isRead;

                    return Material(
                      color: isUnread
                          ? AppColors.primarySurface.withValues(alpha: 0.45)
                          : AppColors.surfaceWhite,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                        onTap: () {
                          if (isUnread) {
                            _service.markNotificationAsRead(item.id);
                          }
                          _handleNotificationTap(context, item);
                        },
                        child: Container(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                            border: Border.all(
                              color: isUnread
                                  ? AppColors.primary.withValues(alpha: 0.3)
                                  : AppColors.borderLight,
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: isUnread ? AppColors.primary : AppColors.surfaceVariant,
                                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                                ),
                                child: Icon(
                                  _getIconForType(item.type),
                                  color: isUnread
                                      ? AppColors.surfaceWhite
                                      : AppColors.textSecondary,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.title,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight:
                                            isUnread ? FontWeight.w700 : FontWeight.w600,
                                        color: AppColors.textHeading,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      item.body,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      _formatTime(item.createdAt),
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppColors.inactiveGrey,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (isUnread)
                                Container(
                                  width: 8,
                                  height: 8,
                                  margin: const EdgeInsets.only(top: 6, left: 4),
                                  decoration: const BoxDecoration(
                                    color: AppColors.primary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
    );
  }
}
