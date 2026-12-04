import 'package:flutter/material.dart';
import '../models/claim_model.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'admin/admin_design_tokens.dart';

/// Polished, animated 4-stage stepper for turning an item over to the office:
/// Requested -> Accepted -> Turned over -> Completed.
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
    final reduce = AdminMotion.reduceMotion(context);
    final duration = reduce ? Duration.zero : AdminMotion.uiDuration;

    if (status == TurnoverStatus.declined) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AdminTokens.dangerTint.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AdminTokens.danger.withValues(alpha: 0.3)),
        ),
        child: const Row(
          children: [
            Icon(Icons.cancel_rounded, color: AdminTokens.danger, size: 18),
            SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                'Turnover Request Declined — Finder keeps holding the item',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AdminTokens.danger,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final currentIdx = _activeIndex;
    const activeColor = AdminTokens.teal;
    final isCompleted = status == TurnoverStatus.completed;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AdminTokens.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isCompleted
              ? AdminTokens.success.withValues(alpha: 0.35)
              : activeColor.withValues(alpha: 0.28),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isCompleted ? Icons.verified_rounded : Icons.move_to_inbox_rounded,
                size: 14,
                color: isCompleted ? AdminTokens.success : activeColor,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Office Turnover Progress',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: isCompleted ? AdminTokens.success : const Color(0xFF0F766E),
                  ),
                ),
              ),
              Text(
                'Step ${currentIdx + 1} of ${_stages.length}',
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: AdminTokens.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: List.generate(_stages.length * 2 - 1, (i) {
              if (i.isOdd) {
                final leftStageIdx = i ~/ 2;
                final isLineDone = leftStageIdx < currentIdx;
                return Expanded(
                  child: AnimatedContainer(
                    duration: duration,
                    curve: AdminMotion.easeInOut,
                    height: 2.5,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: isLineDone ? activeColor : AppColors.borderLight,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                );
              }

              final stageIdx = i ~/ 2;
              final isDone = stageIdx <= currentIdx;
              final isCurrent = stageIdx == currentIdx;

              return AnimatedScale(
                scale: isCurrent && !reduce ? 1.08 : 1.0,
                duration: duration,
                curve: AdminMotion.easeOut,
                child: AnimatedContainer(
                  duration: duration,
                  curve: AdminMotion.easeInOut,
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: isDone ? activeColor : AdminTokens.surfaceSubtle,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isCurrent
                          ? activeColor
                          : (isDone ? activeColor : AdminTokens.border),
                      width: isCurrent ? 2.2 : 1,
                    ),
                    boxShadow: isCurrent
                        ? [
                            BoxShadow(
                              color: activeColor.withValues(alpha: 0.25),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: Icon(
                    isDone ? Icons.check_rounded : Icons.circle,
                    size: isDone ? 13 : 6,
                    color: isDone ? Colors.white : AppColors.inactiveGrey,
                  ),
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
              final isCurrent = idx == currentIdx;
              return Expanded(
                child: Text(
                  stage.label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: isCurrent
                        ? FontWeight.w800
                        : (isReached ? FontWeight.w700 : FontWeight.w500),
                    color: isReached ? const Color(0xFF0F766E) : AdminTokens.textMuted,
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
