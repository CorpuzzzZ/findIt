import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../models/claim_model.dart';
import '../../models/item_model.dart';
import '../../services/firestore_service.dart';
import '../../widgets/admin/admin_design_tokens.dart';
import '../../widgets/admin/admin_tactile.dart';
import '../../widgets/app_image.dart';
import '../../widgets/async_state_view.dart';
import '../../widgets/return_record_preview.dart';
import '../../widgets/serial_badge.dart';
import '../../widgets/turnover_progress_card.dart';
import '../claims/claim_details_screen.dart';
import '../items/item_details_screen.dart';

class AdminClaimsScreen extends StatefulWidget {
  const AdminClaimsScreen({super.key});

  @override
  State<AdminClaimsScreen> createState() => _AdminClaimsScreenState();
}

class _AdminClaimsScreenState extends State<AdminClaimsScreen>
    with SingleTickerProviderStateMixin {
  final FirestoreService _firestoreService = FirestoreService();
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AdminTokens.canvas,
      child: StreamBuilder<List<ClaimModel>>(
        stream: _firestoreService.streamClaims(),
        builder: (context, claimsSnapshot) {
          return StreamBuilder<List<ItemModel>>(
            stream: _firestoreService.streamAdminReports(),
            builder: (context, itemsSnapshot) {
              if (claimsSnapshot.hasError || itemsSnapshot.hasError) {
                return AsyncErrorState(
                  title: 'Unable to load claims & turnovers',
                  message: friendlyErrorMessage(claimsSnapshot.error ?? itemsSnapshot.error),
                  onRetry: () => setState(() {}),
                );
              }
              if ((claimsSnapshot.connectionState == ConnectionState.waiting &&
                      !claimsSnapshot.hasData) ||
                  (itemsSnapshot.connectionState == ConnectionState.waiting &&
                      !itemsSnapshot.hasData)) {
                return const Center(child: CircularProgressIndicator());
              }
              var allClaims = claimsSnapshot.data ?? <ClaimModel>[];
              var allItems = itemsSnapshot.data ?? <ItemModel>[];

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

              final pendingClaims =
                  allClaims.where((c) => c.status == ClaimStatus.pending).toList();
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
              final pendingReviewCount = pendingClaims.length +
                  pendingClaimTurnovers.length +
                  pendingItemTurnovers.length;

              final officeClaims = allClaims.where((c) => c.isHoldingOffice).toList();
              final turnoverClaims =
                  allClaims.where((c) => c.turnoverStatus != null).toList();
              final turnoverItems =
                  allItems.where((i) => i.isFound && i.turnoverStatus != null).toList();
              final returnedClaims =
                  allClaims.where((c) => c.returnedAt != null).toList();

              return Column(
                children: [
                  Container(
                    color: AdminTokens.surface,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: Column(
                      children: [
                        TextField(
                          controller: _searchController,
                          onChanged: (val) =>
                              setState(() => _searchQuery = val.trim().toLowerCase()),
                          decoration: InputDecoration(
                            hintText: 'Search by item, serial, claimant, or location...',
                            hintStyle:
                                const TextStyle(fontSize: 13, color: AdminTokens.textMuted),
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              size: 20,
                              color: AdminTokens.textMuted,
                            ),
                            suffixIcon: _searchQuery.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.close_rounded, size: 18),
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() => _searchQuery = '');
                                    },
                                  )
                                : null,
                            filled: true,
                            fillColor: AdminTokens.surfaceSubtle,
                            contentPadding: const EdgeInsets.symmetric(vertical: 10),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TabBar(
                          controller: _tabController,
                          isScrollable: true,
                          tabAlignment: TabAlignment.start,
                          labelColor: AdminTokens.primary,
                          unselectedLabelColor: AdminTokens.textMuted,
                          labelStyle: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                          indicatorColor: AdminTokens.primary,
                          indicatorSize: TabBarIndicatorSize.label,
                          dividerColor: Colors.transparent,
                          tabs: [
                            Tab(text: 'Pending Review ($pendingReviewCount)'),
                            const Tab(text: 'Office Custody'),
                            const Tab(text: 'Turnovers'),
                            const Tab(text: 'Returned'),
                            const Tab(text: 'All'),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, color: AdminTokens.border),
                  Expanded(
                    child: TabBarView(
                      controller: _tabController,
                      children: [
                        _buildPendingReviewList(
                          pendingClaims: pendingClaims,
                          pendingClaimTurnovers: pendingClaimTurnovers,
                          pendingItemTurnovers: pendingItemTurnovers,
                          isLoading:
                              claimsSnapshot.connectionState == ConnectionState.waiting &&
                                  !claimsSnapshot.hasData,
                        ),
                        _buildClaimsList(officeClaims, isOfficeTab: true),
                        _buildTurnoversList(
                          turnoverItems: turnoverItems,
                          turnoverClaims: turnoverClaims,
                        ),
                        _buildClaimsList(returnedClaims, isOfficeTab: false),
                        _buildClaimsList(allClaims, isOfficeTab: false),
                      ],
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildPendingReviewList({
    required List<ClaimModel> pendingClaims,
    required List<ClaimModel> pendingClaimTurnovers,
    required List<ItemModel> pendingItemTurnovers,
    required bool isLoading,
  }) {
    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    // Merge and sort oldest waiting first
    final entries = <({DateTime since, Widget card})>[];
    for (final item in pendingItemTurnovers) {
      entries.add((
        since: item.turnoverRequestedAt ?? item.updatedAt ?? item.createdAt,
        card: _buildItemTurnoverCard(item),
      ));
    }
    for (final claim in pendingClaimTurnovers) {
      entries.add((
        since: claim.turnoverRequestedAt ?? claim.updatedAt ?? claim.createdAt,
        card: _buildClaimCard(claim, false),
      ));
    }
    for (final claim in pendingClaims) {
      entries.add((
        since: claim.createdAt,
        card: _buildClaimCard(claim, false),
      ));
    }
    entries.sort((a, b) => a.since.compareTo(b.since));

    if (entries.isEmpty) {
      return _buildEmptyState(
        icon: Icons.task_alt_rounded,
        title: 'Pending Review is clear',
        subtitle: 'All ownership claims and turnover requests have been processed.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: entries.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, index) => entries[index].card,
    );
  }

  Widget _buildTurnoversList({
    required List<ItemModel> turnoverItems,
    required List<ClaimModel> turnoverClaims,
  }) {
    if (turnoverItems.isEmpty && turnoverClaims.isEmpty) {
      return _buildEmptyState(
        icon: Icons.move_to_inbox_rounded,
        title: 'No turnover requests yet',
        subtitle: 'Requests from finders to turn items over to the office appear here.',
      );
    }

    final cards = <Widget>[
      ...turnoverItems.map(_buildItemTurnoverCard),
      ...turnoverClaims.map((c) => _buildClaimCard(c, false)),
    ];

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: cards.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, index) => cards[index],
    );
  }

  Widget _buildClaimsList(List<ClaimModel> claims, {required bool isOfficeTab}) {
    if (claims.isEmpty) {
      return _buildEmptyState(
        icon: isOfficeTab ? Icons.business_center_outlined : Icons.verified_outlined,
        title: isOfficeTab ? 'No office-held claims' : 'No matching claims',
        subtitle: isOfficeTab
            ? 'Claims on items held by the office appear here.'
            : 'Submitted ownership claims will appear here.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: claims.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) => _buildClaimCard(claims[index], isOfficeTab),
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 42, color: AdminTokens.textMuted),
            const SizedBox(height: 10),
            Text(
              title,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AdminTokens.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: AdminTokens.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildItemTurnoverCard(ItemModel item) {
    final requestedAt = item.turnoverRequestedAt ?? item.updatedAt ?? item.createdAt;
    final isNeedsProof = item.turnoverStatus == TurnoverStatus.accepted;
    final isCompleted = item.turnoverStatus == TurnoverStatus.completed;
    final chipLabel = isNeedsProof
        ? 'Needs Proof'
        : isCompleted
            ? 'At Office'
            : item.turnoverStatus == TurnoverStatus.declined
                ? 'Declined'
                : 'Turnover Request';
    final chipColor = item.turnoverStatus == TurnoverStatus.declined
        ? AdminTokens.danger
        : isCompleted
            ? AdminTokens.success
            : AdminTokens.teal;

    return AdminTactile(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ItemDetailsScreen(itemId: item.id, initialItem: item),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AdminTokens.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: chipColor.withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 52,
                    height: 52,
                    color: AdminTokens.tealTint,
                    child: item.photoUrls.isNotEmpty
                        ? AppImage(
                            url: item.photoUrls.first,
                            fit: BoxFit.cover,
                            errorWidget: const Icon(
                              Icons.move_to_inbox_rounded,
                              color: AdminTokens.teal,
                            ),
                          )
                        : const Icon(
                            Icons.move_to_inbox_rounded,
                            color: AdminTokens.teal,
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
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: AdminTokens.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          AdminStatusChip(
                            label: chipLabel,
                            color: chipColor,
                            icon: Icons.move_to_inbox_rounded,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${item.category} • ${item.location}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: AdminTokens.textSecondary),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Finder: ${item.userName ?? 'Community Finder'}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11.5, color: AdminTokens.textMuted),
                            ),
                          ),
                          AdminWaitingBadge(since: requestedAt),
                        ],
                      ),
                      if (item.serialNumber != null && item.serialNumber!.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        SerialBadge(serialNumber: item.serialNumber, compact: true),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            if (item.turnoverStatus != null) ...[
              const SizedBox(height: 10),
              TurnoverProgressCard(status: item.turnoverStatus!),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildClaimCard(ClaimModel claim, bool isOfficeTab) {
    final dateFormat = DateFormat('MMM dd, yyyy');
    Color statusColor;
    String statusLabel = claim.status.displayName;

    if (claim.turnoverStatus == TurnoverStatus.requested) {
      statusColor = AdminTokens.teal;
      statusLabel = 'Turnover Request';
    } else if (claim.turnoverStatus == TurnoverStatus.accepted) {
      statusColor = AdminTokens.teal;
      statusLabel = 'Needs Proof';
    } else {
      switch (claim.status) {
        case ClaimStatus.pending:
          statusColor = AdminTokens.warning;
          break;
        case ClaimStatus.verified:
          statusColor = AdminTokens.success;
          break;
        case ClaimStatus.rejected:
          statusColor = AdminTokens.danger;
          break;
        case ClaimStatus.expired:
          statusColor = AdminTokens.textMuted;
          break;
      }
      if (claim.returnedAt != null) {
        statusColor = AdminTokens.primary;
        statusLabel = 'Returned';
      }
    }

    return AdminTactile(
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
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AdminTokens.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: (claim.status == ClaimStatus.pending ||
                    claim.turnoverStatus == TurnoverStatus.requested ||
                    claim.turnoverStatus == TurnoverStatus.accepted)
                ? statusColor.withValues(alpha: 0.35)
                : AdminTokens.border,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 52,
                    height: 52,
                    color: AdminTokens.primaryTint,
                    child: claim.itemPhoto != null && claim.itemPhoto!.isNotEmpty
                        ? AppImage(
                            url: claim.itemPhoto!,
                            fit: BoxFit.cover,
                            errorWidget: const Icon(
                              Icons.inventory_2_outlined,
                              color: AdminTokens.primary,
                            ),
                          )
                        : const Icon(
                            Icons.inventory_2_outlined,
                            color: AdminTokens.primary,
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
                              claim.itemTitle.isNotEmpty
                                  ? claim.itemTitle
                                  : 'Claimed Item',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: AdminTokens.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          AdminStatusChip(label: statusLabel, color: statusColor),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Claimant: ${claim.claimantName}${claim.isHoldingOffice ? ' • At Office' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AdminTokens.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              claim.itemLocation.isNotEmpty
                                  ? claim.itemLocation
                                  : dateFormat.format(claim.createdAt),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AdminTokens.textMuted,
                              ),
                            ),
                          ),
                          AdminWaitingBadge(
                            since: claim.turnoverRequestedAt ?? claim.createdAt,
                          ),
                        ],
                      ),
                      if (claim.itemSerialNumber != null &&
                          claim.itemSerialNumber!.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        SerialBadge(
                          serialNumber: claim.itemSerialNumber,
                          compact: true,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            if (claim.turnoverStatus != null) ...[
              const SizedBox(height: 10),
              TurnoverProgressCard(status: claim.turnoverStatus!),
            ],
            if (claim.returnedAt != null) ...[
              const SizedBox(height: 10),
              ReturnRecordPreview(claim: claim),
            ],
          ],
        ),
      ),
    );
  }
}
