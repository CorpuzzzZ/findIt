import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/claim_model.dart';
import '../../models/item_model.dart';
import '../../models/match_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/firestore_service.dart';
import '../../services/matching_engine_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/app_image.dart';
import '../claims/claim_details_screen.dart';
import '../items/item_details_screen.dart';
import '../matches/match_details_screen.dart';
import '../post/post_item_screen.dart';

class UserMatchesPlaceholder extends StatefulWidget {
  const UserMatchesPlaceholder({super.key});

  @override
  State<UserMatchesPlaceholder> createState() => _UserMatchesPlaceholderState();
}

class _UserMatchesPlaceholderState extends State<UserMatchesPlaceholder>
    with SingleTickerProviderStateMixin {
  final MatchingEngineService _matchingService = MatchingEngineService();
  final FirestoreService _firestoreService = FirestoreService();
  late TabController _tabController;
  bool _isScanning = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _handleScanNow() async {
    setState(() => _isScanning = true);
    try {
      final matchesCount = await _matchingService.runMatchingForAllOpenItems();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(matchesCount > 0
                ? 'Matching engine found $matchesCount possible match(es)!'
                : 'Scan complete. No new possible matches detected.'),
            backgroundColor: AppColors.primary,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error running engine: $e'), backgroundColor: AppColors.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _isScanning = false);
    }
  }

  Future<void> _handleVerifyFoundItem(ItemModel item, String userId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusMd)),
        title: const Text('Verify Found Item', style: TextStyle(fontWeight: FontWeight.w700)),
        content: Text(
          'Confirm that "${item.title}" is physically with you and matches its post? It will be listed in the "Ready to claim" tab for its owner.',
          style: const TextStyle(fontSize: 14, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0D9488),
              minimumSize: const Size(0, 40),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Confirm & Verify'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _firestoreService.verifyFoundItem(
        item.id,
        verifiedByRole: 'finder',
        verifiedById: userId,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Item verified — now listed in Ready to claim'),
            backgroundColor: Color(0xFF0D9488),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to verify item: $e'), backgroundColor: AppColors.danger),
        );
      }
    }
  }

  Color _getStatusColor(ItemStatus status) {
    switch (status) {
      case ItemStatus.reported:
        return AppColors.primary;
      case ItemStatus.possibleMatch:
        return const Color(0xFF7048E8);
      case ItemStatus.verifiedAwaitingClaim:
        return const Color(0xFF0D9488);
      case ItemStatus.claimed:
        return AppColors.warning;
      case ItemStatus.verified:
        return const Color(0xFF1098AD);
      case ItemStatus.returned:
        return AppColors.success;
      case ItemStatus.closed:
        return AppColors.inactiveGrey;
      case ItemStatus.flagged:
        return AppColors.danger;
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;

    if (user == null) {
      return const Center(child: Text('Please log in to view matches.'));
    }

    return Column(
      children: [
        // Three-segment selector: Possible matches | Ready to claim | My reports
        Container(
          color: AppColors.surfaceWhite,
          child: TabBar(
            controller: _tabController,
            labelColor: AppColors.primary,
            unselectedLabelColor: AppColors.inactiveGrey,
            indicatorColor: AppColors.primary,
            indicatorWeight: 2.5,
            labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            unselectedLabelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            tabs: const [
              Tab(text: 'Possible matches'),
              Tab(text: 'Ready to claim'),
              Tab(text: 'My reports'),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildPossibleMatchesTab(user.id),
              _buildReadyToClaimTab(user.id),
              _buildMyReportsTab(user.id),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPossibleMatchesTab(String userId) {
    return Column(
      children: [
        // Action & Info Bar
        Container(
          color: AppColors.surfaceWhite,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
          child: Row(
            children: [
              const Icon(Icons.auto_awesome_rounded, color: AppColors.primary, size: 20),
              const SizedBox(width: AppSpacing.sm),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Possible Matches',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textHeading),
                    ),
                    Text(
                      'Correlations between your posts and community items',
                      style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: _isScanning ? null : _handleScanNow,
                icon: _isScanning
                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Re-scan', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
        ),
        const Divider(height: 1),

        // Mandatory Disclaimer Banner
        Container(
          margin: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.xs),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.warning.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            border: Border.all(color: AppColors.warning.withValues(alpha: 0.3)),
          ),
          child: const Row(
            children: [
              Icon(Icons.info_outline_rounded, size: 18, color: Color(0xFFD97706)),
              SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Always labeled "Possible match" — matches are never proof of ownership.',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF92400E)),
                ),
              ),
            ],
          ),
        ),

        // Live Real-Time Matches Stream
        Expanded(
          child: StreamBuilder<List<MatchModel>>(
            stream: _matchingService.streamMatchesForUser(userId),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              if (snapshot.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Text('Error loading matches: ${snapshot.error}', style: const TextStyle(color: AppColors.danger)),
                  ),
                );
              }

              final rawMatches = snapshot.data ?? [];
              final matches = rawMatches
                  .where((m) => m.confidenceScore >= 80 && m.lostUserId == userId)
                  .toList()
                ..sort((a, b) {
                  final scoreComp = b.confidenceScore.compareTo(a.confidenceScore);
                  if (scoreComp != 0) return scoreComp;
                  return b.createdAt.compareTo(a.createdAt);
                });

              if (matches.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: AppColors.primarySurface,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.auto_awesome_rounded, size: 32, color: AppColors.primary),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        const Text(
                          'No Possible Matches Yet',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textHeading),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        const Text(
                          'When community items match your reported category, keywords, location, or dates, they will automatically appear here.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.4),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        ElevatedButton.icon(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(builder: (_) => const PostItemScreen()),
                            );
                          },
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('Post a Lost or Found Item'),
                        ),
                      ],
                    ),
                  ),
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.all(AppSpacing.md),
                itemCount: matches.length,
                separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
                itemBuilder: (context, idx) {
                  final match = matches[idx];
                  return _MatchCard(
                    match: match,
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => MatchDetailsScreen(match: match),
                        ),
                      );
                    },
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildReadyToClaimTab(String userId) {
    final dateFormat = DateFormat('MMM d, y • h:mm a');

    return Column(
      children: [
        Container(
          color: AppColors.surfaceWhite,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
          child: const Row(
            children: [
              Icon(Icons.verified_user_rounded, color: Color(0xFF0D9488), size: 20),
              SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ready to Claim',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textHeading),
                    ),
                    Text(
                      'Your verified claims awaiting physical handover',
                      style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: StreamBuilder<List<ClaimModel>>(
            stream: _firestoreService.streamClaims(claimantId: userId),
            builder: (context, claimSnap) {
              if (claimSnap.connectionState == ConnectionState.waiting && !claimSnap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              if (claimSnap.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Text(
                      'Error loading verified claims: ${claimSnap.error}',
                      style: const TextStyle(color: AppColors.danger),
                    ),
                  ),
                );
              }

              return StreamBuilder<Map<String, ItemStatus>>(
                stream: _firestoreService.streamItemStatuses(),
                builder: (context, statusSnap) {
                  final itemStatuses = statusSnap.data ?? const {};
                  final readyClaims = (claimSnap.data ?? const [])
                      .where(
                        (c) =>
                            c.status == ClaimStatus.verified &&
                            !c.isReturnedForStatus(itemStatuses[c.itemId]),
                      )
                      .toList()
                    ..sort((a, b) {
                      final aDate = a.updatedAt ?? a.createdAt;
                      final bDate = b.updatedAt ?? b.createdAt;
                      return bDate.compareTo(aDate);
                    });

                  if (readyClaims.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.xl),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                color: const Color(0xFF0D9488).withValues(alpha: 0.12),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.verified_user_outlined, size: 32, color: Color(0xFF0D9488)),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            const Text(
                              'No Verified Claims Waiting',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textHeading),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            const Text(
                              'When a finder or admin verifies your claim and sets handover details, your item will appear here ready for collection.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.4),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    itemCount: readyClaims.length,
                    separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, idx) {
                      final claim = readyClaims[idx];
                      final hasLocation =
                          claim.handoverLocation != null && claim.handoverLocation!.trim().isNotEmpty;

                      return Card(
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                          side: BorderSide(
                            color: AppColors.success.withValues(alpha: 0.4),
                            width: 1.2,
                          ),
                        ),
                        child: InkWell(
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
                          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: AppColors.success.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.verified_rounded, size: 12, color: AppColors.success),
                                          SizedBox(width: 4),
                                          Text(
                                            'Verified — Ready to claim',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.success,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Spacer(),
                                    const Text(
                                      'View Handover',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                    const Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.primary),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                Row(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                                      child: Container(
                                        width: 60,
                                        height: 60,
                                        color: AppColors.surfaceVariant,
                                        child: claim.itemPhoto != null && claim.itemPhoto!.isNotEmpty
                                            ? AppImage(
                                                url: claim.itemPhoto!,
                                                fit: BoxFit.cover,
                                                errorWidget: const Icon(
                                                  Icons.image_not_supported_outlined,
                                                  color: AppColors.inactiveGrey,
                                                ),
                                              )
                                            : const Icon(
                                                Icons.inventory_2_outlined,
                                                color: AppColors.inactiveGrey,
                                              ),
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.md),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            claim.itemTitle,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.textHeading,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${claim.itemCategory} • ${claim.itemLocation}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(AppSpacing.sm),
                                  decoration: BoxDecoration(
                                    color: AppColors.success.withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                                    border: Border.all(color: AppColors.success.withValues(alpha: 0.2)),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          const Icon(Icons.place_outlined, size: 14, color: AppColors.success),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              hasLocation
                                                  ? 'Handover place: ${claim.handoverLocation}'
                                                  : 'Handover place: To be coordinated',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.textHeading,
                                              ),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (claim.handoverDateTime != null) ...[
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            const Icon(Icons.schedule_rounded, size: 14, color: AppColors.success),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                'Handover time: ${dateFormat.format(claim.handoverDateTime!)}',
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  color: AppColors.textSecondary,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ],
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
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildMyReportsTab(String userId) {
    final dateFormat = DateFormat('MMM dd, yyyy');

    return StreamBuilder<List<ItemModel>>(
      stream: _firestoreService.streamUserOwnItems(userId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Text('Error loading your reports: ${snapshot.error}', style: const TextStyle(color: AppColors.danger)),
            ),
          );
        }

        final items = snapshot.data ?? [];
        if (items.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: AppColors.primarySurface,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.assignment_outlined, size: 32, color: AppColors.primary),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  const Text(
                    'No Reports Yet',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textHeading),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  const Text(
                    'Your lost and found reports will appear here. Found items can be verified once physically with you.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.4),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const PostItemScreen()),
                      );
                    },
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Post a Lost or Found Item'),
                  ),
                ],
              ),
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.all(AppSpacing.md),
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
          itemBuilder: (context, idx) {
            final item = items[idx];
            final statusColor = _getStatusColor(item.status);
            final canFinderVerify = item.isFound &&
                !item.isFlagged &&
                (item.status == ItemStatus.reported || item.status == ItemStatus.possibleMatch);

            return Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                side: const BorderSide(color: AppColors.borderLight),
              ),
              child: InkWell(
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ItemDetailsScreen(itemId: item.id, initialItem: item),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                            child: Container(
                              width: 56,
                              height: 56,
                              color: item.isLost
                                  ? AppColors.danger.withValues(alpha: 0.08)
                                  : AppColors.primarySurface,
                              child: item.photoUrls.isNotEmpty
                                  ? AppImage(
                                      url: item.photoUrls.first,
                                      fit: BoxFit.cover,
                                      errorWidget: Icon(
                                        item.isLost ? Icons.search_rounded : Icons.inventory_2_rounded,
                                        color: item.isLost ? AppColors.danger : AppColors.primary,
                                      ),
                                    )
                                  : Icon(
                                      item.isLost ? Icons.search_rounded : Icons.inventory_2_rounded,
                                      color: item.isLost ? AppColors.danger : AppColors.primary,
                                    ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: item.isLost
                                            ? AppColors.danger.withValues(alpha: 0.1)
                                            : AppColors.success.withValues(alpha: 0.1),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        item.isLost ? 'LOST' : 'FOUND',
                                        style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.w800,
                                          color: item.isLost ? AppColors.danger : AppColors.success,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: statusColor.withValues(alpha: 0.1),
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          item.status.displayName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: statusColor),
                                        ),
                                      ),
                                    ),
                                    if (item.isFound && item.isHoldingOffice) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: AppColors.primarySurface,
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.business_center_rounded, size: 10, color: AppColors.primary),
                                            SizedBox(width: 3),
                                            Text(
                                              'At the office',
                                              style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: AppColors.primary),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  item.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textHeading),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${item.location} • ${dateFormat.format(item.incidentDateTime)}',
                                  style: const TextStyle(fontSize: 11, color: AppColors.inactiveGrey),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right_rounded, color: AppColors.inactiveGrey),
                        ],
                      ),
                      if (canFinderVerify || (item.status != ItemStatus.closed && item.status != ItemStatus.returned)) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Wrap(
                          alignment: WrapAlignment.end,
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            if (canFinderVerify)
                              ElevatedButton.icon(
                                onPressed: () => _handleVerifyFoundItem(item, userId),
                                icon: const Icon(Icons.verified_user_outlined, size: 15),
                                label: const Text('Verify Item', style: TextStyle(fontSize: 12)),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF0D9488),
                                  minimumSize: const Size(0, 34),
                                  padding: const EdgeInsets.symmetric(horizontal: 12),
                                ),
                              ),
                            if (item.status != ItemStatus.closed && item.status != ItemStatus.returned)
                              OutlinedButton.icon(
                                onPressed: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => PostItemScreen(editItem: item),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.edit_outlined, size: 14),
                                label: const Text('Edit Post', style: TextStyle(fontSize: 12)),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  minimumSize: Size.zero,
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _MatchCard extends StatelessWidget {
  final MatchModel match;
  final VoidCallback onTap;

  const _MatchCard({
    required this.match,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        side: BorderSide(color: AppColors.primary.withValues(alpha: 0.3), width: 1.2),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header pill
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.primarySurface,
                        borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.auto_awesome_rounded, size: 12, color: AppColors.primary),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              '${match.confidenceScore}% match • Possible match',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Review Match',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primary),
                      ),
                      Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.primary),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),

              // Comparison summary
              Row(
                children: [
                  // Lost Item summary
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: AppColors.danger.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('LOST', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: AppColors.danger)),
                          const SizedBox(height: 2),
                          Text(
                            match.lostItemTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                          Text(
                            match.lostItemLocation,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 10, color: AppColors.inactiveGrey),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6),
                    child: Icon(Icons.compare_arrows_rounded, color: AppColors.inactiveGrey, size: 20),
                  ),
                  // Found Item summary
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: AppColors.success.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('FOUND', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: AppColors.success)),
                          const SizedBox(height: 2),
                          Text(
                            match.foundItemTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                          Text(
                            match.foundItemLocation,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 10, color: AppColors.inactiveGrey),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              if (match.matchReasons.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: match.matchReasons.take(2).map((r) {
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceVariant,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        r,
                        style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
