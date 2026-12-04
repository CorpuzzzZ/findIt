import 'package:flutter/material.dart';
import 'admin_design_tokens.dart';

/// Tactile press wrapper implementing instant pointer-down feedback (`scale(0.97)`
/// over 130ms with strong ease-out), respecting reduced-motion settings.
class AdminTactile extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final BorderRadius? borderRadius;

  const AdminTactile({
    super.key,
    required this.child,
    this.onTap,
    this.borderRadius,
  });

  @override
  State<AdminTactile> createState() => _AdminTactileState();
}

class _AdminTactileState extends State<AdminTactile> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final reduce = AdminMotion.reduceMotion(context);
    final scale = (!reduce && _pressed && widget.onTap != null) ? 0.97 : 1.0;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap != null ? (_) => _setPressed(true) : null,
      onTapUp: widget.onTap != null ? (_) => _setPressed(false) : null,
      onTapCancel: widget.onTap != null ? () => _setPressed(false) : null,
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: scale,
        duration: reduce ? Duration.zero : AdminMotion.pressDuration,
        curve: AdminMotion.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Single clear status chip used consistently across Reports and Claims rows.
class AdminStatusChip extends StatelessWidget {
  final String label;
  final Color color;
  final Color? backgroundColor;
  final IconData? icon;

  const AdminStatusChip({
    super.key,
    required this.label,
    required this.color,
    this.backgroundColor,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: backgroundColor ?? color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact waiting-time pill that highlights items waiting longer than 24h.
class AdminWaitingBadge extends StatelessWidget {
  final DateTime since;
  final DateTime? now;

  const AdminWaitingBadge({
    super.key,
    required this.since,
    this.now,
  });

  static String formatWait(Duration diff) {
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m waiting';
    if (diff.inHours < 24) return '${diff.inHours}h waiting';
    return '${diff.inDays}d waiting';
  }

  @override
  Widget build(BuildContext context) {
    final ref = now ?? DateTime.now();
    final diff = ref.difference(since).isNegative ? Duration.zero : ref.difference(since);
    final isOverdue = diff.inHours >= 24;
    final color = isOverdue ? AdminTokens.danger : AdminTokens.textMuted;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          isOverdue ? Icons.schedule_rounded : Icons.access_time_rounded,
          size: 12,
          color: color,
        ),
        const SizedBox(width: 3),
        Text(
          formatWait(diff),
          style: TextStyle(
            fontSize: 11,
            fontWeight: isOverdue ? FontWeight.w700 : FontWeight.w500,
            color: color,
          ),
        ),
      ],
    );
  }
}
