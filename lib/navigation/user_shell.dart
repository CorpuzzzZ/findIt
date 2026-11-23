import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_navigation_provider.dart';
import '../providers/auth_provider.dart';
import '../services/firestore_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../widgets/findit_app_bar.dart';
import '../screens/user/home_placeholder.dart';
import '../screens/user/matches_placeholder.dart';
import '../screens/user/post_placeholder.dart';
import '../screens/chat/chat_list_screen.dart';
import '../screens/user/profile_placeholder.dart';

class UserShell extends StatelessWidget {
  const UserShell({super.key});

  @override
  Widget build(BuildContext context) {
    final navProvider = context.watch<AppNavigationProvider>();
    final currentUser = context.watch<AuthProvider>().currentUser;
    final currentIndex = navProvider.userTabIndex;

    final List<Widget> pages = const [
      UserHomePlaceholder(),
      UserMatchesPlaceholder(),
      UserPostPlaceholder(),
      ChatListScreen(),
      UserProfilePlaceholder(),
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const FindItAppBar(
        showBrandLogo: true,
        showAdminAvatar: false,
      ),
      body: IndexedStack(
        index: currentIndex,
        children: pages,
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: AppColors.surfaceWhite,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              offset: const Offset(0, -2),
              blurRadius: 10,
            ),
          ],
        ),
        child: SafeArea(
          child: SizedBox(
            height: 64,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildNavItem(
                  context: context,
                  index: 0,
                  icon: Icons.home_outlined,
                  activeIcon: Icons.home_rounded,
                  label: 'Home',
                  isSelected: currentIndex == 0,
                ),
                _buildNavItem(
                  context: context,
                  index: 1,
                  icon: Icons.auto_awesome_outlined,
                  activeIcon: Icons.auto_awesome_rounded,
                  label: 'Matches',
                  isSelected: currentIndex == 1,
                ),
                // Center Elevated "Post" Button
                GestureDetector(
                  onTap: () => navProvider.setUserTabIndex(2),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.35),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.add_rounded,
                          color: AppColors.surfaceWhite,
                          size: 28,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Post',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: currentIndex == 2 ? FontWeight.w700 : FontWeight.w500,
                          color: currentIndex == 2 ? AppColors.primary : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                StreamBuilder<int>(
                  stream: currentUser != null
                      ? FirestoreService().streamUnreadTotalCount(currentUser.id)
                      : Stream.value(0),
                  initialData: 0,
                  builder: (context, badgeSnapshot) {
                    final unreadCount = badgeSnapshot.data ?? 0;
                    return _buildNavItem(
                      context: context,
                      index: 3,
                      icon: Icons.chat_bubble_outline_rounded,
                      activeIcon: Icons.chat_bubble_rounded,
                      label: 'Messages',
                      isSelected: currentIndex == 3,
                      badgeCount: unreadCount,
                    );
                  },
                ),
                _buildNavItem(
                  context: context,
                  index: 4,
                  icon: Icons.person_outline_rounded,
                  activeIcon: Icons.person_rounded,
                  label: 'Profile',
                  isSelected: currentIndex == 4,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required BuildContext context,
    required int index,
    required IconData icon,
    required IconData activeIcon,
    required String label,
    required bool isSelected,
    int badgeCount = 0,
  }) {
    final navProvider = context.read<AppNavigationProvider>();
    final color = isSelected ? AppColors.primary : AppColors.inactiveGrey;

    Widget iconWidget = Icon(
      isSelected ? activeIcon : icon,
      color: color,
      size: 24,
    );

    if (badgeCount > 0) {
      iconWidget = Badge.count(
        count: badgeCount,
        backgroundColor: AppColors.primary,
        child: iconWidget,
      );
    }

    return InkWell(
      onTap: () => navProvider.setUserTabIndex(index),
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            iconWidget,
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
