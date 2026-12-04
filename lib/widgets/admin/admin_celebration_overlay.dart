import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'admin_design_tokens.dart';

/// Non-blocking celebration toast/overlay for rare, meaningful admin milestones:
/// verifying a claim, completing a turnover, or completing a return.
/// Enters from scale(0.95) + opacity 0 using strong ease-out (never scale(0)),
/// syncs subtle burst accents to the settle, and auto-dismisses cleanly.
class AdminCelebrationFeedback {
  AdminCelebrationFeedback._();

  static void show(
    BuildContext context, {
    required String title,
    required String subtitle,
    Color color = AdminTokens.success,
    IconData icon = Icons.check_circle_rounded,
  }) {
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;

    late OverlayEntry entry;
    var removed = false;
    void removeEntry() {
      if (removed) return;
      removed = true;
      entry.remove();
    }

    entry = OverlayEntry(
      builder: (ctx) => _CelebrationToast(
        title: title,
        subtitle: subtitle,
        color: color,
        icon: icon,
        onDone: removeEntry,
      ),
    );
    overlay.insert(entry);
  }
}

class _CelebrationToast extends StatefulWidget {
  final String title;
  final String subtitle;
  final Color color;
  final IconData icon;
  final VoidCallback onDone;

  const _CelebrationToast({
    required this.title,
    required this.subtitle,
    required this.color,
    required this.icon,
    required this.onDone,
  });

  @override
  State<_CelebrationToast> createState() => _CelebrationToastState();
}

class _CelebrationToastState extends State<_CelebrationToast>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: AdminMotion.celebrationDuration,
    );
    _controller.forward();
    Future.delayed(const Duration(milliseconds: 1900), () {
      if (!mounted) return;
      _controller.reverse().whenComplete(() {
        if (mounted) widget.onDone();
      });
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = AdminMotion.reduceMotion(context);
    final curved = CurvedAnimation(
      parent: _controller,
      curve: AdminMotion.easeOut,
      reverseCurve: AdminMotion.easeOut,
    );

    return Positioned(
      top: MediaQuery.of(context).padding.top + 14,
      left: 16,
      right: 16,
      child: Material(
        color: Colors.transparent,
        child: AnimatedBuilder(
          animation: curved,
          builder: (context, child) {
            final t = curved.value;
            final scale = reduce ? 1.0 : (0.95 + 0.05 * t);
            final dy = reduce ? 0.0 : (-10.0 * (1.0 - t));
            return Opacity(
              opacity: t.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(0, dy),
                child: Transform.scale(
                  scale: scale,
                  child: child,
                ),
              ),
            );
          },
          child: GestureDetector(
            onTap: widget.onDone,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: AdminTokens.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: widget.color.withValues(alpha: 0.35)),
                boxShadow: [
                  BoxShadow(
                    color: AdminTokens.textPrimary.withValues(alpha: 0.12),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 38,
                    height: 38,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        if (!reduce)
                          AnimatedBuilder(
                            animation: curved,
                            builder: (_, _) => CustomPaint(
                              size: const Size(38, 38),
                              painter: _BurstAccentPainter(
                                progress: curved.value,
                                color: widget.color,
                              ),
                            ),
                          ),
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: widget.color.withValues(alpha: 0.14),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(widget.icon, color: widget.color, size: 19),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.title,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: AdminTokens.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          widget.subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AdminTokens.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BurstAccentPainter extends CustomPainter {
  final double progress;
  final Color color;

  _BurstAccentPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    // Synced to the last ~30% of the entrance settle
    if (progress < 0.65) return;
    final p = ((progress - 0.65) / 0.35).clamp(0.0, 1.0);
    final alpha = (1.0 - p) * 0.7;
    if (alpha <= 0) return;

    final paint = Paint()
      ..color = color.withValues(alpha: alpha)
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    final center = Offset(size.width / 2, size.height / 2);
    for (int i = 0; i < 6; i++) {
      final angle = (i * math.pi / 3) - math.pi / 6;
      final r1 = 15 + 3 * p;
      final r2 = 18 + 5 * p;
      canvas.drawLine(
        Offset(center.dx + math.cos(angle) * r1, center.dy + math.sin(angle) * r1),
        Offset(center.dx + math.cos(angle) * r2, center.dy + math.sin(angle) * r2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BurstAccentPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
