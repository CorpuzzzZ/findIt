import 'package:flutter/material.dart';

/// Displays an item's system-assigned serial number (e.g. `FND-2026-0001`).
/// Renders nothing when [serialNumber] is null or blank (e.g. for Lost items).
class SerialBadge extends StatelessWidget {
  final String? serialNumber;
  final bool compact;

  const SerialBadge({
    super.key,
    required this.serialNumber,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final trimmed = serialNumber?.trim() ?? '';
    if (trimmed.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 9,
        vertical: compact ? 3 : 4,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(compact ? 6 : 8),
        border: Border.all(color: const Color(0xFFCBD5E1)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.qr_code_2_rounded,
            size: compact ? 12 : 14,
            color: const Color(0xFF334155),
          ),
          const SizedBox(width: 4),
          Text(
            trimmed,
            style: TextStyle(
              fontSize: compact ? 10.5 : 11.5,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF1E293B),
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}
