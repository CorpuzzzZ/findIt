import 'package:flutter/material.dart';
import '../models/claim_model.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Displays the 4-stage progress bar for turning an item over to the office:
/// Requested -> Accepted by office -> Turned over -> Completed.
class TurnoverProgressCard extends StatelessWidget {
  final TurnoverStatus status;

  const TurnoverProgressCard({super.key, required this.status});

  static const _stages = [
    (label: 'Requested', status: TurnoverStatus.requested),
    (label: 'Accepted', status: TurnoverStatus.accepted),
    (label: 'Turned over', status: TurnoverStatus.turnedOver),
    (label: 'Completed', status: TurnoverStatus.completed),
  ];

  int get _activeIndex {
    switch (status) {
      case TurnoverStatus.requested:
        return 0;
      case TurnoverStatus.accepted:
        return 1;
      case TurnoverStatus.turnedOver:
        return 2;
      case TurnoverStatus.completed:
        return 3;
      case TurnoverStatus.declined:
        return -1;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (status == TurnoverStatus.declined) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: AppColors.danger.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          border: Border.all(color: AppColors.danger.withValues(alpha: 0.3)),
        ),
        child: const Row(
          children: [
            Icon(Icons.cancel_rounded, color: AppColors.danger, size: 18),
            SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                'Turnover Request Declined — Finder keeps holding the item',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.danger,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final currentIdx = _activeIndex;
    const activeColor = Color(0xFF0D9488);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        border: Border.all(color: activeColor.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Office Turnover Progress',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Color(0xFF0F766E),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: List.generate(_stages.length * 2 - 1, (i) {
              if (i.isOdd) {
                final leftStageIdx = i ~/ 2;
                final isLineDone = leftStageIdx < currentIdx;
                return Expanded(
                  child: Container(
                    height: 2,
                    color: isLineDone ? activeColor : AppColors.borderLight,
                  ),
                );
              }

              final stageIdx = i ~/ 2;
              final isDone = stageIdx <= currentIdx;
              final isCurrent = stageIdx == currentIdx;

              return Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: isDone ? activeColor : AppColors.surfaceVariant,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isCurrent ? activeColor : (isDone ? activeColor : AppColors.borderLight),
                    width: isCurrent ? 2 : 1,
                  ),
                ),
                child: Icon(
                  isDone ? Icons.check_rounded : Icons.circle,
                  size: isDone ? 13 : 6,
                  color: isDone ? Colors.white : AppColors.inactiveGrey,
                ),
              );
            }),
          ),
          const SizedBox(height: 6),
          Row(
            children: _stages.asMap().entries.map((entry) {
              final idx = entry.key;
              final stage = entry.value;
              final isReached = idx <= currentIdx;
              return Expanded(
                child: Text(
                  stage.label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: isReached ? FontWeight.w700 : FontWeight.w500,
                    color: isReached ? const Color(0xFF0F766E) : AppColors.textSecondary,
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
