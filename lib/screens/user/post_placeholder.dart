import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/item_model.dart';
import '../../providers/app_navigation_provider.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../post/post_item_screen.dart';

class UserPostPlaceholder extends StatelessWidget {
  const UserPostPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'What would you like to report?',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.textHeading,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          const Text(
            'Select whether you lost personal property or found an unattended item on campus.',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: AppSpacing.lg),

          // Option 1: Report Lost
          InkWell(
            onTap: () async {
              final createdDocId = await Navigator.of(context).push<String>(
                MaterialPageRoute(
                  builder: (_) => const PostItemScreen(initialType: ItemType.lost),
                ),
              );
              if (createdDocId != null && context.mounted) {
                // Switch to Home feed so user immediately sees their newly posted item!
                context.read<AppNavigationProvider>().setUserTabIndex(0);
              }
            },
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.surfaceWhite,
                borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                border: Border.all(color: AppColors.borderLight),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: AppColors.danger.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    ),
                    child: const Icon(Icons.search_rounded, color: AppColors.danger, size: 28),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('I Lost an Item', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                        SizedBox(height: 2),
                        Text(
                          'Publish a lost report with description, confidential identifying details, and date',
                          style: TextStyle(color: AppColors.textSecondary, fontSize: 12, height: 1.3),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.arrow_forward_ios_rounded, color: AppColors.inactiveGrey, size: 16),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Option 2: Report Found
          InkWell(
            onTap: () async {
              final createdDocId = await Navigator.of(context).push<String>(
                MaterialPageRoute(
                  builder: (_) => const PostItemScreen(initialType: ItemType.found),
                ),
              );
              if (createdDocId != null && context.mounted) {
                // Switch to Home feed so user immediately sees their newly posted item!
                context.read<AppNavigationProvider>().setUserTabIndex(0);
              }
            },
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.surfaceWhite,
                borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                border: Border.all(color: AppColors.borderLight),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    ),
                    child: const Icon(Icons.volunteer_activism_rounded, color: AppColors.success, size: 28),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('I Found an Item', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                        SizedBox(height: 2),
                        Text(
                          'Upload photo, report where found, and indicate if deposited at office desk',
                          style: TextStyle(color: AppColors.textSecondary, fontSize: 12, height: 1.3),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.arrow_forward_ios_rounded, color: AppColors.inactiveGrey, size: 16),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),

          // Guidance Card
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.primarySurface,
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.security_rounded, color: AppColors.primary, size: 22),
                SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Ownership Protection System',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.primaryDark),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'To prevent fraudulent claims, keep private marks, serial numbers, and lock passcodes inside the Confidential Details field during reporting.',
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.4),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
