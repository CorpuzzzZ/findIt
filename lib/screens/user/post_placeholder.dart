import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/item_model.dart';
import '../../providers/app_navigation_provider.dart';
import '../../widgets/admin/admin_design_tokens.dart';
import '../../widgets/admin/admin_tactile.dart';
import '../post/post_item_screen.dart';

class UserPostPlaceholder extends StatelessWidget {
  const UserPostPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AdminTokens.canvas,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'What would you like to report?',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AdminTokens.textPrimary,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Choose Lost or Found. Clear photos help our matching engine connect items faster.',
              style: TextStyle(
                color: AdminTokens.textSecondary,
                fontSize: 13.5,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 20),

            _buildChoiceCard(
              context: context,
              icon: Icons.search_rounded,
              accent: AdminTokens.danger,
              tint: AdminTokens.dangerTint,
              title: 'I Lost an Item',
              subtitle:
                  'Add photos, where you last saw it, and confidential details to verify ownership.',
              onTap: () async {
                final createdDocId = await Navigator.of(context).push<String>(
                  MaterialPageRoute(
                    builder: (_) => const PostItemScreen(initialType: ItemType.lost),
                  ),
                );
                if (createdDocId != null && context.mounted) {
                  context.read<AppNavigationProvider>().setUserTabIndex(0);
                }
              },
            ),
            const SizedBox(height: 14),

            _buildChoiceCard(
              context: context,
              icon: Icons.volunteer_activism_rounded,
              accent: AdminTokens.success,
              tint: AdminTokens.successTint,
              title: 'I Found an Item',
              subtitle:
                  'Upload a photo, mark where you found it, or request turnover to the office.',
              onTap: () async {
                final createdDocId = await Navigator.of(context).push<String>(
                  MaterialPageRoute(
                    builder: (_) => const PostItemScreen(initialType: ItemType.found),
                  ),
                );
                if (createdDocId != null && context.mounted) {
                  context.read<AppNavigationProvider>().setUserTabIndex(0);
                }
              },
            ),
            const SizedBox(height: 22),

            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AdminTokens.primaryTint,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AdminTokens.primary.withValues(alpha: 0.22),
                ),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.photo_camera_outlined, color: AdminTokens.primary, size: 22),
                  SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Photos Drive Matching & Security',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: AdminTokens.primaryDeep,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Add a clear photo so owners recognize their item quickly, and keep private marks inside Confidential Details.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AdminTokens.textSecondary,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChoiceCard({
    required BuildContext context,
    required IconData icon,
    required Color accent,
    required Color tint,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return AdminTactile(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AdminTokens.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AdminTokens.border),
          boxShadow: [
            BoxShadow(
              color: AdminTokens.textPrimary.withValues(alpha: 0.03),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: tint,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: accent, size: 26),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15.5,
                      color: AdminTokens.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: AdminTokens.textSecondary,
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AdminTokens.textMuted),
          ],
        ),
      ),
    );
  }
}
