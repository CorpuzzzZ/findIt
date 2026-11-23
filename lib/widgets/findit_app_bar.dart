import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/app_navigation_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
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
                Text(
                  title ?? 'FindIt',
                  style: const TextStyle(
                    color: AppColors.textHeading,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
              ],
            )
          : Text(
              title ?? '',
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
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Account settings selected')),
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
