import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/audit_log_model.dart';
import '../../models/item_model.dart';
import '../../models/message_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/firestore_service.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/admin/admin_celebration_overlay.dart';
import '../../widgets/admin/admin_design_tokens.dart';
import '../../widgets/admin/admin_tactile.dart';
import '../../widgets/app_image.dart';
import '../../widgets/async_state_view.dart';
import '../../widgets/serial_badge.dart';
import '../../widgets/turnover_progress_card.dart';
import '../chat/chat_screen.dart';
import '../items/item_details_screen.dart';

class AdminReportsScreen extends StatefulWidget {
  const AdminReportsScreen({super.key});

  @override
  State<AdminReportsScreen> createState() => _AdminReportsScreenState();
}

class _AdminReportsScreenState extends State<AdminReportsScreen>
    with SingleTickerProviderStateMixin {
  final FirestoreService _firestoreService = FirestoreService();
  final TextEditingController _searchController = TextEditingController();
  late TabController _tabController;
  String _searchQuery = '';
  String _selectedStatusFilter = 'All';

  final List<String> _statusFilters = [
    'All',
    'Reported',
    'Possible match',
    'Claimed',
    'Verified — awaiting claim',
    'Returned',
    'Closed',
    'Flagged',
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  List<ItemModel> _applyFilters(List<ItemModel> items, int tabIndex) {
    var filtered = items;

    if (tabIndex == 1) {
      filtered = filtered
          .where((item) => item.isFlagged || item.status == ItemStatus.flagged)
          .toList();
    } else if (tabIndex == 2) {
      filtered = filtered.where((item) => item.isLost).toList();
    } else if (tabIndex == 3) {
      filtered = filtered.where((item) => item.isFound).toList();
    }

    if (_selectedStatusFilter != 'All') {
      filtered = filtered
          .where((item) => item.status.displayName == _selectedStatusFilter)
          .toList();
    }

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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Remove Post (Moderation)',
          style: TextStyle(fontWeight: FontWeight.w700, color: AdminTokens.danger),
        ),
        content: Text(
          'Are you sure you want to remove "${item.title}"?\n\n'
          'This permanently deletes the post from Firestore and community feeds.',
          style: const TextStyle(fontSize: 14, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AdminTokens.danger,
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
          SnackBar(
            content: Text(friendlyErrorMessage(e, fallback: 'Unable to remove post. Please try again.')),
            backgroundColor: AdminTokens.danger,
          ),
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
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text(
            'Flag for Moderation',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Enter reason for placing this post into the moderation queue:',
                style: TextStyle(fontSize: 13, color: AdminTokens.textSecondary),
              ),
              const SizedBox(height: 10),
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
                backgroundColor: AdminTokens.danger,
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
          SnackBar(
            content: Text(friendlyErrorMessage(e, fallback: 'Unable to flag post. Please try again.')),
            backgroundColor: AdminTokens.danger,
          ),
        );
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Verify Surrendered Item',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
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
              backgroundColor: AdminTokens.teal,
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
        AdminCelebrationFeedback.show(
          context,
          title: 'Item Verified at Office',
          subtitle: '"${item.title}" is now listed in Ready to claim.',
          color: AdminTokens.teal,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(friendlyErrorMessage(e, fallback: 'Unable to verify item. Please try again.')),
            backgroundColor: AdminTokens.danger,
          ),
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
          SnackBar(
            content: Text(friendlyErrorMessage(e, fallback: 'Unable to restore post. Please try again.')),
            backgroundColor: AdminTokens.danger,
          ),
        );
      }
    }
  }

  Color _statusColor(ItemModel item) {
    if (item.isFlagged || item.status == ItemStatus.flagged) return AdminTokens.danger;
    switch (item.status) {
      case ItemStatus.reported:
        return AdminTokens.primary;
      case ItemStatus.possibleMatch:
        return AdminTokens.purple;
      case ItemStatus.claimed:
        return AdminTokens.warning;
      case ItemStatus.verified:
      case ItemStatus.verifiedAwaitingClaim:
        return AdminTokens.teal;
      case ItemStatus.returned:
      case ItemStatus.closed:
        return AdminTokens.success;
      case ItemStatus.flagged:
        return AdminTokens.danger;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AdminTokens.canvas,
      child: Column(
        children: [
          Container(
            color: AdminTokens.surface,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  onChanged: (val) => setState(() => _searchQuery = val.trim()),
                  decoration: InputDecoration(
                    hintText: 'Search reports or serial (e.g. FND-2026-0001)...',
                    hintStyle: const TextStyle(fontSize: 13, color: AdminTokens.textMuted),
                    prefixIcon: const Icon(Icons.search_rounded, size: 20, color: AdminTokens.textMuted),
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
                const SizedBox(height: 10),
                TabBar(
                  controller: _tabController,
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  labelColor: AdminTokens.primary,
                  unselectedLabelColor: AdminTokens.textMuted,
                  labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  indicatorColor: AdminTokens.primary,
                  indicatorSize: TabBarIndicatorSize.label,
                  dividerColor: Colors.transparent,
                  tabs: const [
                    Tab(text: 'All'),
                    Tab(text: 'Flagged'),
                    Tab(text: 'Abuse'),
                    Tab(text: 'Lost'),
                    Tab(text: 'Found'),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 30,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _statusFilters.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 6),
                    itemBuilder: (context, index) {
                      final status = _statusFilters[index];
                      final isSelected = _selectedStatusFilter == status;
                      return GestureDetector(
                        onTap: () => setState(() => _selectedStatusFilter = status),
                        child: AnimatedContainer(
                          duration: AdminMotion.reduceMotion(context)
                              ? Duration.zero
                              : AdminMotion.pressDuration,
                          curve: AdminMotion.easeOut,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AdminTokens.primary
                                : AdminTokens.surfaceSubtle,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            status,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                              color: isSelected ? Colors.white : AdminTokens.textSecondary,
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
          const Divider(height: 1, color: AdminTokens.border),
          Expanded(
            child: StreamBuilder<List<ItemModel>>(
              stream: _firestoreService.streamAdminReports(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Text(
                        'Error loading reports: ${snapshot.error}',
                        style: const TextStyle(color: AdminTokens.danger),
                      ),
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
      ),
    );
  }

  Widget _buildTabList(List<ItemModel> allReports, int tabIndex) {
    final filtered = _applyFilters(allReports, tabIndex);

    if (filtered.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.inventory_2_outlined, size: 42, color: AdminTokens.textMuted),
              const SizedBox(height: 10),
              Text(
                tabIndex == 1 ? 'No flagged posts in queue' : 'No matching reports',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AdminTokens.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Adjust filters or search terms to see more items.',
                style: TextStyle(fontSize: 12, color: AdminTokens.textSecondary),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: filtered.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) => _buildReportCard(filtered[index]),
    );
  }

  Widget _buildReportCard(ItemModel item) {
    final color = _statusColor(item);
    final statusLabel = item.isFlagged ? 'Flagged' : item.status.displayName;
    final holderText = item.isFound
        ? (item.isHoldingOffice ? 'At the office' : 'With finder')
        : 'Lost report';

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
          border: Border.all(
            color: item.isFlagged
                ? AdminTokens.danger.withValues(alpha: 0.4)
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
                    color: item.isLost ? AdminTokens.dangerTint : AdminTokens.primaryTint,
                    child: item.photoUrls.isNotEmpty
                        ? AppImage(
                            url: item.photoUrls.first,
                            fit: BoxFit.cover,
                            errorWidget: Icon(
                              item.isLost ? Icons.search_rounded : Icons.inventory_2_outlined,
                              color: item.isLost ? AdminTokens.danger : AdminTokens.primary,
                            ),
                          )
                        : Icon(
                            item.isLost ? Icons.search_rounded : Icons.inventory_2_outlined,
                            color: item.isLost ? AdminTokens.danger : AdminTokens.primary,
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
                          AdminStatusChip(label: statusLabel, color: color),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${item.isFound ? 'FOUND' : 'LOST'} • ${item.location} • $holderText',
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
                              'By ${item.userName ?? 'Community Member'}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AdminTokens.textMuted,
                              ),
                            ),
                          ),
                          AdminWaitingBadge(since: item.createdAt),
                        ],
                      ),
                      if (item.isFound && (item.serialNumber?.isNotEmpty ?? false)) ...[
                        const SizedBox(height: 6),
                        SerialBadge(serialNumber: item.serialNumber, compact: true),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            if (item.isFlagged && (item.flagReason?.isNotEmpty ?? false)) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: AdminTokens.dangerTint.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Flag reason: ${item.flagReason}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AdminTokens.danger,
                  ),
                ),
              ),
            ],
            if (item.turnoverStatus != null) ...[
              const SizedBox(height: 10),
              TurnoverProgressCard(status: item.turnoverStatus!),
            ],
            const SizedBox(height: 8),
            const Divider(height: 1, color: AdminTokens.border),
            const SizedBox(height: 4),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 4,
              children: [
                if (item.isFound &&
                    !item.isFlagged &&
                    (item.status == ItemStatus.reported ||
                        item.status == ItemStatus.possibleMatch))
                  TextButton.icon(
                    onPressed: () => _handleVerifyAtOffice(item),
                    icon: const Icon(Icons.verified_user_outlined, size: 15, color: AdminTokens.teal),
                    label: const Text(
                      'Verify at Office',
                      style: TextStyle(fontSize: 12, color: AdminTokens.teal, fontWeight: FontWeight.w700),
                    ),
                  ),
                if (item.isFlagged)
                  TextButton.icon(
                    onPressed: () => _handleUnflag(item),
                    icon: const Icon(Icons.check_rounded, size: 15, color: AdminTokens.success),
                    label: const Text('Resolve Flag', style: TextStyle(fontSize: 12, color: AdminTokens.success)),
                  )
                else
                  TextButton.icon(
                    onPressed: () => _handleFlagDialog(item),
                    icon: const Icon(Icons.flag_outlined, size: 15, color: AdminTokens.warning),
                    label: const Text('Flag', style: TextStyle(fontSize: 12, color: AdminTokens.warning)),
                  ),
                TextButton.icon(
                  onPressed: () => _handleRemovePost(item),
                  icon: const Icon(Icons.delete_outline_rounded, size: 15, color: AdminTokens.danger),
                  label: const Text('Remove', style: TextStyle(fontSize: 12, color: AdminTokens.danger)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAbuseReportsList() {
    return StreamBuilder<List<ChatConversationModel>>(
      stream: _firestoreService.streamAdminReportedConversations(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Text(
                'Error loading abuse reports: ${snapshot.error}',
                style: const TextStyle(color: AdminTokens.danger),
              ),
            ),
          );
        }

        final reportedChats = snapshot.data ?? [];

        if (reportedChats.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.shield_outlined, size: 42, color: AdminTokens.success),
                  SizedBox(height: 10),
                  Text(
                    'No reported chats',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AdminTokens.textPrimary,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Private messages remain encrypted/hidden unless flagged for abuse.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: AdminTokens.textSecondary),
                  ),
                ],
              ),
            ),
          );
        }

        final dateFormat = DateFormat('MMM dd, h:mm a');
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: reportedChats.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final chat = reportedChats[index];
            final participants = chat.participantNames.values.join(' ↔ ');
            return AdminTactile(
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ChatScreen(
                      chatId: chat.id,
                      initialConversation: chat,
                    ),
                  ),
                );
              },
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AdminTokens.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AdminTokens.warning.withValues(alpha: 0.4)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            participants.isNotEmpty ? participants : 'Reported Chat',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AdminTokens.textPrimary,
                            ),
                          ),
                        ),
                        const AdminStatusChip(
                          label: 'Abuse Flag',
                          color: AdminTokens.warning,
                          icon: Icons.warning_amber_rounded,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Reason: ${chat.reportReason ?? 'Unspecified'}',
                      style: const TextStyle(fontSize: 12.5, color: AdminTokens.danger, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      chat.reportedAt != null
                          ? 'Reported ${dateFormat.format(chat.reportedAt!)}'
                          : 'Reported chat',
                      style: const TextStyle(fontSize: 11.5, color: AdminTokens.textMuted),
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
