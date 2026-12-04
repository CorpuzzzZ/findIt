import 'package:flutter/material.dart';
import '../../models/badge_model.dart';
import '../admin/admin_design_tokens.dart';
import '../admin/admin_tactile.dart';

export '../../models/badge_model.dart';
export '../../services/gamification_service.dart' show UserFinderStats;

/// Renders earned (colour) and locked (greyed with condition) finder badges.
/// Every badge card is tappable and opens a detail bottom sheet.
class FinderBadgesGrid extends StatelessWidget {
  final List<FinderBadge> badges;

  const FinderBadgesGrid({super.key, required this.badges});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: badges.map((b) {
        return SizedBox(
          width: 162,
          child: AdminTactile(
            onTap: () => showFinderBadgeDetailsSheet(context, b),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: b.earned
                    ? b.color.withValues(alpha: 0.08)
                    : AdminTokens.surfaceSubtle,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: b.earned
                      ? b.color.withValues(alpha: 0.32)
                      : AdminTokens.border,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: b.earned ? b.color : AdminTokens.border,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          b.earned ? b.icon : Icons.lock_outline_rounded,
                          size: 16,
                          color: b.earned ? Colors.white : AdminTokens.textMuted,
                        ),
                      ),
                      const Spacer(),
                      if (b.earned)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: b.color.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'Earned',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: b.color,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    b.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: b.earned
                          ? AdminTokens.textPrimary
                          : AdminTokens.textMuted,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    b.condition,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AdminTokens.textSecondary,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

void showFinderBadgeDetailsSheet(BuildContext context, FinderBadge badge) {
  final accent = badge.earned ? badge.color : AdminTokens.textMuted;

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AdminTokens.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AdminTokens.border,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: badge.earned ? badge.color : AdminTokens.surfaceSubtle,
                    shape: BoxShape.circle,
                    border: badge.earned
                        ? null
                        : Border.all(color: AdminTokens.border),
                  ),
                  child: Icon(
                    badge.icon,
                    size: 26,
                    color: badge.earned ? Colors.white : AdminTokens.textMuted,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        badge.title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AdminTokens.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      AdminStatusChip(
                        label: badge.earned ? 'Earned' : 'Locked',
                        color: accent,
                        icon: badge.earned
                            ? Icons.verified_rounded
                            : Icons.lock_outline_rounded,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              badge.description,
              style: const TextStyle(
                fontSize: 13.5,
                color: AdminTokens.textSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AdminTokens.surfaceSubtle,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AdminTokens.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'How to Earn',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AdminTokens.textMuted,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    badge.condition,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AdminTokens.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (badge.earned)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: badge.color.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: badge.color.withValues(alpha: 0.3)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.check_circle_rounded, color: badge.color, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        badge.earnedDetails ?? 'Badge earned!',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AdminTokens.textPrimary,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AdminTokens.surfaceSubtle,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AdminTokens.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Your Progress',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AdminTokens.textMuted,
                          ),
                        ),
                        Text(
                          badge.progressText,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AdminTokens.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: badge.progressRatio,
                        minHeight: 7,
                        backgroundColor: AdminTokens.border,
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          AdminTokens.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
