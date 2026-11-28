import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../models/claim_model.dart';
import '../../models/item_model.dart';
import '../../services/firestore_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../claims/claim_details_screen.dart';
import '../items/item_details_screen.dart';
import '../../widgets/app_image.dart';
import '../../widgets/return_record_preview.dart';
import '../../widgets/serial_badge.dart';
import '../../widgets/turnover_progress_card.dart';

class AdminClaimsScreen extends StatefulWidget {
  const AdminClaimsScreen({super.key});

  @override
  State<AdminClaimsScreen> createState() => _AdminClaimsScreenState();
}

class _AdminClaimsScreenState extends State<AdminClaimsScreen> with SingleTickerProviderStateMixin {
  final FirestoreService _firestoreService = FirestoreService();
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 6, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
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
    return Scaffold(
      backgroundColor: AppColors.background,
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) {
          return [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.verified_outlined, color: AppColors.primary, size: 24),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Claims & Handovers',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textHeading,
                              ),
                            ),
                            Text(
                              'Office desk verification & ownership claims',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    // Search bar
                    TextField(
                      controller: _searchController,
                      onChanged: (val) {
                        setState(() {
                          _searchQuery = val.trim().toLowerCase();
                        });
                      },
                      decoration: InputDecoration(
                        hintText: 'Search by item, serial, claimant, or location...',
                        prefixIcon: const Icon(Icons.search_rounded, size: 20),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 18),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() {
                                    _searchQuery = '';
                                  });
                                },
                              )
                            : null,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        fillColor: AppColors.surfaceWhite,
                        filled: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: AppColors.borderLight),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: AppColors.borderLight),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                ),
              ),
            ),
            SliverPersistentHeader(
              pinned: true,
              delegate: _TabBarHeaderDelegate(
                TabBar(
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
                    Tab(text: 'Pending Review'),
                    Tab(text: 'Approved (Verified)'),
                    Tab(text: 'Rejected'),
                    Tab(text: 'Office Desk'),
                    Tab(text: 'Turnovers'),
                    Tab(text: 'All Claims'),
                  ],
                ),
              ),
            ),
          ];
        },
        body: StreamBuilder<List<ClaimModel>>(
          stream: _firestoreService.streamClaims(),
          builder: (context, snapshot) {
            return StreamBuilder<List<ItemModel>>(
              stream: _firestoreService.streamAdminReports(),
              builder: (context, itemsSnapshot) {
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

                var allClaims = snapshot.data ?? [];
                var allItems = itemsSnapshot.data ?? [];

                // Apply search filter
                if (_searchQuery.isNotEmpty) {
                  allClaims = allClaims.where((c) {
                    final matchTitle = c.itemTitle.toLowerCase().contains(_searchQuery);
                    final matchClaimant = c.claimantName.toLowerCase().contains(_searchQuery);
                    final matchLocation = c.itemLocation.toLowerCase().contains(_searchQuery);
                    final matchSerial = (c.itemSerialNumber ?? '').toLowerCase().contains(_searchQuery);
                    return matchTitle || matchClaimant || matchLocation || matchSerial;
                  }).toList();
                  allItems = allItems.where((i) {
                    final matchTitle = i.title.toLowerCase().contains(_searchQuery);
                    final matchFinder = (i.userName ?? '').toLowerCase().contains(_searchQuery);
                    final matchLocation = i.location.toLowerCase().contains(_searchQuery);
                    final matchSerial = (i.serialNumber ?? '').toLowerCase().contains(_searchQuery);
                    return matchTitle || matchFinder || matchLocation || matchSerial;
                  }).toList();
                }

                final pendingClaims = allClaims.where((c) => c.status == ClaimStatus.pending).toList();
                final pendingClaimTurnovers = allClaims
                    .where((c) =>
                        c.status != ClaimStatus.pending &&
                        (c.turnoverStatus == TurnoverStatus.requested ||
                            c.turnoverStatus == TurnoverStatus.accepted))
                    .toList();
                final pendingItemTurnovers = allItems
                    .where((i) =>
                        i.isFound &&
                        (i.turnoverStatus == TurnoverStatus.requested ||
                            i.turnoverStatus == TurnoverStatus.accepted))
                    .toList();

                final verifiedClaims = allClaims.where((c) => c.status == ClaimStatus.verified).toList();
                final rejectedClaims = allClaims.where((c) => c.status == ClaimStatus.rejected).toList();
                final officeClaims = allClaims.where((c) => c.isHoldingOffice).toList();
                final turnoverClaims = allClaims.where((c) => c.turnoverStatus != null).toList();
                final turnoverItems = allItems.where((i) => i.isFound && i.turnoverStatus != null).toList();

                return TabBarView(
                  controller: _tabController,
                  children: [
                    _buildPendingReviewList(
                      pendingClaims: pendingClaims,
                      pendingClaimTurnovers: pendingClaimTurnovers,
                      pendingItemTurnovers: pendingItemTurnovers,
                    ),
                    _buildClaimsList(
                      verifiedClaims,
                      'No approved handovers yet',
                      'Handovers verified by office or finders will appear here.',
                      Icons.verified_outlined,
                      false,
                    ),
                    _buildClaimsList(
                      rejectedClaims,
                      'No rejected claims',
                      'Claims that have been rejected will appear here for audit and reference.',
                      Icons.cancel_outlined,
                      false,
                    ),
                    _buildClaimsList(
                      officeClaims,
                      'No claims for office-held items',
                      'When items are surrendered to the Lost & Found office desk, admins review proof and authorize pickup.',
                      Icons.store_mall_directory_outlined,
                      true,
                    ),
                    _buildTurnoversList(
                      turnoverItems: turnoverItems,
                      turnoverClaims: turnoverClaims,
                    ),
                    _buildClaimsList(
                      allClaims,
                      'No claims on record',
                      'When users submit ownership claims for found items, they will appear here.',
                      Icons.assignment_outlined,
                      false,
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildPendingReviewList({
    required List<ClaimModel> pendingClaims,
    required List<ClaimModel> pendingClaimTurnovers,
    required List<ItemModel> pendingItemTurnovers,
  }) {
    final total =
        pendingItemTurnovers.length + pendingClaimTurnovers.length + pendingClaims.length;
    if (total == 0) {
      return _buildClaimsList(
        const [],
        'No pending items or claims to review',
        'All submitted claims and turnover requests have been processed.',
        Icons.hourglass_empty_rounded,
        false,
      );
    }

    final entries = <Widget>[
      ...pendingItemTurnovers.map(_buildItemTurnoverCard),
      ...pendingClaimTurnovers.map((c) => _buildClaimCard(c, false)),
      ...pendingClaims.map((c) => _buildClaimCard(c, false)),
    ];

    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.md),
      itemCount: entries.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
      itemBuilder: (context, index) => entries[index],
    );
  }

  Widget _buildTurnoversList({
    required List<ItemModel> turnoverItems,
    required List<ClaimModel> turnoverClaims,
  }) {
    if (turnoverItems.isEmpty && turnoverClaims.isEmpty) {
      return _buildClaimsList(
        const [],
        'No turnover requests yet',
        'When a finder requests to turn an item over to the office, it appears here.',
        Icons.move_to_inbox_rounded,
        false,
      );
    }

    final entries = <Widget>[
      ...turnoverItems.map(_buildItemTurnoverCard),
      ...turnoverClaims.map((c) => _buildClaimCard(c, false)),
    ];

    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.md),
      itemCount: entries.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
      itemBuilder: (context, index) => entries[index],
    );
  }

  Widget _buildItemTurnoverCard(ItemModel item) {
    final dateFormat = DateFormat('MMM dd, yyyy • h:mm a');
    const turnoverColor = Color(0xFF0D9488);
    final requestedAt = item.turnoverRequestedAt ?? item.updatedAt ?? item.createdAt;

    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: turnoverColor.withValues(alpha: 0.35), width: 1.2),
      ),
      child: InkWell(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ItemDetailsScreen(
                itemId: item.id,
                initialItem: item,
              ),
            ),
          );
        },
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      width: 48,
                      height: 48,
                      color: AppColors.primarySurface,
                      child: item.photoUrls.isNotEmpty
                          ? AppImage(
                              url: item.photoUrls.first,
                              fit: BoxFit.cover,
                              errorWidget: const Icon(Icons.inventory_2_outlined, color: AppColors.primary),
                            )
                          : const Icon(Icons.inventory_2_outlined, color: AppColors.primary),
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
                                item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                  color: AppColors.textHeading,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: turnoverColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: turnoverColor.withValues(alpha: 0.35)),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.move_to_inbox_rounded, size: 12, color: turnoverColor),
                                  SizedBox(width: 4),
                                  Text(
                                    'Turnover request',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF0F766E),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (item.serialNumber != null && item.serialNumber!.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          SerialBadge(serialNumber: item.serialNumber, compact: true),
                        ],
                        const SizedBox(height: 3),
                        Text(
                          'Finder: ${item.userName ?? 'Community Finder'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textHeading,
                          ),
                        ),
                        Text(
                          '${item.category} • ${item.location} • ${dateFormat.format(requestedAt)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11, color: AppColors.inactiveGrey),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (item.turnoverStatus != null) ...[
                const SizedBox(height: AppSpacing.sm),
                TurnoverProgressCard(status: item.turnoverStatus!),
              ],
              const SizedBox(height: AppSpacing.sm),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    item.turnoverStatus == TurnoverStatus.requested
                        ? 'Accept / Decline Turnover'
                        : item.turnoverStatus == TurnoverStatus.accepted
                            ? 'Attach Proof & Complete Turnover'
                            : 'View Report & Turnover',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: turnoverColor,
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, size: 16, color: turnoverColor),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildClaimsList(
    List<ClaimModel> claims,
    String emptyTitle,
    String emptySubtitle,
    IconData emptyIcon,
    bool isOfficeTab,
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
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Icon(emptyIcon, size: 48, color: AppColors.inactiveGrey),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                emptyTitle,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textHeading,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                emptySubtitle,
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

    return ListView.builder(
      padding: const EdgeInsets.all(AppSpacing.md),
      itemCount: claims.length,
      itemBuilder: (context, index) => _buildClaimCard(claims[index], isOfficeTab),
    );
  }

  Widget _buildClaimCard(ClaimModel claim, bool isOfficeTab) {
    final dateFormat = DateFormat('MMM dd, yyyy • h:mm a');
    final statusColor = _getStatusColor(claim.status);
    final statusIcon = _getStatusIcon(claim.status);

        return Card(
          margin: const EdgeInsets.only(bottom: AppSpacing.md),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: claim.isHoldingOffice ? AppColors.primary.withValues(alpha: 0.3) : AppColors.borderLight,
            ),
          ),
          elevation: 0,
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
                  // Row: Item Thumbnail + Title + Status
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          width: 54,
                          height: 54,
                          color: AppColors.background,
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
                                  size: 26,
                                ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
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
                            if (claim.itemSerialNumber != null && claim.itemSerialNumber!.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              SerialBadge(serialNumber: claim.itemSerialNumber, compact: true),
                            ],
                            const SizedBox(height: 3),
                            Text(
                              'Claimant: ${claim.claimantName}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              dateFormat.format(claim.createdAt),
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.inactiveGrey,
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Status badge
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

                  const SizedBox(height: AppSpacing.sm),

                  // Custody badge (Office vs Finder direct)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: claim.isHoldingOffice
                          ? AppColors.primary.withValues(alpha: 0.08)
                          : AppColors.background,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: claim.isHoldingOffice
                            ? AppColors.primary.withValues(alpha: 0.2)
                            : AppColors.borderLight,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          claim.isHoldingOffice ? Icons.domain_rounded : Icons.person_pin_circle_outlined,
                          size: 15,
                          color: claim.isHoldingOffice ? AppColors.primary : AppColors.textSecondary,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            claim.isHoldingOffice
                                ? 'Custody: Lost & Found Office Desk (Admin can verify)'
                                : 'Custody: Held by Finder (Direct user handover)',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: claim.isHoldingOffice ? AppColors.primary : AppColors.textSecondary,
                            ),
                          ),
                        ),
                        if (!claim.isHoldingOffice)
                          const Tooltip(
                            message: 'Private evidence is restricted to the finder holding the item.',
                            child: Icon(Icons.shield_outlined, size: 14, color: AppColors.inactiveGrey),
                          ),
                      ],
                    ),
                  ),

                  const SizedBox(height: AppSpacing.sm),

                  // Footer actions
                  Row(
                    children: [
                      Icon(
                        claim.proofPhotoUrls.isNotEmpty ? Icons.photo_library_outlined : Icons.lock_outline_rounded,
                        size: 14,
                        color: AppColors.inactiveGrey,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        claim.proofPhotoUrls.isNotEmpty
                            ? '${claim.proofPhotoUrls.length} proof photo${claim.proofPhotoUrls.length > 1 ? 's' : ''}'
                            : 'Private evidence attached',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.inactiveGrey,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        claim.turnoverStatus == TurnoverStatus.requested
                            ? 'Accept / Decline Turnover'
                            : claim.turnoverStatus == TurnoverStatus.accepted
                                ? 'Attach Proof & Complete Turnover'
                                : claim.isHoldingOffice && claim.status == ClaimStatus.pending
                                    ? 'Review & Authorize'
                                    : 'View claim details',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded, size: 16, color: AppColors.primary),
                    ],
                  ),
                  if (claim.turnoverStatus != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    TurnoverProgressCard(status: claim.turnoverStatus!),
                  ],
                  if (claim.returnedAt != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    ReturnRecordPreview(claim: claim),
                  ],
                ],
              ),
            ),
          ),
        );
  }
}

class _TabBarHeaderDelegate extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;

  _TabBarHeaderDelegate(this.tabBar);

  @override
  double get minExtent => tabBar.preferredSize.height;

  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: AppColors.background,
      child: tabBar,
    );
  }

  @override
  bool shouldRebuild(_TabBarHeaderDelegate oldDelegate) {
    return oldDelegate.tabBar != tabBar;
  }
}
