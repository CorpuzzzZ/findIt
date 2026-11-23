import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../models/audit_log_model.dart';
import '../../services/firestore_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';

class AdminAuditLogScreen extends StatefulWidget {
  final String? filterUserId;
  final String? filterUserName;

  const AdminAuditLogScreen({
    super.key,
    this.filterUserId,
    this.filterUserName,
  });

  @override
  State<AdminAuditLogScreen> createState() => _AdminAuditLogScreenState();
}

class _AdminAuditLogScreenState extends State<AdminAuditLogScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  String _selectedCategory = 'All'; // 'All', 'Users', 'Posts', 'Claims'
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  IconData _getActionIcon(AuditAction action) {
    switch (action) {
      case AuditAction.userDeactivated:
        return Icons.person_off_outlined;
      case AuditAction.userActivated:
        return Icons.person_add_alt_1_outlined;
      case AuditAction.roleChanged:
        return Icons.swap_horiz_rounded;
      case AuditAction.postRemoved:
        return Icons.delete_outline_rounded;
      case AuditAction.postFlagged:
        return Icons.flag_outlined;
      case AuditAction.postUnflagged:
        return Icons.outlined_flag_rounded;
      case AuditAction.claimVerified:
        return Icons.verified_outlined;
      case AuditAction.claimRejected:
        return Icons.cancel_outlined;
    }
  }

  Color _getActionColor(AuditAction action) {
    switch (action) {
      case AuditAction.userDeactivated:
        return AppColors.danger;
      case AuditAction.userActivated:
        return AppColors.success;
      case AuditAction.roleChanged:
        return AppColors.warning;
      case AuditAction.postRemoved:
        return AppColors.danger;
      case AuditAction.postFlagged:
        return AppColors.warning;
      case AuditAction.postUnflagged:
        return AppColors.success;
      case AuditAction.claimVerified:
        return AppColors.success;
      case AuditAction.claimRejected:
        return AppColors.danger;
    }
  }

  bool _matchesCategory(AuditAction action) {
    if (_selectedCategory == 'All') return true;
    if (_selectedCategory == 'Users') {
      return action == AuditAction.userActivated ||
          action == AuditAction.userDeactivated ||
          action == AuditAction.roleChanged;
    }
    if (_selectedCategory == 'Posts') {
      return action == AuditAction.postRemoved ||
          action == AuditAction.postFlagged ||
          action == AuditAction.postUnflagged;
    }
    if (_selectedCategory == 'Claims') {
      return action == AuditAction.claimVerified ||
          action == AuditAction.claimRejected;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('MMM dd, yyyy • h:mm a');

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          widget.filterUserName != null
              ? 'Activity: ${widget.filterUserName}'
              : 'Audit Log & History',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: Column(
        children: [
          // Filter Chips & Search Bar (if not filtered by specific user)
          if (widget.filterUserId == null) ...[
            Container(
              color: AppColors.surfaceWhite,
              padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.sm),
              child: Column(
                children: [
                  TextField(
                    controller: _searchController,
                    onChanged: (v) => setState(() => _searchQuery = v.trim().toLowerCase()),
                    decoration: InputDecoration(
                      hintText: 'Search audit records by admin or target...',
                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 18),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                            )
                          : null,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      fillColor: AppColors.background,
                      filled: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: AppColors.borderLight),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: AppColors.borderLight),
                      ),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: ['All', 'Users', 'Posts', 'Claims'].map((cat) {
                        final isSelected = _selectedCategory == cat;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(cat),
                            selected: isSelected,
                            onSelected: (selected) {
                              if (selected) setState(() => _selectedCategory = cat);
                            },
                            selectedColor: AppColors.primary,
                            labelStyle: TextStyle(
                              color: isSelected ? Colors.white : AppColors.textSecondary,
                              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                              fontSize: 12,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
          ],

          // Streamed Audit Logs
          Expanded(
            child: StreamBuilder<List<AuditLogModel>>(
              stream: _firestoreService.streamAuditLogs(
                targetId: widget.filterUserId,
              ),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Text('Error: ${snapshot.error}', style: const TextStyle(color: AppColors.danger)),
                  );
                }

                var logs = snapshot.data ?? [];

                // Filter by category
                logs = logs.where((l) => _matchesCategory(l.action)).toList();

                // Filter by search query
                if (_searchQuery.isNotEmpty) {
                  logs = logs.where((l) {
                    final adminMatch = l.adminName.toLowerCase().contains(_searchQuery);
                    final targetMatch = l.targetName.toLowerCase().contains(_searchQuery);
                    final actionMatch = l.action.displayName.toLowerCase().contains(_searchQuery);
                    final detailsMatch = l.details?.toLowerCase().contains(_searchQuery) ?? false;
                    return adminMatch || targetMatch || actionMatch || detailsMatch;
                  }).toList();
                }

                if (logs.isEmpty) {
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
                            child: const Icon(Icons.history_toggle_off_rounded, size: 48, color: AppColors.inactiveGrey),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          const Text(
                            'No Audit Records Found',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textHeading),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Administrative actions like user deactivations, role updates, post removals, and claim verifications will be logged here in real time.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  itemCount: logs.length,
                  itemBuilder: (context, index) {
                    final log = logs[index];
                    final color = _getActionColor(log.action);
                    final icon = _getActionIcon(log.action);

                    return Card(
                      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                      elevation: 0,
                      color: AppColors.surfaceWhite,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                        side: BorderSide(color: AppColors.borderLight),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.12),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(icon, color: color, size: 20),
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        log.action.displayName,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                          color: color,
                                        ),
                                      ),
                                      Text(
                                        dateFormat.format(log.createdAt),
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppColors.inactiveGrey,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    'Admin: ${log.adminName}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textHeading,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Target: ${log.targetName}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  if (log.details != null && log.details!.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: AppColors.background,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        log.details!,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontStyle: FontStyle.italic,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
