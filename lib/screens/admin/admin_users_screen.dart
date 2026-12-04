import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../models/user_model.dart';
import '../../models/audit_log_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/firestore_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/admin/admin_design_tokens.dart';
import '../../widgets/admin/admin_tactile.dart';
import '../../widgets/async_state_view.dart';

class AdminUsersPage extends StatelessWidget {
  const AdminUsersPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surfaceWhite,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: AppColors.textHeading),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text(
          'Users',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textHeading),
        ),
        centerTitle: true,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: AppColors.borderLight, height: 1),
        ),
      ),
      body: const AdminUsersScreen(),
    );
  }
}

class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _filterRole = 'all'; // 'all', 'user', 'admin'
  String _filterStatus = 'all'; // 'all', 'active', 'deactivated'

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<UserModel> _applyFilters(List<UserModel> users) {
    var filtered = users;

    // Search filter
    if (_searchQuery.isNotEmpty) {
      final query = _searchQuery.toLowerCase();
      filtered = filtered.where((u) {
        return u.fullName.toLowerCase().contains(query) ||
            u.email.toLowerCase().contains(query) ||
            (u.schoolOrCommunityId?.toLowerCase().contains(query) ?? false);
      }).toList();
    }

    // Role filter
    if (_filterRole == 'user') {
      filtered = filtered.where((u) => u.role == UserRole.user).toList();
    } else if (_filterRole == 'admin') {
      filtered = filtered.where((u) => u.role == UserRole.admin).toList();
    }

    // Status filter
    if (_filterStatus == 'active') {
      filtered = filtered.where((u) => u.isActive).toList();
    } else if (_filterStatus == 'deactivated') {
      filtered = filtered.where((u) => !u.isActive).toList();
    }

    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AdminTokens.canvas,
      child: Column(
        children: [
          // Search bar & filter row
          Container(
            color: AdminTokens.surface,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
            children: [
              // Search field
              TextField(
                controller: _searchController,
                onChanged: (v) => setState(() => _searchQuery = v),
                decoration: InputDecoration(
                  hintText: 'Search by name, email, or ID...',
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
              // Filter chips
              Row(
                children: [
                  _buildFilterChip('All', _filterRole == 'all' && _filterStatus == 'all', () {
                    setState(() { _filterRole = 'all'; _filterStatus = 'all'; });
                  }),
                  const SizedBox(width: 6),
                  _buildFilterChip('Active', _filterStatus == 'active', () {
                    setState(() => _filterStatus = _filterStatus == 'active' ? 'all' : 'active');
                  }),
                  const SizedBox(width: 6),
                  _buildFilterChip('Deactivated', _filterStatus == 'deactivated', () {
                    setState(() => _filterStatus = _filterStatus == 'deactivated' ? 'all' : 'deactivated');
                  }),
                  const SizedBox(width: 6),
                  _buildFilterChip('Admins', _filterRole == 'admin', () {
                    setState(() => _filterRole = _filterRole == 'admin' ? 'all' : 'admin');
                  }),
                ],
              ),
            ],
          ),
        ),
        const Divider(height: 1),

        // User list
        Expanded(
          child: StreamBuilder<List<UserModel>>(
            stream: _firestoreService.streamAllUsers(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Text(
                      'Error loading users:\n${snapshot.error}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.danger),
                    ),
                  ),
                );
              }

              final allUsers = snapshot.data ?? [];
              final filtered = _applyFilters(allUsers);

              if (filtered.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.person_search_rounded, size: 48, color: AppColors.inactiveGrey),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        _searchQuery.isNotEmpty ? 'No users match "$_searchQuery"' : 'No users found',
                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 14),
                      ),
                    ],
                  ),
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.all(AppSpacing.md),
                itemCount: filtered.length,
                separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
                itemBuilder: (context, index) {
                  final user = filtered[index];
                  return _UserListTile(
                    user: user,
                    onTap: () => _showUserDetailSheet(context, user),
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

  Widget _buildFilterChip(String label, bool selected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.surfaceVariant,
          borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: selected ? AppColors.surfaceWhite : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  void _showUserDetailSheet(BuildContext context, UserModel user) {
    final currentUser = context.read<AuthProvider>().currentUser;
    final isSelf = currentUser?.id == user.id;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return _UserDetailSheet(
          user: user,
          isSelf: isSelf,
          firestoreService: _firestoreService,
        );
      },
    );
  }
}

// ── User List Tile ──────────────────────────────────────────────────────

class _UserListTile extends StatelessWidget {
  final UserModel user;
  final VoidCallback onTap;

  const _UserListTile({required this.user, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return AdminTactile(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surfaceWhite,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(color: AppColors.borderLight),
        ),
        child: Row(
          children: [
            // Avatar
            CircleAvatar(
              radius: 22,
              backgroundColor: user.isActive ? AppColors.primary : AppColors.inactiveGrey,
              child: Text(
                user.initials,
                style: const TextStyle(
                  color: AppColors.surfaceWhite,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            // Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          user.fullName,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textHeading,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (user.isAdmin) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.primarySurface,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Text(
                            'Admin',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    user.email,
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (user.schoolOrCommunityId != null && user.schoolOrCommunityId!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      user.schoolOrCommunityId!,
                      style: const TextStyle(fontSize: 11, color: AppColors.inactiveGrey),
                    ),
                  ],
                ],
              ),
            ),
            // Status
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: user.isActive
                    ? AppColors.success.withValues(alpha: 0.1)
                    : AppColors.danger.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
              ),
              child: Text(
                user.isActive ? 'Active' : 'Deactivated',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: user.isActive ? AppColors.success : AppColors.danger,
                ),
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right_rounded, color: AppColors.inactiveGrey, size: 20),
          ],
        ),
      ),
    );
  }
}

// ── User Detail Bottom Sheet ────────────────────────────────────────────

class _UserDetailSheet extends StatefulWidget {
  final UserModel user;
  final bool isSelf;
  final FirestoreService firestoreService;

  const _UserDetailSheet({
    required this.user,
    required this.isSelf,
    required this.firestoreService,
  });

  @override
  State<_UserDetailSheet> createState() => _UserDetailSheetState();
}

class _UserDetailSheetState extends State<_UserDetailSheet> {
  late UserModel _user;
  bool _isTogglingStatus = false;
  bool _isChangingRole = false;

  // Activity counts
  int? _itemCount;
  int? _claimCount;

  @override
  void initState() {
    super.initState();
    _user = widget.user;
    _loadActivityCounts();
  }

  Future<void> _loadActivityCounts() async {
    final items = await widget.firestoreService.countUserItems(_user.id);
    final claims = await widget.firestoreService.countUserClaims(_user.id);
    if (mounted) {
      setState(() {
        _itemCount = items;
        _claimCount = claims;
      });
    }
  }

  Future<void> _toggleActiveStatus() async {
    // Don't allow deactivating yourself
    if (widget.isSelf) {
      _showSnackBar('You cannot deactivate your own account.');
      return;
    }

    final currentAdmin = context.read<AuthProvider>().currentUser;
    final newStatus = !_user.isActive;
    final confirmed = await _showConfirmDialog(
      title: newStatus ? 'Activate Account' : 'Deactivate Account',
      message: newStatus
          ? 'This will allow ${_user.fullName} to log in and use the platform again.'
          : 'This will prevent ${_user.fullName} from logging in. They will see "This account is deactivated. Contact the office." when they try.',
      confirmLabel: newStatus ? 'Activate' : 'Deactivate',
      isDangerous: !newStatus,
    );

    if (confirmed != true) return;

    setState(() => _isTogglingStatus = true);
    try {
      await widget.firestoreService.updateUserActiveStatus(_user.id, newStatus);

      if (currentAdmin != null) {
        await widget.firestoreService.recordAuditLog(
          adminId: currentAdmin.id,
          adminName: currentAdmin.fullName,
          action: newStatus ? AuditAction.userActivated : AuditAction.userDeactivated,
          targetId: _user.id,
          targetName: _user.fullName,
          details: 'Account status set to ${newStatus ? "Active" : "Deactivated"}',
        );
      }

      if (!mounted) return;
      setState(() {
        _user = _user.copyWith(isActive: newStatus);
        _isTogglingStatus = false;
      });
      _showSnackBar(newStatus
          ? '${_user.fullName} has been activated.'
          : '${_user.fullName} has been deactivated.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _isTogglingStatus = false);
      _showSnackBar(friendlyErrorMessage(e, fallback: 'Unable to update user status. Please try again.'));
    }
  }

  Future<void> _changeRole() async {
    if (widget.isSelf) {
      _showSnackBar('You cannot change your own role.');
      return;
    }

    final currentAdmin = context.read<AuthProvider>().currentUser;
    final newRole = _user.isAdmin ? UserRole.user : UserRole.admin;
    final confirmed = await _showConfirmDialog(
      title: 'Change Role',
      message: newRole == UserRole.admin
          ? 'Promote ${_user.fullName} to Admin? They will have access to the admin dashboard, user management, and report moderation.'
          : 'Remove admin privileges from ${_user.fullName}? They will be reverted to a standard user.',
      confirmLabel: newRole == UserRole.admin ? 'Promote to Admin' : 'Remove Admin',
      isDangerous: newRole == UserRole.user,
    );

    if (confirmed != true) return;

    setState(() => _isChangingRole = true);
    try {
      await widget.firestoreService.updateUserRole(_user.id, newRole);

      if (currentAdmin != null) {
        await widget.firestoreService.recordAuditLog(
          adminId: currentAdmin.id,
          adminName: currentAdmin.fullName,
          action: AuditAction.roleChanged,
          targetId: _user.id,
          targetName: _user.fullName,
          details: 'Role changed to ${newRole.name}',
        );
      }

      if (!mounted) return;
      setState(() {
        _user = _user.copyWith(role: newRole);
        _isChangingRole = false;
      });
      _showSnackBar(newRole == UserRole.admin
          ? '${_user.fullName} is now an Admin.'
          : '${_user.fullName} is now a standard User.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _isChangingRole = false);
      _showSnackBar(friendlyErrorMessage(e, fallback: 'Unable to change user role. Please try again.'));
    }
  }

  void _showSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  Future<bool?> _showConfirmDialog({
    required String title,
    required String message,
    required String confirmLabel,
    bool isDangerous = false,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusMd)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        content: Text(message, style: const TextStyle(fontSize: 14, height: 1.5)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: isDangerous ? AppColors.danger : AppColors.primary,
              minimumSize: const Size(0, 40),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('MMM dd, yyyy • h:mm a');

    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      minChildSize: 0.4,
      maxChildSize: 0.9,
      builder: (_, controller) {
        return Container(
          decoration: const BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusLg)),
          ),
          child: Column(
            children: [
              // Drag handle
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.inactiveGrey.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Expanded(
                child: ListView(
                  controller: controller,
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  children: [
                    // Profile header
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 32,
                          backgroundColor: _user.isActive ? AppColors.primary : AppColors.inactiveGrey,
                          child: Text(
                            _user.initials,
                            style: const TextStyle(
                              color: AppColors.surfaceWhite,
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _user.fullName,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textHeading,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _user.email,
                                style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: _user.isAdmin ? AppColors.primarySurface : AppColors.surfaceVariant,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      _user.isAdmin ? 'Admin' : 'User',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: _user.isAdmin ? AppColors.primary : AppColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: _user.isActive
                                          ? AppColors.success.withValues(alpha: 0.1)
                                          : AppColors.danger.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      _user.isActive ? 'Active' : 'Deactivated',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: _user.isActive ? AppColors.success : AppColors.danger,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    const Divider(),
                    const SizedBox(height: AppSpacing.md),

                    // Details
                    _buildInfoRow('School / Community ID', _user.schoolOrCommunityId ?? '—'),
                    _buildInfoRow('Registered', dateFormat.format(_user.createdAt)),
                    _buildInfoRow('Last Login', _user.lastLoginAt != null
                        ? dateFormat.format(_user.lastLoginAt!)
                        : 'Never'),
                    const SizedBox(height: AppSpacing.md),

                    // Activity summary
                    const Text(
                      'Activity Summary',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textHeading,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        Expanded(child: _buildStatCard(
                          'Reports',
                          _itemCount?.toString() ?? '…',
                          Icons.assignment_outlined,
                          AppColors.primary,
                        )),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(child: _buildStatCard(
                          'Claims',
                          _claimCount?.toString() ?? '…',
                          Icons.verified_outlined,
                          AppColors.warning,
                        )),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    // Admin actions
                    if (!widget.isSelf) ...[
                      const Text(
                        'Admin Actions',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textHeading,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),

                      // Toggle active status
                      SizedBox(
                        height: 46,
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _isTogglingStatus ? null : _toggleActiveStatus,
                          icon: _isTogglingStatus
                              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                              : Icon(
                                  _user.isActive ? Icons.block_rounded : Icons.check_circle_outline_rounded,
                                  color: _user.isActive ? AppColors.danger : AppColors.success,
                                  size: 20,
                                ),
                          label: Text(
                            _user.isActive ? 'Deactivate Account' : 'Activate Account',
                            style: TextStyle(
                              color: _user.isActive ? AppColors.danger : AppColors.success,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(
                              color: _user.isActive ? AppColors.danger : AppColors.success,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),

                      // Change role
                      SizedBox(
                        height: 46,
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _isChangingRole ? null : _changeRole,
                          icon: _isChangingRole
                              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                              : Icon(
                                  _user.isAdmin ? Icons.person_outline_rounded : Icons.admin_panel_settings_outlined,
                                  color: AppColors.primary,
                                  size: 20,
                                ),
                          label: Text(
                            _user.isAdmin ? 'Remove Admin Role' : 'Promote to Admin',
                            style: const TextStyle(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: AppColors.primary),
                          ),
                        ),
                      ),
                    ] else ...[
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.primarySurface,
                          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.info_outline_rounded, color: AppColors.primary, size: 20),
                            SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                'This is your account. You cannot modify your own role or status from here.',
                                style: TextStyle(fontSize: 12, color: AppColors.primaryDark),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.lg),

                    // Audit Trail / Admin Activity View
                    const Text(
                      'Admin Audit Trail & History',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textHeading,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    const Text(
                      'Administrative actions recorded regarding this account:',
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: AppSpacing.sm),

                    StreamBuilder<List<AuditLogModel>>(
                      stream: widget.firestoreService.streamAuditLogs(targetId: _user.id),
                      builder: (context, auditSnap) {
                        if (auditSnap.connectionState == ConnectionState.waiting) {
                          return const Center(child: Padding(
                            padding: EdgeInsets.all(AppSpacing.sm),
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ));
                        }

                        final logs = auditSnap.data ?? [];
                        if (logs.isEmpty) {
                          return Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(AppSpacing.md),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceWhite,
                              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                              border: Border.all(color: AppColors.borderLight),
                            ),
                            child: const Text(
                              'No administrative actions recorded for this user yet.',
                              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                              textAlign: TextAlign.center,
                            ),
                          );
                        }

                        return Column(
                          children: logs.map((log) {
                            return Container(
                              margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                              padding: const EdgeInsets.all(AppSpacing.sm),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceWhite,
                                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                                border: Border.all(color: AppColors.borderLight),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(Icons.history_rounded, size: 16, color: AppColors.primary),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          log.action.displayName,
                                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textHeading),
                                        ),
                                        Text(
                                          'By ${log.adminName} • ${DateFormat("MMM dd, yyyy • h:mm a").format(log.createdAt)}',
                                          style: const TextStyle(fontSize: 11, color: AppColors.inactiveGrey),
                                        ),
                                        if (log.details != null && log.details!.isNotEmpty)
                                          Padding(
                                            padding: const EdgeInsets.only(top: 2),
                                            child: Text(
                                              log.details!,
                                              style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: AppColors.textSecondary),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        );
                      },
                    ),
                    const SizedBox(height: AppSpacing.lg),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.textHeading,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(String title, String count, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
              Icon(icon, color: color, size: 20),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(count, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: color)),
        ],
      ),
    );
  }
}
