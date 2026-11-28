import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/item_model.dart';
import '../../models/audit_log_model.dart';
import '../../models/message_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/firestore_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../items/item_details_screen.dart';
import '../chat/chat_screen.dart';
import '../../widgets/app_image.dart';
import '../../widgets/serial_badge.dart';
import '../../widgets/turnover_progress_card.dart';

class AdminReportsScreen extends StatefulWidget {
  const AdminReportsScreen({super.key});

  @override
  State<AdminReportsScreen> createState() => _AdminReportsScreenState();
}

class _AdminReportsScreenState extends State<AdminReportsScreen> with SingleTickerProviderStateMixin {
  final FirestoreService _firestoreService = FirestoreService();
  final TextEditingController _searchController = TextEditingController();
  late TabController _tabController;

  String _searchQuery = '';
  String _selectedStatusFilter = 'All';

  static const List<String> statusFilters = [
    'All',
    'Reported',
    'Possible match',
    'Verified — awaiting claim',
    'Claimed',
    'Verified',
    'Returned',
    'Closed',
  ];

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

  List<ItemModel> _applyFilters(List<ItemModel> items, int tabIndex) {
    var filtered = items;

    // Tab filter: 0: All, 1: Flagged, 2: Lost, 3: Found
    if (tabIndex == 1) {
      filtered = filtered.where((item) => item.isFlagged || item.status == ItemStatus.flagged).toList();
    } else if (tabIndex == 2) {
      filtered = filtered.where((item) => item.isLost).toList();
    } else if (tabIndex == 3) {
      filtered = filtered.where((item) => item.isFound).toList();
    }

    // Status filter
    if (_selectedStatusFilter != 'All') {
      filtered = filtered.where((item) => item.status.displayName == _selectedStatusFilter).toList();
    }

    // Search query
    if (_searchQuery.isNotEmpty) {
      final query = _searchQuery.toLowerCase();
      filtered = filtered.where((item) {
        return item.title.toLowerCase().contains(query) ||
            item.description.toLowerCase().contains(query) ||
            item.location.toLowerCase().contains(query) ||
            (item.userName?.toLowerCase().contains(query) ?? false) ||
            (item.serialNumber?.toLowerCase().contains(query) ?? false) ||
            item.category.toLowerCase().contains(query);
      }).toList();
    }

    return filtered;
  }

  Future<void> _handleRemovePost(ItemModel item) async {
    final user = context.read<AuthProvider>().currentUser;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusMd)),
        title: const Text('Remove Post (Moderation)', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.danger)),
        content: Text(
          'Are you sure you want to remove the post "${item.title}" for breaking community guidelines?\n\n'
          'This will permanently delete the post from Firestore and community feeds.',
          style: const TextStyle(fontSize: 14, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              minimumSize: const Size(0, 40),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Remove Post'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _firestoreService.deleteItem(item.id);

      if (user != null) {
        await _firestoreService.recordAuditLog(
          adminId: user.id,
          adminName: user.fullName,
          action: AuditAction.postRemoved,
          targetId: item.id,
          targetName: item.title,
          details: 'Category: ${item.category}, Type: ${item.type.name}',
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Post removed by administrator')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to remove post: $e'), backgroundColor: AppColors.danger),
        );
      }
    }
  }

  Future<void> _handleFlagDialog(ItemModel item) async {
    final user = context.read<AuthProvider>().currentUser;
    final reasonController = TextEditingController();
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusMd)),
          title: const Text('Flag for Moderation Review', style: TextStyle(fontWeight: FontWeight.w700)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Enter reason for placing this post into the moderation queue:',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: reasonController,
                decoration: const InputDecoration(
                  hintText: 'e.g. Inappropriate photo, spam, duplicate',
                  isDense: true,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.danger,
                minimumSize: const Size(0, 40),
              ),
              onPressed: () {
                if (reasonController.text.trim().isNotEmpty) {
                  Navigator.of(ctx).pop(true);
                }
              },
              child: const Text('Flag Post'),
            ),
          ],
        ),
      );

      if (confirmed != true) return;

      try {
        await _firestoreService.flagItem(item.id, reason: reasonController.text.trim());

        if (user != null) {
          await _firestoreService.recordAuditLog(
            adminId: user.id,
            adminName: user.fullName,
            action: AuditAction.postFlagged,
            targetId: item.id,
            targetName: item.title,
            details: 'Reason: ${reasonController.text.trim()}',
          );
        }

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Post flagged successfully')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to flag post: $e'), backgroundColor: AppColors.danger),
          );
        }
      }
    } finally {
      reasonController.dispose();
    }
  }

  Future<void> _handleVerifyAtOffice(ItemModel item) async {
    final user = context.read<AuthProvider>().currentUser;
    if (user == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusMd)),
        title: const Text('Verify Surrendered Item', style: TextStyle(fontWeight: FontWeight.w700)),
        content: Text(
          'Confirm that "${item.title}" was surrendered at the office and matches its post?\n\n'
          'It will be marked "Verified — awaiting claim" and listed in the Ready to claim tab.',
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
            child: const Text('Verify at Office'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _firestoreService.verifyFoundItem(
        item.id,
        verifiedByRole: 'admin',
        verifiedById: user.id,
        atOffice: true,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Item verified at office — listed in Ready to claim'),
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

  Future<void> _handleUnflag(ItemModel item) async {
    final user = context.read<AuthProvider>().currentUser;
    try {
      await _firestoreService.unflagItem(item.id);

      if (user != null) {
        await _firestoreService.recordAuditLog(
          adminId: user.id,
          adminName: user.fullName,
          action: AuditAction.postUnflagged,
          targetId: item.id,
          targetName: item.title,
          details: 'Restored from flagged state',
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Flag resolved. Post restored.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to restore post: $e'), backgroundColor: AppColors.danger),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Search & Status Bar
        Container(
          color: AppColors.surfaceWhite,
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.xs),
          child: Column(
            children: [
              TextField(
                controller: _searchController,
                onChanged: (v) => setState(() => _searchQuery = v),
                decoration: InputDecoration(
                  hintText: 'Search reports or serial (e.g. FND-2026-0001)...',
                  prefixIcon: const Icon(Icons.search_rounded, color: AppColors.inactiveGrey),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded, size: 20),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                  isDense: true,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TabBar(
                controller: _tabController,
                labelColor: AppColors.primary,
                unselectedLabelColor: AppColors.inactiveGrey,
                indicatorColor: AppColors.primary,
                indicatorWeight: 2.5,
                tabs: const [
                  Tab(text: 'All'),
                  Tab(text: 'Flagged'),
                  Tab(text: 'Abuse Reports'),
                  Tab(text: 'Lost'),
                  Tab(text: 'Found'),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              // Status Filter Chips
              SizedBox(
                height: 30,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: statusFilters.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 6),
                  itemBuilder: (context, idx) {
                    final status = statusFilters[idx];
                    final isSelected = _selectedStatusFilter == status;
                    return GestureDetector(
                      onTap: () => setState(() => _selectedStatusFilter = status),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: isSelected ? AppColors.primary : AppColors.surfaceVariant,
                          borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
                        ),
                        child: Text(
                          status,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                            color: isSelected ? AppColors.surfaceWhite : AppColors.textSecondary,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),

        // Live Feed
        Expanded(
          child: StreamBuilder<List<ItemModel>>(
            stream: _firestoreService.streamAdminReports(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              if (snapshot.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Text('Error loading reports: ${snapshot.error}', style: const TextStyle(color: AppColors.danger)),
                  ),
                );
              }

              final allReports = snapshot.data ?? [];

              return TabBarView(
                controller: _tabController,
                children: [
                  _buildTabList(allReports, 0),
                  _buildTabList(allReports, 1),
                  _buildAbuseReportsList(),
                  _buildTabList(allReports, 2),
                  _buildTabList(allReports, 3),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildTabList(List<ItemModel> allReports, int tabIndex) {
    final filtered = _applyFilters(allReports, tabIndex);

    if (filtered.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                tabIndex == 1 ? Icons.verified_user_outlined : Icons.assignment_outlined,
                size: 48,
                color: AppColors.inactiveGrey,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                tabIndex == 1
                    ? 'No Flagged Posts'
                    : _searchQuery.isNotEmpty
                        ? 'No reports matching "$_searchQuery"'
                        : 'No reports in this category',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textHeading),
              ),
              if (tabIndex == 1) ...[
                const SizedBox(height: 4),
                const Text(
                  'Community moderation queue is completely clear.',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
              ],
            ],
          ),
        ),
      );
    }

    final dateFormat = DateFormat('MMM dd, yyyy • h:mm a');

    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.md),
      itemCount: filtered.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (context, index) {
        final item = filtered[index];
        final statusColor = _getStatusColor(item.status);

        return Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            side: BorderSide(
              color: item.isFlagged ? AppColors.danger.withValues(alpha: 0.5) : AppColors.borderLight,
              width: item.isFlagged ? 1.5 : 1,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header with Flag indicator and Badges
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
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        item.status.displayName,
                        style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: statusColor),
                      ),
                    ),
                    if (item.isHoldingOffice) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.primarySurface,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          'Office Holding',
                          style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: AppColors.primary),
                        ),
                      ),
                    ],
                    if (item.isFound && (item.serialNumber?.isNotEmpty ?? false)) ...[
                      const SizedBox(width: 6),
                      SerialBadge(serialNumber: item.serialNumber, compact: true),
                    ],
                    const Spacer(),
                    if (item.isFlagged)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.danger,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.flag_rounded, size: 10, color: AppColors.surfaceWhite),
                            SizedBox(width: 2),
                            Text(
                              'FLAGGED',
                              style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: AppColors.surfaceWhite),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),

                // Title & Details
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                      child: Container(
                        width: 54,
                        height: 54,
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
                          Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textHeading),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${item.category} • ${item.location}',
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            dateFormat.format(item.incidentDateTime),
                            style: const TextStyle(fontSize: 11, color: AppColors.inactiveGrey),
                          ),
                          if (item.userName != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              'Reported by: ${item.userName} (${item.userEmail ?? ''})',
                              style: const TextStyle(fontSize: 11, color: AppColors.primary),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),

                if (item.flagReason != null && item.flagReason!.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.danger.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.info_outline_rounded, size: 14, color: AppColors.danger),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            'Flag reason: ${item.flagReason}',
                            style: const TextStyle(fontSize: 11, color: AppColors.danger, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (item.turnoverStatus != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  TurnoverProgressCard(status: item.turnoverStatus!),
                ],
                const SizedBox(height: AppSpacing.sm),
                const Divider(height: 12),

                // Moderation Actions Toolbar
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 4,
                  children: [
                    if (item.isFound &&
                        !item.isFlagged &&
                        (item.status == ItemStatus.reported || item.status == ItemStatus.possibleMatch))
                      TextButton.icon(
                        onPressed: () => _handleVerifyAtOffice(item),
                        icon: const Icon(Icons.verified_user_outlined, size: 16, color: Color(0xFF0D9488)),
                        label: const Text(
                          'Verify at Office',
                          style: TextStyle(fontSize: 12, color: Color(0xFF0D9488), fontWeight: FontWeight.w700),
                        ),
                      ),
                    // View Details
                    TextButton.icon(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ItemDetailsScreen(itemId: item.id, initialItem: item),
                          ),
                        );
                      },
                      icon: const Icon(Icons.visibility_outlined, size: 16),
                      label: const Text('Details', style: TextStyle(fontSize: 12)),
                    ),
                    const SizedBox(width: 4),

                    // Flag / Unflag
                    if (item.isFlagged)
                      TextButton.icon(
                        onPressed: () => _handleUnflag(item),
                        icon: const Icon(Icons.check_rounded, size: 16, color: AppColors.success),
                        label: const Text('Resolve Flag', style: TextStyle(fontSize: 12, color: AppColors.success)),
                      )
                    else
                      TextButton.icon(
                        onPressed: () => _handleFlagDialog(item),
                        icon: const Icon(Icons.flag_outlined, size: 16, color: AppColors.warning),
                        label: const Text('Flag', style: TextStyle(fontSize: 12, color: AppColors.warning)),
                      ),
                    const SizedBox(width: 4),

                    // Remove Post (UC-04)
                    TextButton.icon(
                      onPressed: () => _handleRemovePost(item),
                      icon: const Icon(Icons.delete_outline_rounded, size: 16, color: AppColors.danger),
                      label: const Text('Remove', style: TextStyle(fontSize: 12, color: AppColors.danger)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildAbuseReportsList() {
    return StreamBuilder<List<ChatConversationModel>>(
      stream: _firestoreService.streamAdminReportedConversations(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Text('Error loading abuse reports: ${snapshot.error}', style: const TextStyle(color: AppColors.danger)),
            ),
          );
        }

        final reportedChats = snapshot.data ?? [];

        if (reportedChats.isEmpty) {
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
                    child: const Icon(Icons.shield_outlined, size: 48, color: AppColors.success),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  const Text(
                    'No Abuse Reports',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textHeading),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'No chat conversations have been reported for community abuse or harassment.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
          );
        }

        final dateFormat = DateFormat('MMM dd, yyyy • h:mm a');

        return ListView.builder(
          padding: const EdgeInsets.all(AppSpacing.md),
          itemCount: reportedChats.length,
          itemBuilder: (context, index) {
            final chat = reportedChats[index];
            final reportedAtStr = chat.reportedAt != null ? dateFormat.format(chat.reportedAt!) : 'Recently';

            return Card(
              margin: const EdgeInsets.only(bottom: AppSpacing.md),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                side: const BorderSide(color: AppColors.danger),
              ),
              color: AppColors.surfaceWhite,
              elevation: 0,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.danger.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.report_problem_rounded, color: AppColors.danger, size: 20),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                chat.relatedItemTitle ?? 'Reported Chat Thread',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                  color: AppColors.textHeading,
                                ),
                              ),
                              Text(
                                'Reported $reportedAtStr',
                                style: const TextStyle(fontSize: 11, color: AppColors.inactiveGrey),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.danger.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.danger.withValues(alpha: 0.3)),
                          ),
                          child: const Text(
                            'Abuse Report',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.danger,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Reason for Report:',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            chat.reportReason ?? 'Violation of community safety standards',
                            style: const TextStyle(fontSize: 13, color: AppColors.danger, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        ElevatedButton.icon(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => ChatScreen(
                                  chatId: chat.id,
                                  initialConversation: chat,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.shield_outlined, size: 16),
                          label: const Text('Inspect Reported Messages'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            minimumSize: const Size(0, 36),
                          ),
                        ),
                      ],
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
