import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

class ProfileCircleIcon extends StatelessWidget {
  const ProfileCircleIcon(this.icon, {super.key, this.enabled = true});

  final IconData icon;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24,
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.selected,
        border: Border.all(color: AppColors.navy.withValues(alpha: .45)),
      ),
      child: Icon(
        icon,
        size: 16,
        color: enabled
            ? AppColors.greenDark
            : Theme.of(context).disabledColor,
      ),
    );
  }
}
