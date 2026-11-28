import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/claim_model.dart';
import '../../models/item_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/firestore_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/app_image.dart';
import '../../widgets/return_record_preview.dart';
import '../../widgets/serial_badge.dart';
import '../../widgets/turnover_progress_card.dart';
import 'claim_details_screen.dart';

class ClaimsToReviewScreen extends StatefulWidget {
  const ClaimsToReviewScreen({super.key});

  @override
  State<ClaimsToReviewScreen> createState() => _ClaimsToReviewScreenState();
}

class _ClaimsToReviewScreenState extends State<ClaimsToReviewScreen>
    with SingleTickerProviderStateMixin {
  final FirestoreService _firestoreService = FirestoreService();
  late TabController _tabController;
  String? _claimsStreamUserId;
  Stream<List<ClaimModel>>? _claimsStream;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Stream<List<ClaimModel>> _getClaimsStream(String userId) {
    if (_claimsStreamUserId != userId || _claimsStream == null) {
      _claimsStreamUserId = userId;
      _claimsStream = _firestoreService.streamClaims(finderUserId: userId);
    }
    return _claimsStream!;
  }

  Color _getStatusColor(ClaimStatus status) {
    switch (status) {
      case ClaimStatus.pending:
        return AppColors.warning;
      case ClaimStatus.verified:
        return AppColors.success;
      case ClaimStatus.rejected:
        return AppColors.danger;
      case ClaimStatus.expired:
        return AppColors.inactiveGrey;
    }
  }

  IconData _getStatusIcon(ClaimStatus status) {
    switch (status) {
      case ClaimStatus.pending:
        return Icons.hourglass_top_rounded;
      case ClaimStatus.verified:
        return Icons.check_circle_rounded;
      case ClaimStatus.rejected:
        return Icons.cancel_rounded;
      case ClaimStatus.expired:
        return Icons.event_busy_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().currentUser;

    if (user == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Claims to Review')),
        body: const Center(
          child: Text('Please log in to review claims.'),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'Claims to Review',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.textSecondary,
          indicatorColor: AppColors.primary,
          indicatorWeight: 3,
          labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
          tabs: const [
            Tab(text: 'Active'),
            Tab(text: 'Pending Review'),
            Tab(text: 'Verified'),
            Tab(text: 'Returned'),
            Tab(text: 'Rejected'),
          ],
        ),
      ),
      body: StreamBuilder<List<ClaimModel>>(
        stream: _getClaimsStream(user.id),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline_rounded, size: 48, color: AppColors.danger),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Failed to load claims: ${snapshot.error}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            );
          }

          final allClaims = (snapshot.data ?? [])
              .where((c) => !(c.isHoldingOffice && c.status == ClaimStatus.pending))
              .toList();

          return StreamBuilder<Map<String, ItemStatus>>(
            stream: _firestoreService.streamItemStatuses(),
            builder: (context, statusSnap) {
              final itemStatuses = statusSnap.data ?? const {};
              final partitioned = ClaimModel.partitionForTabs(allClaims, itemStatuses);

              return TabBarView(
                controller: _tabController,
                children: [
                  _buildClaimsList(partitioned.active, 'No active claims to review.', itemStatuses),
                  _buildClaimsList(partitioned.pending, 'No claims pending review.', itemStatuses),
                  _buildClaimsList(partitioned.verified, 'No verified claims awaiting return.', itemStatuses),
                  _buildClaimsList(partitioned.returned, 'No returned items yet.', itemStatuses),
                  _buildClaimsList(partitioned.rejected, 'No rejected claims.', itemStatuses),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildClaimsList(
    List<ClaimModel> claims,
    String emptyMessage,
    Map<String, ItemStatus> itemStatuses,
  ) {
    if (claims.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.rate_review_outlined,
                  size: 48,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                emptyMessage,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textHeading,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.xs),
              const Text(
                'When someone submits an ownership claim on an item you found, it will appear here for you to verify.',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.md),
      itemCount: claims.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (context, index) => _buildClaimCard(
        claims[index],
        isReturned: claims[index].isReturnedForStatus(itemStatuses[claims[index].itemId]),
      ),
    );
  }

  Widget _buildClaimCard(ClaimModel claim, {required bool isReturned}) {
    final statusColor = _getStatusColor(claim.status);
    final statusIcon = _getStatusIcon(claim.status);
    final dateFormat = DateFormat('MMM d, y • h:mm a');

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        side: const BorderSide(color: AppColors.borderLight),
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
                crossAxisAlignment: CrossAxisAlignment.start,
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
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                claim.itemTitle,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textHeading,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: statusColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: statusColor.withValues(alpha: 0.4)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(statusIcon, size: 12, color: statusColor),
                                  const SizedBox(width: 4),
                                  Text(
                                    claim.status.displayName,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: statusColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (claim.itemSerialNumber != null && claim.itemSerialNumber!.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          SerialBadge(serialNumber: claim.itemSerialNumber, compact: true),
                        ],
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(Icons.person_outline_rounded, size: 13, color: AppColors.textSecondary),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                'Claimant: ${claim.claimantName}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textHeading,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            const Icon(Icons.schedule_rounded, size: 12, color: AppColors.inactiveGrey),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                'Submitted ${dateFormat.format(claim.createdAt)}',
                                style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (isReturned) ...[
                const SizedBox(height: AppSpacing.sm),
                ReturnRecordPreview(claim: claim),
              ] else if (claim.turnoverStatus != null) ...[
                const SizedBox(height: AppSpacing.sm),
                TurnoverProgressCard(status: claim.turnoverStatus!),
              ] else if (claim.isAwaitingFinderDecision) ...[
                const SizedBox(height: AppSpacing.xs),
                const Text(
                  'Awaiting your decision — Keep or Turn Over',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.warning,
                  ),
                ),
              ] else if (claim.status == ClaimStatus.verified) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  claim.handoverAttemptLabel,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.success,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              const Divider(height: 1),
              const SizedBox(height: AppSpacing.xs),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    claim.isAwaitingFinderDecision
                        ? 'Choose Custody'
                        : claim.status == ClaimStatus.pending
                            ? 'Review & Verify'
                            : 'View Claim Details',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.primary),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
