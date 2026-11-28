import 'package:flutter/material.dart';
import '../models/claim_model.dart';
import '../screens/claims/claim_details_screen.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Displays the status of an active claim (Pending review or Verified) in place
/// of the Claim button when the user has already submitted a claim for an item.
class ClaimStatusBanner extends StatelessWidget {
  final ClaimModel claim;

  const ClaimStatusBanner({super.key, required this.claim});

  @override
  Widget build(BuildContext context) {
    final isVerified = claim.status == ClaimStatus.verified;
    final statusColor = isVerified ? AppColors.success : AppColors.warning;
    final statusIcon = isVerified ? Icons.verified_rounded : Icons.hourglass_top_rounded;

    return InkWell(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ClaimDetailsScreen(
              claimId: claim.id,
              initialClaim: claim,
            ),
          ),
        );
      },
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 14,
        ),
        decoration: BoxDecoration(
          color: statusColor.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(color: statusColor.withValues(alpha: 0.4)),
        ),
        child: Row(
          children: [
            Icon(statusIcon, color: statusColor, size: 20),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                'Claim submitted — ${claim.status.displayName}',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: statusColor,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Icon(Icons.chevron_right_rounded, color: statusColor, size: 20),
          ],
        ),
      ),
    );
  }
}
