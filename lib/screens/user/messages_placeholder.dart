import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';

class UserMessagesPlaceholder extends StatelessWidget {
  const UserMessagesPlaceholder({super.key});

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
              Icon(Icons.chat_bubble_outline_rounded, size: 54, color: AppColors.primary),
              SizedBox(height: AppSpacing.md),
              Text(
                'Direct Community Chat',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textHeading),
              ),
              SizedBox(height: AppSpacing.xs),
              Text(
                'Coordinate handovers and verify item possession directly with finders and the Lost & Found office.',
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
