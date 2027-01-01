import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_typography.dart';

class AppChip extends StatelessWidget {
  final String label;
  final Color? color;
  final IconData? icon;
  final bool filled;

  const AppChip({
    super.key,
    required this.label,
    this.color,
    this.icon,
    this.filled = false,
  });

  factory AppChip.status(String label, {Color? color}) {
    return AppChip(
      label: label,
      color: color ?? AppColors.status(label),
      filled: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final chipColor = color ?? AppColors.greenDark;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: chipColor.withValues(alpha: filled ? 0.14 : 0.075),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 14, color: chipColor),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.chip.copyWith(color: chipColor),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
