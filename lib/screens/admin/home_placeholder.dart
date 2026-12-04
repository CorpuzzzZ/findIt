import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/claim_model.dart';
import '../../models/item_model.dart';
import '../../providers/app_navigation_provider.dart';
import '../../services/firestore_service.dart';
import '../../widgets/admin/admin_design_tokens.dart';
import '../../widgets/admin/admin_gamification.dart';
import '../../widgets/admin/admin_tactile.dart';
import '../../widgets/app_image.dart';
import '../../widgets/async_state_view.dart';
import '../../widgets/serial_badge.dart';
import '../claims/claim_details_screen.dart';
import '../items/item_details_screen.dart';
import '../post/post_item_screen.dart';

class _QueueEntry {
  final DateTime waitingSince;
  final String title;
  final String? serialNumber;
  final String? photoUrl;
  final String actorLine;
  final String chipLabel;
  final Color chipColor;
  final IconData chipIcon;
  final VoidCallback onTap;

  const _QueueEntry({
    required this.waitingSince,
    required this.title,
    this.serialNumber,
    this.photoUrl,
    required this.actorLine,
    required this.chipLabel,
    required this.chipColor,
    required this.chipIcon,
    required this.onTap,
  });
}

class AdminHomePlaceholder extends StatefulWidget {
  const AdminHomePlaceholder({super.key});

  @override
  State<AdminHomePlaceholder> createState() => _AdminHomePlaceholderState();
}

class _AdminHomePlaceholderState extends State<AdminHomePlaceholder> {
  final FirestoreService _firestoreService = FirestoreService();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<ItemModel>>(
      stream: _firestoreService.streamAdminReports(),
      builder: (context, itemsSnapshot) {
        return StreamBuilder<List<ClaimModel>>(
          stream: _firestoreService.streamClaims(),
          builder: (context, claimsSnapshot) {
            if (itemsSnapshot.hasError || claimsSnapshot.hasError) {
              return AsyncErrorState(
                title: 'Unable to load admin dashboard',
                message: friendlyErrorMessage(itemsSnapshot.error ?? claimsSnapshot.error),
                onRetry: () => setState(() {}),
              );
            }
            if ((itemsSnapshot.connectionState == ConnectionState.waiting &&
                    !itemsSnapshot.hasData) ||
                (claimsSnapshot.connectionState == ConnectionState.waiting &&
                    !claimsSnapshot.hasData)) {
              return const Center(child: CircularProgressIndicator());
            }
            final allItems = itemsSnapshot.data ?? const <ItemModel>[];
            final allClaims = claimsSnapshot.data ?? const <ClaimModel>[];

            final stats = AdminGamificationStats.compute(
              items: allItems,
              claims: allClaims,
            );

            // Build unified Action Queue sorted oldest waiting first
            final queue = <_QueueEntry>[];

            for (final item in allItems) {
              if (!item.isFound) continue;
              if (item.turnoverStatus == TurnoverStatus.requested ||
                  item.turnoverStatus == TurnoverStatus.accepted) {
                final isNeedsProof = item.turnoverStatus == TurnoverStatus.accepted;
                queue.add(
                  _QueueEntry(
                    waitingSince: item.turnoverRequestedAt ?? item.updatedAt ?? item.createdAt,
                    title: item.title,
                    serialNumber: item.serialNumber,
                    photoUrl: item.photoUrls.isNotEmpty ? item.photoUrls.first : null,
                    actorLine: 'Finder: ${item.userName ?? 'Community Finder'}',
                    chipLabel: isNeedsProof ? 'Needs Proof' : 'Turnover Request',
                    chipColor: AdminTokens.teal,
                    chipIcon: isNeedsProof
                        ? Icons.photo_camera_outlined
                        : Icons.move_to_inbox_rounded,
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ItemDetailsScreen(itemId: item.id),
                        ),
                      );
                    },
                  ),
                );
              }
            }

            for (final claim in allClaims) {
              if (claim.status == ClaimStatus.pending) {
                queue.add(
                  _QueueEntry(
                    waitingSince: claim.createdAt,
                    title: claim.itemTitle.isNotEmpty ? claim.itemTitle : 'Claimed Item',
                    serialNumber: claim.itemSerialNumber,
                    photoUrl: claim.itemPhoto,
                    actorLine: 'Claimant: ${claim.claimantName}',
                    chipLabel: 'Claim Review',
                    chipColor: AdminTokens.warning,
                    chipIcon: Icons.pending_actions_rounded,
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ClaimDetailsScreen(
                            claimId: claim.id,
                            initialClaim: claim,
                          ),
                        ),
                      );
                    },
                  ),
                );
              } else if (claim.turnoverStatus == TurnoverStatus.requested ||
                  claim.turnoverStatus == TurnoverStatus.accepted) {
                final isNeedsProof = claim.turnoverStatus == TurnoverStatus.accepted;
                queue.add(
                  _QueueEntry(
                    waitingSince: claim.turnoverRequestedAt ?? claim.updatedAt ?? claim.createdAt,
                    title: claim.itemTitle.isNotEmpty ? claim.itemTitle : 'Turnover Request',
                    serialNumber: claim.itemSerialNumber,
                    photoUrl: claim.itemPhoto,
                    actorLine: 'Claim: ${claim.claimantName}',
                    chipLabel: isNeedsProof ? 'Needs Proof' : 'Turnover Request',
                    chipColor: AdminTokens.teal,
                    chipIcon: isNeedsProof
                        ? Icons.photo_camera_outlined
                        : Icons.move_to_inbox_rounded,
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ClaimDetailsScreen(
                            claimId: claim.id,
                            initialClaim: claim,
                          ),
                        ),
                      );
                    },
                  ),
                );
              }
            }

            // Oldest waiting item first
            queue.sort((a, b) => a.waitingSince.compareTo(b.waitingSince));

            return Container(
              color: AdminTokens.canvas,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. Daily Queue Progress Ring + Streak
                    DailyQueueProgressCard(
                      stats: stats,
                      onTapBadges: () => showAdminBadgesSheet(context, stats),
                    ),
                    const SizedBox(height: 20),

                    // 2. Action Queue (leads before any statistics)
                    Row(
                      children: [
                        const Text(
                          'Action Queue',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AdminTokens.textPrimary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: queue.isEmpty
                                ? AdminTokens.successTint
                                : AdminTokens.warningTint,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${queue.length}',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: queue.isEmpty
                                  ? AdminTokens.success
                                  : AdminTokens.warning,
                            ),
                          ),
                        ),
                        const Spacer(),
                        if (queue.isNotEmpty)
                          TextButton(
                            onPressed: () =>
                                context.read<AppNavigationProvider>().setAdminTabIndex(2),
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text(
                              'View all',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AdminTokens.primary,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      queue.isEmpty
                          ? 'Nothing waiting for office action'
                          : 'Oldest waiting item first • Tap to review',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AdminTokens.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),

                    if (queue.isEmpty)
                      _buildQueueEmptyCard(context)
                    else
                      ...queue.take(6).map((entry) => _buildQueueRow(entry)),

                    if (queue.length > 6)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Center(
                          child: TextButton(
                            onPressed: () =>
                                context.read<AppNavigationProvider>().setAdminTabIndex(2),
                            child: Text(
                              'See ${queue.length - 6} more in Claims & Handovers',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AdminTokens.primary,
                              ),
                            ),
                          ),
                        ),
                      ),

                    const SizedBox(height: 20),

                    // 3. Compact Row of Stat Cards UNDER the queue
                    const Text(
                      'Office Snapshot',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AdminTokens.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _buildCompactStatCard(
                            label: 'At Office',
                            value: '${stats.officeHeldCount}',
                            color: AdminTokens.primary,
                            icon: Icons.business_center_outlined,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildCompactStatCard(
                            label: 'Pending',
                            value: '${stats.pendingCount}',
                            color: AdminTokens.warning,
                            icon: Icons.pending_actions_rounded,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildCompactStatCard(
                            label: 'Returned',
                            value: '${stats.totalReturns}',
                            color: AdminTokens.success,
                            icon: Icons.check_circle_outline_rounded,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    // 4. Office Milestones strip
                    AdminTactile(
                      onTap: () => showAdminBadgesSheet(context, stats),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AdminTokens.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AdminTokens.border),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: AdminTokens.primaryTint,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.workspace_premium_rounded,
                                color: AdminTokens.primary,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Office Milestones (${stats.earnedBadgeCount} of ${stats.badges.length} earned)',
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: AdminTokens.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  const Text(
                                    'Tap to view earned & locked badges',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: AdminTokens.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: AdminTokens.textMuted,
                            ),
                          ],
                        ),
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

  Widget _buildQueueEmptyCard(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AdminTokens.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AdminTokens.border),
      ),
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(
              color: AdminTokens.successTint,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.task_alt_rounded,
              color: AdminTokens.success,
              size: 26,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Queue Clear',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AdminTokens.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Every claim and turnover request has been handled.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: AdminTokens.textSecondary),
          ),
          const SizedBox(height: 14),
          AdminTactile(
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const PostItemScreen(
                    initialType: ItemType.found,
                    adminFoundOnly: true,
                  ),
                ),
              );
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: AdminTokens.primary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.add_box_outlined, color: Colors.white, size: 17),
                  SizedBox(width: 6),
                  Text(
                    'Post a Found Item',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQueueRow(_QueueEntry entry) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AdminTactile(
        onTap: entry.onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AdminTokens.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AdminTokens.border),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: 48,
                  height: 48,
                  color: AdminTokens.primaryTint,
                  child: entry.photoUrl != null && entry.photoUrl!.isNotEmpty
                      ? AppImage(
                          url: entry.photoUrl!,
                          fit: BoxFit.cover,
                          errorWidget: const Icon(
                            Icons.inventory_2_outlined,
                            color: AdminTokens.primary,
                            size: 22,
                          ),
                        )
                      : const Icon(
                          Icons.inventory_2_outlined,
                          color: AdminTokens.primary,
                          size: 22,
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
                            entry.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AdminTokens.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        AdminStatusChip(
                          label: entry.chipLabel,
                          color: entry.chipColor,
                          icon: entry.chipIcon,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            entry.actorLine,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AdminTokens.textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        AdminWaitingBadge(since: entry.waitingSince),
                      ],
                    ),
                    if (entry.serialNumber != null &&
                        entry.serialNumber!.trim().isNotEmpty) ...[
                      const SizedBox(height: 5),
                      SerialBadge(serialNumber: entry.serialNumber, compact: true),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCompactStatCard({
    required String label,
    required String value,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: AdminTokens.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AdminTokens.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AdminTokens.textPrimary,
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AdminTokens.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
