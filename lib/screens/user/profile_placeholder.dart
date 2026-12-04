import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/claim_model.dart';
import '../../models/item_model.dart';
import '../../providers/auth_provider.dart';
import '../../repositories/app_config_repository.dart';
import '../../services/firestore_service.dart';
import '../../services/gamification_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/admin/admin_design_tokens.dart';
import '../../widgets/async_state_view.dart';
import '../../widgets/user/user_gamification.dart';
import '../claims/claims_to_review_screen.dart';
import '../claims/my_claims_screen.dart';
import 'my_posts_screen.dart';

class UserProfilePlaceholder extends StatefulWidget {
  const UserProfilePlaceholder({super.key});

  @override
  State<UserProfilePlaceholder> createState() => _UserProfilePlaceholderState();
}

class _UserProfilePlaceholderState extends State<UserProfilePlaceholder> {
  String? _syncedUserId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final user = context.read<AuthProvider>().currentUser;
    if (user != null && const AppConfigRepository().isFirebaseReady && _syncedUserId != user.id) {
      _syncedUserId = user.id;
      GamificationService().syncUserFinderGamification(user.id).catchError((_) {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final user = authProvider.currentUser;

    return Container(
      color: AdminTokens.canvas,
      child: SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Profile Card
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColors.surfaceWhite,
              borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: AppColors.primary,
                  child: Text(
                    user?.initials.isNotEmpty == true ? user!.initials : 'U',
                    style: const TextStyle(color: AppColors.surfaceWhite, fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user?.fullName.isNotEmpty == true ? user!.fullName : 'Community Member',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textHeading),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        user?.email.isNotEmpty == true ? user!.email : '',
                        style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                      ),
                      if (user?.schoolOrCommunityId != null && user!.schoolOrCommunityId!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.primarySurface,
                            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                          ),
                          child: Text(
                            'ID: ${user.schoolOrCommunityId}',
                            style: const TextStyle(fontSize: 11, color: AppColors.primary, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          if (user != null && const AppConfigRepository().isFirebaseReady) ...[
            StreamBuilder<List<ItemModel>>(
              stream: FirestoreService().streamUserOwnItems(user.id),
              builder: (context, itemsSnap) {
                return StreamBuilder<List<ClaimModel>>(
                  stream: FirestoreService().streamClaims(finderUserId: user.id),
                  builder: (context, claimsSnap) {
                    if (itemsSnap.hasError || claimsSnap.hasError) {
                      return AsyncErrorState(
                        title: 'Unable to load finder stats',
                        message: friendlyErrorMessage(itemsSnap.error ?? claimsSnap.error),
                        onRetry: () => setState(() {}),
                      );
                    }
                    final stats = UserFinderStats.compute(
                      ownItems: itemsSnap.data ?? const [],
                      reviewClaims: claimsSnap.data ?? const [],
                      persistedReunionsHelped: user.reunionsHelped,
                      persistedBadges: user.earnedBadges,
                    );
                    return Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AdminTokens.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AdminTokens.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: AdminTokens.successTint,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                  Icons.handshake_rounded,
                                  color: AdminTokens.success,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${stats.reunionsHelped} Reunion${stats.reunionsHelped == 1 ? '' : 's'} Helped',
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        color: AdminTokens.textPrimary,
                                      ),
                                    ),
                                    const Text(
                                      'Community recognition for returning found items',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: AdminTokens.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AdminTokens.primaryTint,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '${stats.earnedCount}/${stats.badges.length} badges',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: AdminTokens.primary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          FinderBadgesGrid(badges: stats.badges),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
            const SizedBox(height: AppSpacing.lg),
          ],

          // Menu Options
          Material(
            color: AppColors.surfaceWhite,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
              side: const BorderSide(color: AppColors.borderLight),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.primarySurface,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    ),
                    child: const Icon(Icons.inventory_2_outlined, color: AppColors.primary, size: 20),
                  ),
                  title: const Text('My Posts', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                  subtitle: const Text('Manage your lost and found reports', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.inactiveGrey),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const MyPostsScreen()),
                    );
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1098AD).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    ),
                    child: const Icon(Icons.assignment_turned_in_outlined, color: Color(0xFF1098AD), size: 20),
                  ),
                  title: const Text('My Claims', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                  subtitle: const Text('Track ownership claims & handover status', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.inactiveGrey),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const MyClaimsScreen()),
                    );
                  },
                ),
                const Divider(height: 1),
                if (user != null && const AppConfigRepository().isFirebaseReady)
                  StreamBuilder<List<ClaimModel>>(
                    stream: FirestoreService().streamClaims(finderUserId: user.id),
                    builder: (context, snapshot) {
                      final pendingCount = (snapshot.data ?? const [])
                          .where((c) =>
                              (c.status == ClaimStatus.pending &&
                                  c.returnedAt == null &&
                                  !c.isHoldingOffice) ||
                              c.isAwaitingFinderDecision)
                          .length;
                      return _buildClaimsToReviewTile(context, pendingCount);
                    },
                  )
                else
                  _buildClaimsToReviewTile(context, 0),
                const Divider(height: 1),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceVariant,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    ),
                    child: const Icon(Icons.notifications_none_rounded, color: AppColors.textHeading, size: 20),
                  ),
                  title: const Text('Notifications', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                  subtitle: const Text('View system matches and updates', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.inactiveGrey),
                  onTap: () {
                    Navigator.of(context).pushNamed('/notifications');
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          // Sign Out Action
          OutlinedButton.icon(
            onPressed: () {
              authProvider.signOut();
              Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
            },
            icon: const Icon(Icons.logout_rounded, color: AppColors.danger),
            label: const Text('Log Out', style: TextStyle(color: AppColors.danger)),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: AppColors.danger),
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
          ),
        ],
      ),
    ),
    );
  }

  Widget _buildClaimsToReviewTile(BuildContext context, int pendingCount) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: const Color(0xFF0D9488).withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        ),
        child: const Icon(Icons.rate_review_outlined, color: Color(0xFF0D9488), size: 20),
      ),
      title: const Text('Claims to Review', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
      subtitle: const Text('Verify claims on items you found', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (pendingCount > 0) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.warning,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '$pendingCount',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 6),
          ],
          const Icon(Icons.chevron_right_rounded, color: AppColors.inactiveGrey),
        ],
      ),
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const ClaimsToReviewScreen()),
        );
      },
    );
  }
}
