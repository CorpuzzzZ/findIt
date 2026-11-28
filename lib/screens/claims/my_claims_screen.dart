import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../models/claim_model.dart';
import '../../models/item_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/firestore_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import 'claim_details_screen.dart';
import '../../widgets/app_image.dart';
import '../../widgets/return_record_preview.dart';
import '../../widgets/serial_badge.dart';

class MyClaimsScreen extends StatefulWidget {
  const MyClaimsScreen({super.key});

  @override
  State<MyClaimsScreen> createState() => _MyClaimsScreenState();
}

class _MyClaimsScreenState extends State<MyClaimsScreen> with SingleTickerProviderStateMixin {
  final FirestoreService _firestoreService = FirestoreService();
  late TabController _tabController;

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
        appBar: AppBar(
          title: const Text('My Claims'),
        ),
        body: const Center(
          child: Text('Please log in to view your claims.'),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'My Claims',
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
            Tab(text: 'All Claims'),
            Tab(text: 'Pending Review'),
            Tab(text: 'Verified'),
            Tab(text: 'Returned'),
            Tab(text: 'Rejected'),
          ],
        ),
      ),
      body: StreamBuilder<List<ClaimModel>>(
        stream: _firestoreService.streamClaims(claimantId: user.id),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(),
            );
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

          final allClaims = snapshot.data ?? [];

          return StreamBuilder<Map<String, ItemStatus>>(
            stream: _firestoreService.streamItemStatuses(),
            builder: (context, statusSnap) {
              final itemStatuses = statusSnap.data ?? const {};
              final partitioned = ClaimModel.partitionForTabs(allClaims, itemStatuses);

              return TabBarView(
                controller: _tabController,
                children: [
                  _buildClaimsList(allClaims, 'No claims submitted yet', Icons.assignment_outlined, itemStatuses),
                  _buildClaimsList(partitioned.pending, 'No pending claims', Icons.hourglass_empty_rounded, itemStatuses),
                  _buildClaimsList(partitioned.verified, 'No verified claims yet', Icons.verified_outlined, itemStatuses),
                  _buildClaimsList(partitioned.returned, 'No returned items yet', Icons.assignment_turned_in_outlined, itemStatuses),
                  _buildClaimsList(partitioned.rejected, 'No rejected claims', Icons.close_rounded, itemStatuses),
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
    IconData emptyIcon,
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
                  color: AppColors.surfaceWhite,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.divider),
                ),
                child: Icon(emptyIcon, size: 48, color: AppColors.inactiveGrey),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                emptyMessage,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textHeading,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'When you spot your missing item in the feed or matches, submit a claim with private verification evidence.',
                textAlign: TextAlign.center,
                style: TextStyle(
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

    final dateFormat = DateFormat('MMM dd, yyyy');

    return ListView.builder(
      padding: const EdgeInsets.all(AppSpacing.md),
      itemCount: claims.length,
      itemBuilder: (context, index) {
        final claim = claims[index];
        final isReturned = claim.isReturnedForStatus(itemStatuses[claim.itemId]);
        final statusColor = _getStatusColor(claim.status);
        final statusIcon = _getStatusIcon(claim.status);

        return Card(
          margin: const EdgeInsets.only(bottom: AppSpacing.md),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: claim.status == ClaimStatus.verified
                  ? AppColors.success.withValues(alpha: 0.4)
                  : AppColors.divider,
            ),
          ),
          elevation: claim.status == ClaimStatus.verified ? 2 : 0,
          color: AppColors.surfaceWhite,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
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
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header Row: Item Photo/Icon + Title & Status Badge
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Item Photo Thumbnail
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          width: 58,
                          height: 58,
                          color: AppColors.surfaceVariant,
                          child: claim.itemPhoto != null && claim.itemPhoto!.isNotEmpty
                              ? AppImage(
                                  url: claim.itemPhoto!,
                                  fit: BoxFit.cover,
                                  errorWidget: const Icon(
                                    Icons.image_not_supported_outlined,
                                    color: AppColors.textSecondary,
                                  ),
                                )
                              : const Icon(
                                  Icons.inventory_2_outlined,
                                  color: AppColors.primary,
                                  size: 28,
                                ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      // Title, Category, Date
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              claim.itemTitle.isNotEmpty ? claim.itemTitle : 'Claimed Item',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textHeading,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 3),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                if (claim.itemSerialNumber != null && claim.itemSerialNumber!.isNotEmpty)
                                  SerialBadge(serialNumber: claim.itemSerialNumber, compact: true),
                                if (claim.itemCategory.isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppColors.surfaceVariant,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      claim.itemCategory,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                Text(
                                  dateFormat.format(claim.createdAt),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      // Status Badge
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: statusColor.withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(statusIcon, size: 13, color: statusColor),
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

                  const SizedBox(height: AppSpacing.sm),

                  // Claim description preview
                  if (claim.claimDescription.isNotEmpty) ...[
                    Text(
                      claim.claimDescription,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],

                  // Return record (if returned) or Handover preview (if verified)
                  if (isReturned) ...[
                    ReturnRecordPreview(claim: claim),
                    const SizedBox(height: 6),
                  ] else if (claim.status == ClaimStatus.verified) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.success.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.success.withValues(alpha: 0.2)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.handshake_rounded, size: 16, color: AppColors.success),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              claim.handoverLocation != null && claim.handoverLocation!.isNotEmpty
                                  ? '${claim.handoverAttemptLabel} • ${claim.handoverLocation}'
                                  : '${claim.handoverAttemptLabel} • Tap to check handover.',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.success,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const Icon(Icons.chevron_right_rounded, size: 16, color: AppColors.success),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                  ],

                  // Rejection reason preview if rejected
                  if (claim.status == ClaimStatus.rejected && (claim.rejectionReason?.isNotEmpty ?? false)) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.danger.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.danger.withValues(alpha: 0.2)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.info_outline_rounded, size: 15, color: AppColors.danger),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Reason: ${claim.rejectionReason}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.danger,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                  ],

                  // Footer: Evidence count indicator & tap hint
                  Row(
                    children: [
                      Icon(
                        claim.proofPhotoUrls.isNotEmpty ? Icons.photo_library_outlined : Icons.lock_outline_rounded,
                        size: 14,
                        color: AppColors.inactiveGrey,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          claim.proofPhotoUrls.isNotEmpty
                              ? '${claim.proofPhotoUrls.length} proof photo${claim.proofPhotoUrls.length > 1 ? 's' : ''} attached'
                              : 'Private evidence attached',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.inactiveGrey,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'View details',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded, size: 16, color: AppColors.primary),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
