import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../models/claim_model.dart';
import '../../models/item_model.dart';
import '../../services/firestore_service.dart';
import 'admin_design_tokens.dart';

class AdminBadgeDefinition {
  final String id;
  final String title;
  final String condition;
  final IconData icon;
  final Color color;
  final bool earned;

  const AdminBadgeDefinition({
    required this.id,
    required this.title,
    required this.condition,
    required this.icon,
    required this.color,
    required this.earned,
  });
}

class AdminGamificationStats {
  final int clearedToday;
  final int totalToday;
  final int pendingCount;
  final int totalReturns;
  final int officeHeldCount;
  final int streakDays;
  final bool hasOverduePending;
  final List<AdminBadgeDefinition> badges;

  const AdminGamificationStats({
    required this.clearedToday,
    required this.totalToday,
    required this.pendingCount,
    required this.totalReturns,
    required this.officeHeldCount,
    required this.streakDays,
    required this.hasOverduePending,
    required this.badges,
  });

  double get dailyProgress {
    if (totalToday <= 0) return 1.0;
    return (clearedToday / totalToday).clamp(0.0, 1.0);
  }

  bool get isQueueCleared => pendingCount == 0;

  int get earnedBadgeCount => badges.where((b) => b.earned).length;

  /// Computes live gamification stats from the existing Firestore streams
  /// (items + claims) without altering any data model or rule.
  static AdminGamificationStats compute({
    required List<ItemModel> items,
    required List<ClaimModel> claims,
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final todayStart = DateTime(current.year, current.month, current.day);

    final pendingItemTurnovers = items
        .where((i) =>
            i.isFound &&
            (i.turnoverStatus == TurnoverStatus.requested ||
                i.turnoverStatus == TurnoverStatus.accepted))
        .toList();

    final pendingClaimTurnovers = claims
        .where((c) =>
            c.status != ClaimStatus.pending &&
            (c.turnoverStatus == TurnoverStatus.requested ||
                c.turnoverStatus == TurnoverStatus.accepted))
        .toList();

    final pendingClaims = claims.where((c) => c.status == ClaimStatus.pending).toList();

    final pendingCount =
        pendingItemTurnovers.length + pendingClaimTurnovers.length + pendingClaims.length;

    bool isSameOrAfterToday(DateTime? dt) => dt != null && !dt.isBefore(todayStart);

    int clearedToday = 0;
    for (final c in claims) {
      if (c.status != ClaimStatus.pending &&
          (isSameOrAfterToday(c.returnedAt) || isSameOrAfterToday(c.updatedAt))) {
        clearedToday++;
      } else if (isSameOrAfterToday(c.turnoverAcceptedAt) ||
          isSameOrAfterToday(c.turnoverCompletedAt)) {
        clearedToday++;
      }
    }
    for (final i in items) {
      if (isSameOrAfterToday(i.turnoverAcceptedAt) ||
          isSameOrAfterToday(i.turnoverCompletedAt)) {
        clearedToday++;
      }
    }

    final totalToday = clearedToday + pendingCount;

    final totalReturns = items.where((i) => i.status == ItemStatus.returned).length;
    final officeHeldCount =
        items.where((i) => i.isFound && i.isHoldingOffice && !i.isFinished).length;

    final hasOverduePending = pendingClaims.any((c) => current.difference(c.createdAt).inHours >= 24) ||
        pendingClaimTurnovers.any((c) =>
            current.difference(c.turnoverRequestedAt ?? c.updatedAt ?? c.createdAt).inHours >= 24) ||
        pendingItemTurnovers.any((i) =>
            current.difference(i.turnoverRequestedAt ?? i.updatedAt ?? i.createdAt).inHours >= 24);

    // Compute consecutive active days where the office processed work
    final activeDays = <DateTime>{};
    for (final c in claims) {
      final d = c.returnedAt ??
          c.turnoverCompletedAt ??
          c.turnoverAcceptedAt ??
          (c.status != ClaimStatus.pending ? c.updatedAt : null);
      if (d != null) activeDays.add(DateTime(d.year, d.month, d.day));
    }
    for (final i in items) {
      final d = i.turnoverCompletedAt ?? i.turnoverAcceptedAt;
      if (d != null) activeDays.add(DateTime(d.year, d.month, d.day));
    }

    int streakDays = 0;
    if (!hasOverduePending) {
      var cursor = todayStart;
      // If nothing cleared yet today but queue is clear and yesterday was active, start from yesterday
      if (!activeDays.contains(cursor) && pendingCount == 0) {
        cursor = cursor.subtract(const Duration(days: 1));
      }
      while (activeDays.contains(cursor)) {
        streakDays++;
        cursor = cursor.subtract(const Duration(days: 1));
      }
      if (streakDays == 0 && pendingCount == 0 && (clearedToday > 0 || totalReturns > 0)) {
        streakDays = 1;
      }
    }

    final badges = [
      AdminBadgeDefinition(
        id: 'first_return',
        title: 'First Return',
        condition: 'Complete 1 item return',
        icon: Icons.handshake_rounded,
        color: AdminTokens.success,
        earned: totalReturns >= 1,
      ),
      AdminBadgeDefinition(
        id: 'ten_returns',
        title: '10 Returns',
        condition: 'Complete 10 item returns',
        icon: Icons.workspace_premium_rounded,
        color: AdminTokens.primary,
        earned: totalReturns >= 10,
      ),
      AdminBadgeDefinition(
        id: 'twenty_five_reunited',
        title: '25 Reunited',
        condition: 'Reunite 25 items with owners',
        icon: Icons.emoji_events_rounded,
        color: AdminTokens.warning,
        earned: totalReturns >= 25,
      ),
      AdminBadgeDefinition(
        id: 'perfect_week',
        title: 'Perfect Week',
        condition: '7-day streak with no item waiting > 24h',
        icon: Icons.local_fire_department_rounded,
        color: const Color(0xFFEA580C),
        earned: streakDays >= 7 && !hasOverduePending,
      ),
      AdminBadgeDefinition(
        id: 'zero_queue',
        title: 'Inbox Zero',
        condition: 'Clear the entire pending queue',
        icon: Icons.done_all_rounded,
        color: AdminTokens.teal,
        earned: pendingCount == 0 && (clearedToday > 0 || totalReturns > 0),
      ),
      AdminBadgeDefinition(
        id: 'office_custodian',
        title: 'Office Custodian',
        condition: 'Safeguard 5+ found items at the office',
        icon: Icons.verified_user_rounded,
        color: AdminTokens.purple,
        earned: officeHeldCount >= 5 || items.where((i) => i.isFound && i.isHoldingOffice).length >= 5,
      ),
    ];

    return AdminGamificationStats(
      clearedToday: clearedToday,
      totalToday: totalToday,
      pendingCount: pendingCount,
      totalReturns: totalReturns,
      officeHeldCount: officeHeldCount,
      streakDays: streakDays,
      hasOverduePending: hasOverduePending,
      badges: badges,
    );
  }
}

/// Daily progress ring for queue clearing on Admin Home.
class DailyQueueProgressCard extends StatelessWidget {
  final AdminGamificationStats stats;
  final VoidCallback? onTapBadges;

  const DailyQueueProgressCard({
    super.key,
    required this.stats,
    this.onTapBadges,
  });

  @override
  Widget build(BuildContext context) {
    final reduce = AdminMotion.reduceMotion(context);
    final cleared = stats.isQueueCleared;
    final ringColor = cleared ? AdminTokens.success : AdminTokens.primary;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AdminTokens.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: cleared ? AdminTokens.success.withValues(alpha: 0.35) : AdminTokens.border,
        ),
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
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: stats.dailyProgress),
            duration: reduce ? Duration.zero : AdminMotion.ringDuration,
            curve: AdminMotion.easeOut,
            builder: (context, value, _) {
              return SizedBox(
                width: 68,
                height: 68,
                child: CustomPaint(
                  painter: _ProgressRingPainter(
                    progress: value,
                    trackColor: AdminTokens.surfaceSubtle,
                    progressColor: ringColor,
                  ),
                  child: Center(
                    child: cleared
                        ? const Icon(Icons.check_rounded, color: AdminTokens.success, size: 28)
                        : Text(
                            '${(value * 100).round()}%',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: AdminTokens.textPrimary,
                            ),
                          ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  cleared
                      ? 'All caught up!'
                      : "Today's queue: ${stats.clearedToday} of ${stats.totalToday} cleared",
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AdminTokens.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  cleared
                      ? (stats.clearedToday > 0
                          ? '${stats.clearedToday} cleared today • Pending queue is empty'
                          : 'No pending claims or turnover requests waiting')
                      : '${stats.pendingCount} item${stats.pendingCount == 1 ? '' : 's'} waiting for office action',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AdminTokens.textSecondary,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    // Streak pill
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: stats.streakDays > 0
                            ? const Color(0xFFFFEDD5)
                            : AdminTokens.surfaceSubtle,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.local_fire_department_rounded,
                            size: 13,
                            color: stats.streakDays > 0
                                ? const Color(0xFFEA580C)
                                : AdminTokens.textMuted,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${stats.streakDays}-day streak',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: stats.streakDays > 0
                                  ? const Color(0xFFC2410C)
                                  : AdminTokens.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (onTapBadges != null)
                      InkWell(
                        onTap: onTapBadges,
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AdminTokens.primaryTint,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.workspace_premium_rounded,
                                size: 13,
                                color: AdminTokens.primary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '${stats.earnedBadgeCount}/${stats.badges.length} badges',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AdminTokens.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressRingPainter extends CustomPainter {
  final double progress;
  final Color trackColor;
  final Color progressColor;

  _ProgressRingPainter({
    required this.progress,
    required this.trackColor,
    required this.progressColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 6.5;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - stroke) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    final progressPaint = Paint()
      ..color = progressColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);
    if (progress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * progress.clamp(0.0, 1.0),
        false,
        progressPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ProgressRingPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.progressColor != progressColor;
  }
}

/// Shows earned (colour) and locked (greyed with condition) office achievement badges.
class AchievementBadgesGrid extends StatelessWidget {
  final List<AdminBadgeDefinition> badges;

  const AchievementBadgesGrid({super.key, required this.badges});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: badges.map((b) {
        return SizedBox(
          width: 162,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: b.earned ? b.color.withValues(alpha: 0.08) : AdminTokens.surfaceSubtle,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: b.earned ? b.color.withValues(alpha: 0.32) : AdminTokens.border,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: b.earned ? b.color : AdminTokens.border,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        b.earned ? b.icon : Icons.lock_outline_rounded,
                        size: 18,
                        color: b.earned ? Colors.white : AdminTokens.textMuted,
                      ),
                    ),
                    const Spacer(),
                    if (b.earned)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: b.earned ? AdminTokens.textPrimary : AdminTokens.textMuted,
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
        );
      }).toList(),
    );
  }
}

void showLiveAdminBadgesSheet(
  BuildContext context,
  FirestoreService firestoreService,
) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AdminTokens.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => SafeArea(
      child: StreamBuilder<List<ItemModel>>(
        stream: firestoreService.streamAdminReports(),
        builder: (context, itemsSnap) {
          return StreamBuilder<List<ClaimModel>>(
            stream: firestoreService.streamClaims(),
            builder: (context, claimsSnap) {
              final stats = AdminGamificationStats.compute(
                items: itemsSnap.data ?? const [],
                claims: claimsSnap.data ?? const [],
              );
              return Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                child: SingleChildScrollView(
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
                          const Icon(Icons.workspace_premium_rounded, color: AdminTokens.primary, size: 22),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'Office Achievement Badges',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: AdminTokens.textPrimary,
                              ),
                            ),
                          ),
                          Text(
                            '${stats.earnedBadgeCount}/${stats.badges.length}',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AdminTokens.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Earned milestones appear in colour; locked badges show their unlock condition.',
                        style: TextStyle(fontSize: 12, color: AdminTokens.textSecondary),
                      ),
                      const SizedBox(height: 16),
                      AchievementBadgesGrid(badges: stats.badges),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    ),
  );
}

void showAdminBadgesSheet(BuildContext context, AdminGamificationStats stats) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AdminTokens.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: SingleChildScrollView(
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
                  const Icon(Icons.workspace_premium_rounded, color: AdminTokens.primary, size: 22),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Office Achievement Badges',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AdminTokens.textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    '${stats.earnedBadgeCount}/${stats.badges.length}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AdminTokens.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Earned milestones appear in colour; locked badges show their unlock condition.',
                style: TextStyle(fontSize: 12, color: AdminTokens.textSecondary),
              ),
              const SizedBox(height: 16),
              AchievementBadgesGrid(badges: stats.badges),
            ],
          ),
        ),
      ),
    ),
  );
}
