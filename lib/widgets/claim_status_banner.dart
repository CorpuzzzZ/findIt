import 'package:flutter/material.dart';
import '../models/claim_model.dart';
import '../screens/claims/claim_details_screen.dart';
import 'admin/admin_design_tokens.dart';
import 'admin/admin_tactile.dart';

/// Animated 4-stage Claim Journey Tracker (`Submitted` -> `Verified` -> `Handover` -> `Returned`)
/// that also surfaces handover attempt count and any recorded missed reasons.
class ClaimStatusBanner extends StatelessWidget {
  final ClaimModel claim;
  final bool showJourneySteps;
  final bool tappable;

  const ClaimStatusBanner({
    super.key,
    required this.claim,
    this.showJourneySteps = true,
    this.tappable = true,
  });

  static const _stages = ['Submitted', 'Verified', 'Handover', 'Returned'];

  int get _activeIndex {
    if (claim.returnedAt != null) return 3;
    if (claim.status == ClaimStatus.verified) {
      return (claim.handoverDateTime != null || claim.missedHandoverCount > 0) ? 2 : 1;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final reduce = AdminMotion.reduceMotion(context);
    final duration = reduce ? Duration.zero : AdminMotion.uiDuration;

    final isReturned = claim.returnedAt != null;
    final isVerified = claim.status == ClaimStatus.verified;
    final isRejected = claim.status == ClaimStatus.rejected;
    final isExpired = claim.status == ClaimStatus.expired;

    final Color statusColor = isReturned
        ? AdminTokens.primary
        : isVerified
            ? AdminTokens.success
            : (isRejected || isExpired)
                ? AdminTokens.danger
                : AdminTokens.warning;

    final IconData statusIcon = isReturned
        ? Icons.celebration_rounded
        : isVerified
            ? Icons.verified_rounded
            : (isRejected || isExpired)
                ? Icons.cancel_rounded
                : Icons.hourglass_top_rounded;

    final card = Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AdminTokens.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: statusColor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(statusIcon, color: statusColor, size: 17),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  isReturned
                      ? 'Item Returned — Case Completed'
                      : 'Claim submitted — ${claim.status.displayName}',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: statusColor,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (tappable)
                Icon(Icons.chevron_right_rounded, color: statusColor, size: 20),
            ],
          ),
          if (showJourneySteps && !isRejected && !isExpired) ...[
            const SizedBox(height: 12),
            Row(
              children: List.generate(_stages.length * 2 - 1, (i) {
                if (i.isOdd) {
                  final leftIdx = i ~/ 2;
                  final lineDone = leftIdx < _activeIndex;
                  return Expanded(
                    child: AnimatedContainer(
                      duration: duration,
                      curve: AdminMotion.easeInOut,
                      height: 2.5,
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(
                        color: lineDone ? statusColor : AdminTokens.border,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  );
                }
                final idx = i ~/ 2;
                final isDone = idx <= _activeIndex;
                final isCurrent = idx == _activeIndex;
                return AnimatedScale(
                  scale: isCurrent && !reduce ? 1.08 : 1.0,
                  duration: duration,
                  curve: AdminMotion.easeOut,
                  child: AnimatedContainer(
                    duration: duration,
                    curve: AdminMotion.easeInOut,
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: isDone ? statusColor : AdminTokens.surfaceSubtle,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isDone ? statusColor : AdminTokens.border,
                        width: isCurrent ? 2 : 1,
                      ),
                    ),
                    child: Icon(
                      isDone ? Icons.check_rounded : Icons.circle,
                      size: isDone ? 11 : 5,
                      color: isDone ? Colors.white : AdminTokens.textMuted,
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 5),
            Row(
              children: _stages.asMap().entries.map((e) {
                final reached = e.key <= _activeIndex;
                return Expanded(
                  child: Text(
                    e.value,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: reached ? FontWeight.w700 : FontWeight.w500,
                      color: reached ? AdminTokens.textPrimary : AdminTokens.textMuted,
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
          if (claim.missedHandoverCount > 0 || claim.handoverHistory.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: AdminTokens.warningTint.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Handover attempt ${claim.missedHandoverCount} of ${ClaimModel.maxHandoverAttempts} missed',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AdminTokens.warning,
                    ),
                  ),
                  if (claim.handoverHistory.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Latest reason: ${claim.handoverHistory.last.reason}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AdminTokens.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );

    if (!tappable) return card;

    return AdminTactile(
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
      child: card,
    );
  }
}
