import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';

class AdminReportsPlaceholder extends StatelessWidget {
  const AdminReportsPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.xl),
          decoration: BoxDecoration(
            color: AppColors.surfaceWhite,
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            border: Border.all(color: AppColors.borderLight),
          ),
          child: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.assignment_outlined, size: 54, color: AppColors.primary),
              SizedBox(height: AppSpacing.md),
              Text(
                'Reports Management',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textHeading),
              ),
              SizedBox(height: AppSpacing.xs),
              Text(
                'Comprehensive list of all Lost and Found reports submitted across the community with moderation controls and status toggles.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
