import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';

class AdminUsersPlaceholder extends StatelessWidget {
  const AdminUsersPlaceholder({super.key});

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
              Icon(Icons.people_outline_rounded, size: 54, color: AppColors.primary),
              SizedBox(height: AppSpacing.md),
              Text(
                'User Directory & Permissions',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textHeading),
              ),
              SizedBox(height: AppSpacing.xs),
              Text(
                'View registered students and staff, verify IDs, manage active status, and assign office staff administrator roles.',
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
