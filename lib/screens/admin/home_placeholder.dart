import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../models/item_model.dart';
import '../../models/claim_model.dart';
import '../../models/user_model.dart';
import '../../models/message_model.dart';
import '../../models/audit_log_model.dart';
import '../../providers/app_navigation_provider.dart';
import '../../services/firestore_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../items/item_details_screen.dart';
import '../post/post_item_screen.dart';
import 'admin_audit_log_screen.dart';
import 'admin_users_screen.dart';

class AdminHomePlaceholder extends StatefulWidget {
  const AdminHomePlaceholder({super.key});

  @override
  State<AdminHomePlaceholder> createState() => _AdminHomePlaceholderState();
}

class _AdminHomePlaceholderState extends State<AdminHomePlaceholder> {
  final FirestoreService _firestoreService = FirestoreService();

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('MMM dd, yyyy • h:mm a');

    return StreamBuilder<List<ItemModel>>(
      stream: _firestoreService.streamAdminReports(),
      builder: (context, itemsSnapshot) {
        final allItems = itemsSnapshot.data ?? [];
        final reportedItemsCount = allItems.length;
        final returnsCompletedCount = allItems.where((i) => i.status == ItemStatus.returned).length;
        final flaggedItems = allItems.where((i) => i.isFlagged || i.status == ItemStatus.flagged).toList();

        return SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Office Admin Badge Header
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.primarySurface,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.admin_panel_settings_rounded, color: AppColors.primary, size: 22),
                    const SizedBox(width: AppSpacing.sm),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Office Admin Control Center (UC-12)',
                            style: TextStyle(
                              color: AppColors.primaryDark,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            'Real-time campus lost & found oversight & custody logs',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.history_rounded, color: AppColors.primary, size: 22),
                      tooltip: 'View Audit Log',
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const AdminAuditLogScreen()),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Admin Action: Post a Found Item (found only, held by office from start)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const PostItemScreen(
                          initialType: ItemType.found,
                          adminFoundOnly: true,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.add_box_outlined, size: 20),
                  label: const Text(
                    'Post a Found Item',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Live Dashboard Overview Title
              const Text(
                'System Dashboard',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textHeading,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),

              // Row 1: Reported Items & Returns Completed
              Row(
                children: [
                  Expanded(
                    child: _buildMetricCard(
                      title: 'Reported Items',
                      count: '$reportedItemsCount',
                      subtitle: 'Active community posts',
                      color: AppColors.primary,
                      icon: Icons.inventory_2_outlined,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _buildMetricCard(
                      title: 'Returns Completed',
                      count: '$returnsCompletedCount',
                      subtitle: 'Successful handovers',
                      color: AppColors.success,
                      icon: Icons.check_circle_outline_rounded,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),

              // Row 2: Open Claims & Active Users (Streams)
              Row(
                children: [
                  Expanded(
                    child: StreamBuilder<List<ClaimModel>>(
                      stream: _firestoreService.streamClaims(),
                      builder: (context, claimsSnap) {
                        final claims = claimsSnap.data ?? [];
                        final pendingItemTurnovers = allItems
                            .where((i) => i.isFound && i.turnoverStatus == TurnoverStatus.requested)
                            .length;
                        final openClaims = claims
                                .where((c) =>
                                    c.status == ClaimStatus.pending ||
                                    c.turnoverStatus == TurnoverStatus.requested)
                                .length +
                            pendingItemTurnovers;

                        return _buildMetricCard(
                          title: 'Pending Review',
                          count: '$openClaims',
                          subtitle: '${claims.length} claims • $pendingItemTurnovers turnover req.',
                          color: AppColors.warning,
                          icon: Icons.pending_actions_rounded,
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: StreamBuilder<List<UserModel>>(
                      stream: _firestoreService.streamAllUsers(),
                      builder: (context, usersSnap) {
                        final users = usersSnap.data ?? [];
                        final activeUsers = users.where((u) => u.isActive).length;

                        return _buildMetricCard(
                          title: 'Active Users',
                          count: '$activeUsers',
                          subtitle: '${users.length} registered accounts',
                          color: const Color(0xFF1098AD),
                          icon: Icons.people_outline_rounded,
                        );
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),

              // Row 3: Flagged Posts & Reported Chats
              Row(
                children: [
                  Expanded(
                    child: _buildMetricCard(
                      title: 'Flagged Posts',
                      count: '${flaggedItems.length}',
                      subtitle: flaggedItems.isNotEmpty ? 'Needs review' : 'Queue clear',
                      color: flaggedItems.isNotEmpty ? AppColors.danger : AppColors.success,
                      icon: Icons.flag_outlined,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: StreamBuilder<List<ChatConversationModel>>(
                      stream: _firestoreService.streamAdminReportedConversations(),
                      builder: (context, chatSnap) {
                        final reportedChatsCount = chatSnap.data?.length ?? 0;

                        return _buildMetricCard(
                          title: 'Reported Chats',
                          count: '$reportedChatsCount',
                          subtitle: reportedChatsCount > 0 ? 'Abuse reports' : 'No abuse flags',
                          color: reportedChatsCount > 0 ? AppColors.danger : AppColors.success,
                          icon: Icons.shield_outlined,
                        );
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),

              // Quick Actions Row
              const Text(
                'Quick Navigation',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textHeading,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: [
                  Expanded(
                    child: _buildActionTile(
                      icon: Icons.assignment_outlined,
                      label: 'Reports',
                      color: AppColors.primary,
                      onTap: () => context.read<AppNavigationProvider>().setAdminTabIndex(1),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: _buildActionTile(
                      icon: Icons.verified_outlined,
                      label: 'Claims',
                      color: AppColors.warning,
                      onTap: () => context.read<AppNavigationProvider>().setAdminTabIndex(2),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: _buildActionTile(
                      icon: Icons.people_outline_rounded,
                      label: 'Users',
                      color: const Color(0xFF1098AD),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const AdminUsersPage()),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: _buildActionTile(
                      icon: Icons.history_rounded,
                      label: 'Audit Log',
                      color: AppColors.success,
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const AdminAuditLogScreen()),
                        );
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),

              // Recent Audit Activity Section
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Recent Admin Activity',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textHeading,
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const AdminAuditLogScreen()),
                      );
                    },
                    child: const Text('View All', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),

              StreamBuilder<List<AuditLogModel>>(
                stream: _firestoreService.streamAuditLogs(limit: 5),
                builder: (context, auditSnap) {
                  final logs = auditSnap.data ?? [];

                  if (logs.isEmpty) {
                    return Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceWhite,
                        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: const Column(
                        children: [
                          Icon(Icons.history_toggle_off_rounded, size: 28, color: AppColors.inactiveGrey),
                          SizedBox(height: 6),
                          Text(
                            'No admin actions recorded yet.',
                            style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    );
                  }

                  return Column(
                    children: logs.map((log) {
                      return Card(
                        margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                        elevation: 0,
                        color: AppColors.surfaceWhite,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                          side: BorderSide(color: AppColors.borderLight),
                        ),
                        child: ListTile(
                          dense: true,
                          leading: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.1),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.shield_outlined, size: 16, color: AppColors.primary),
                          ),
                          title: Text(
                            log.action.displayName,
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                          ),
                          subtitle: Text(
                            '${log.adminName} on ${log.targetName} • ${dateFormat.format(log.createdAt)}',
                            style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
              const SizedBox(height: AppSpacing.lg),

              // Moderation Queue Section
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Moderation Review Queue',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textHeading,
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      context.read<AppNavigationProvider>().setAdminTabIndex(1);
                    },
                    child: const Text('View All', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),

              if (flaggedItems.isNotEmpty)
                Column(
                  children: flaggedItems.take(3).map((item) {
                    return Card(
                      elevation: 0,
                      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                        side: const BorderSide(color: AppColors.danger),
                      ),
                      child: ListTile(
                        leading: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.danger.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.flag_rounded, color: AppColors.danger, size: 20),
                        ),
                        title: Text(item.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                        subtitle: Text(
                          'Flag: ${item.flagReason ?? 'Policy violation'}',
                          style: const TextStyle(color: AppColors.danger, fontSize: 12),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.inactiveGrey),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ItemDetailsScreen(itemId: item.id, initialItem: item),
                            ),
                          );
                        },
                      ),
                    );
                  }).toList(),
                )
              else
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceWhite,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: const Column(
                    children: [
                      Icon(Icons.check_circle_outline_rounded, size: 36, color: AppColors.success),
                      SizedBox(height: AppSpacing.sm),
                      Text(
                        'Moderation Queue Clear',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textHeading),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'All community lost and found reports are reviewed and in good standing.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String count,
    required String subtitle,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(icon, color: color, size: 18),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            count,
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: color),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 10, color: AppColors.inactiveGrey),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildActionTile({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        decoration: BoxDecoration(
          color: AppColors.surfaceWhite,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(color: AppColors.borderLight),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.textHeading,
              ),
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
