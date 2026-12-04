import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/user_model.dart';
import '../providers/auth_provider.dart';
import '../providers/app_navigation_provider.dart';
import '../screens/admin/admin_audit_log_screen.dart';
import '../screens/admin/admin_users_screen.dart';
import '../services/firestore_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'admin/admin_gamification.dart';
import 'notification_bell_button.dart';

class FindItAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String? title;
  final bool showBrandLogo;
  final bool showBackButton;
  final bool showAdminAvatar;
  final List<Widget>? customActions;

  const FindItAppBar({
    super.key,
    this.title,
    this.showBrandLogo = true,
    this.showBackButton = false,
    this.showAdminAvatar = false,
    this.customActions,
  });

  @override
  Size get preferredSize => const Size.fromHeight(60.0);

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final user = authProvider.currentUser;
    final initials = user?.initials.isNotEmpty == true ? user!.initials : (authProvider.isAdmin ? 'OA' : 'U');

    return AppBar(
      backgroundColor: AppColors.surfaceWhite,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      leadingWidth: showBackButton ? 48 : null,
      leading: showBackButton
          ? IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.textHeading, size: 20),
              onPressed: () => Navigator.of(context).maybePop(),
            )
          : null,
      title: showBrandLogo
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: AppColors.primaryDark,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  ),
                  child: const Icon(
                    Icons.search_rounded,
                    color: AppColors.surfaceWhite,
                    size: 20,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Flexible(
                  child: Text(
                    title ?? 'FindIt',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textHeading,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
              ],
            )
          : Text(
              title ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textHeading,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
      actions: [
        ...?customActions,
        const NotificationBellButton(),
        if (showAdminAvatar) ...[
          const SizedBox(width: AppSpacing.xs),
          PopupMenuButton<String>(
            offset: const Offset(0, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            ),
            icon: CircleAvatar(
              radius: 17,
              backgroundColor: AppColors.primary,
              child: Text(
                initials,
                style: const TextStyle(
                  color: AppColors.surfaceWhite,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            onSelected: (value) {
              if (value == 'account_settings') {
                if (user?.role == UserRole.user) {
                  context.read<AppNavigationProvider>().setUserTabIndex(4);
                } else {
                  showDialog(
                    context: context,
                    builder: (ctx) {
                      final schoolId = user?.schoolOrCommunityId;

                      return AlertDialog(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusMd)),
                        title: const Text('Account Profile', style: TextStyle(fontWeight: FontWeight.w700)),
                        content: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 24,
                                  backgroundColor: AppColors.primary,
                                  child: Text(
                                    initials,
                                    style: const TextStyle(color: AppColors.surfaceWhite, fontWeight: FontWeight.bold),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.md),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        user?.fullName.isNotEmpty == true ? user!.fullName : 'Office Admin',
                                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                                      ),
                                      Text(
                                        user?.email.isNotEmpty == true ? user!.email : 'admin@findit.org',
                                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.md),
                            const Divider(),
                            const SizedBox(height: AppSpacing.xs),
                            Row(
                              children: [
                                const Text('Role: ', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                                Text(user?.role.name.toUpperCase() ?? 'ADMIN',
                                    style: const TextStyle(fontSize: 13, color: AppColors.primary, fontWeight: FontWeight.w700)),
                              ],
                            ),
                            if (schoolId != null && schoolId.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  const Text('Staff/Office ID: ', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                                  Text(schoolId, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                                ],
                              ),
                            ],
                          ],
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(ctx).pop(),
                            child: const Text('Close'),
                          ),
                        ],
                      );
                    },
                  );
                }
              } else if (value == 'badges') {
                showLiveAdminBadgesSheet(context, FirestoreService());
              } else if (value == 'users') {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AdminUsersPage()),
                );
              } else if (value == 'audit_log') {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AdminAuditLogScreen()),
                );
              } else if (value == 'messages') {
                context.read<AppNavigationProvider>().setAdminTabIndex(4);
              } else if (value == 'logout') {
                authProvider.signOut();
                Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem<String>(
                value: 'header',
                enabled: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user?.fullName.isNotEmpty == true ? user!.fullName : 'Office Admin',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textHeading,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      user?.email.isNotEmpty == true ? user!.email : 'admin@findit.org',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                    const Divider(height: 16),
                  ],
                ),
              ),
              const PopupMenuItem<String>(
                value: 'account_settings',
                child: Row(
                  children: [
                    Icon(Icons.settings_outlined, size: 20, color: AppColors.textHeading),
                    SizedBox(width: AppSpacing.sm),
                    Text('Account settings'),
                  ],
                ),
              ),
              const PopupMenuItem<String>(
                value: 'badges',
                child: Row(
                  children: [
                    Icon(Icons.workspace_premium_outlined, size: 20, color: AppColors.primary),
                    SizedBox(width: AppSpacing.sm),
                    Text('Office badges'),
                  ],
                ),
              ),
              const PopupMenuItem<String>(
                value: 'users',
                child: Row(
                  children: [
                    Icon(Icons.people_outline_rounded, size: 20, color: AppColors.textHeading),
                    SizedBox(width: AppSpacing.sm),
                    Text('Users'),
                  ],
                ),
              ),
              const PopupMenuItem<String>(
                value: 'audit_log',
                child: Row(
                  children: [
                    Icon(Icons.history_rounded, size: 20, color: AppColors.textHeading),
                    SizedBox(width: AppSpacing.sm),
                    Text('Audit log'),
                  ],
                ),
              ),
              const PopupMenuItem<String>(
                value: 'messages',
                child: Row(
                  children: [
                    Icon(Icons.chat_bubble_outline_rounded, size: 20, color: AppColors.textHeading),
                    SizedBox(width: AppSpacing.sm),
                    Text('Messages'),
                  ],
                ),
              ),
              const PopupMenuItem<String>(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout_rounded, size: 20, color: AppColors.danger),
                    SizedBox(width: AppSpacing.sm),
                    Text('Log out', style: TextStyle(color: AppColors.danger)),
                  ],
                ),
              ),
            ],
          ),
        ],
        const SizedBox(width: AppSpacing.sm),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1.0),
        child: Container(
          color: AppColors.borderLight,
          height: 1.0,
        ),
      ),
    );
  }
}
