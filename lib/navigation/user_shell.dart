import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_navigation_provider.dart';
import '../providers/auth_provider.dart';
import '../screens/chat/chat_list_screen.dart';
import '../screens/user/home_placeholder.dart';
import '../screens/user/matches_placeholder.dart';
import '../screens/user/post_placeholder.dart';
import '../screens/user/profile_placeholder.dart';
import '../services/firestore_service.dart';
import '../widgets/admin/admin_design_tokens.dart';
import '../widgets/findit_app_bar.dart';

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
      backgroundColor: AdminTokens.canvas,
      appBar: const FindItAppBar(
        showBrandLogo: true,
        showAdminAvatar: false,
      ),
      body: IndexedStack(
        index: currentIndex,
        children: pages,
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AdminTokens.surface,
          border: Border(
            top: BorderSide(color: AdminTokens.border, width: 1),
          ),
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
                      AnimatedScale(
                        scale: currentIndex == 2 ? 1.05 : 1.0,
                        duration: AdminMotion.reduceMotion(context)
                            ? Duration.zero
                            : AdminMotion.pressDuration,
                        curve: AdminMotion.easeOut,
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: AdminTokens.primary,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: AdminTokens.primary.withValues(alpha: 0.3),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.add_rounded,
                            color: Colors.white,
                            size: 26,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Post',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight:
                              currentIndex == 2 ? FontWeight.w700 : FontWeight.w500,
                          color: currentIndex == 2
                              ? AdminTokens.primary
                              : AdminTokens.textMuted,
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
    final color = isSelected ? AdminTokens.primary : AdminTokens.textMuted;

    Widget iconWidget = Icon(
      isSelected ? activeIcon : icon,
      color: color,
      size: 21,
    );

    if (badgeCount > 0) {
      iconWidget = Badge.count(
        count: badgeCount,
        backgroundColor: AdminTokens.primary,
        child: iconWidget,
      );
    }

    return InkWell(
      onTap: () => navProvider.setUserTabIndex(index),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: AdminMotion.reduceMotion(context)
                  ? Duration.zero
                  : AdminMotion.pressDuration,
              curve: AdminMotion.easeOut,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
              decoration: BoxDecoration(
                color: isSelected ? AdminTokens.primaryTint : Colors.transparent,
                borderRadius: BorderRadius.circular(999),
              ),
              child: iconWidget,
            ),
            const SizedBox(height: 2),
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
