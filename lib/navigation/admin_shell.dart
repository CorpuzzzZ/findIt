import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/item_model.dart';
import '../providers/app_navigation_provider.dart';
import '../widgets/admin/admin_design_tokens.dart';
import '../widgets/findit_app_bar.dart';
import '../screens/admin/home_placeholder.dart';
import '../screens/admin/admin_reports_screen.dart';
import '../screens/admin/admin_claims_screen.dart';
import '../screens/admin/admin_messages_screen.dart';
import '../screens/post/post_item_screen.dart';

class AdminShell extends StatelessWidget {
  const AdminShell({super.key});

  @override
  Widget build(BuildContext context) {
    final navProvider = context.watch<AppNavigationProvider>();
    final currentIndex = navProvider.adminTabIndex;

    final List<Widget> pages = [
      const AdminHomePlaceholder(),
      const AdminReportsScreen(),
      const AdminClaimsScreen(),
      const SizedBox.shrink(), // Post opens via push route
      const AdminMessagesScreen(),
    ];

    return Scaffold(
      backgroundColor: AdminTokens.canvas,
      appBar: const FindItAppBar(
        showBrandLogo: true,
        showAdminAvatar: true,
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
                  icon: Icons.dashboard_outlined,
                  activeIcon: Icons.dashboard_rounded,
                  label: 'Home',
                  isSelected: currentIndex == 0,
                ),
                _buildNavItem(
                  context: context,
                  index: 1,
                  icon: Icons.inventory_2_outlined,
                  activeIcon: Icons.inventory_2_rounded,
                  label: 'Reports',
                  isSelected: currentIndex == 1,
                ),
                _buildNavItem(
                  context: context,
                  index: 2,
                  icon: Icons.verified_outlined,
                  activeIcon: Icons.verified_rounded,
                  label: 'Claims',
                  isSelected: currentIndex == 2,
                ),
                _buildNavItem(
                  context: context,
                  index: 3,
                  icon: Icons.add_box_outlined,
                  activeIcon: Icons.add_box_rounded,
                  label: 'Post',
                  isSelected: false,
                  onTapOverride: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const PostItemScreen(
                          initialType: ItemType.found,
                          adminFoundOnly: true,
                        ),
                      ),
                    );
                  },
                ),
                _buildNavItem(
                  context: context,
                  index: 4,
                  icon: Icons.chat_bubble_outline_rounded,
                  activeIcon: Icons.chat_bubble_rounded,
                  label: 'Messages',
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
    VoidCallback? onTapOverride,
  }) {
    final navProvider = context.read<AppNavigationProvider>();
    final color = isSelected ? AdminTokens.primary : AdminTokens.textMuted;

    return InkWell(
      onTap: onTapOverride ?? () => navProvider.setAdminTabIndex(index),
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
              child: Icon(
                isSelected ? activeIcon : icon,
                color: color,
                size: 21,
              ),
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
