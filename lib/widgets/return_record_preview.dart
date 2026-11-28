import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/claim_model.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'app_image.dart';

/// Compact return record summary (return date + evidence photo thumbnail)
/// displayed on returned claim cards in My Claims and Claims to Review.
class ReturnRecordPreview extends StatelessWidget {
  final ClaimModel claim;

  const ReturnRecordPreview({super.key, required this.claim});

  @override
  Widget build(BuildContext context) {
    final returnDate = claim.returnedAt ?? claim.updatedAt ?? claim.createdAt;
    final formattedDate = DateFormat('MMM d, y • h:mm a').format(returnDate);
    final hasPhoto =
        claim.returnEvidencePhotoUrl != null && claim.returnEvidencePhotoUrl!.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: const Color(0xFF0D9488).withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        border: Border.all(color: const Color(0xFF0D9488).withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          if (hasPhoto) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                width: 44,
                height: 44,
                child: AppImage(
                  url: claim.returnEvidencePhotoUrl!,
                  fit: BoxFit.cover,
                  errorWidget: const Icon(
                    Icons.broken_image_rounded,
                    size: 18,
                    color: AppColors.inactiveGrey,
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
          ] else ...[
            const Icon(
              Icons.assignment_turned_in_rounded,
              size: 18,
              color: Color(0xFF0D9488),
            ),
            const SizedBox(width: AppSpacing.sm),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Returned & Case Closed',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F766E),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  'Returned on $formattedDate',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (claim.handoverLocation != null &&
                    claim.handoverLocation!.trim().isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Handover: ${claim.handoverLocation}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, size: 16, color: Color(0xFF0F766E)),
        ],
      ),
    );
  }
}
