import 'package:flutter/material.dart';

class ProfileCircleIcon extends StatelessWidget {
  const ProfileCircleIcon(this.icon, {super.key, this.enabled = true});

  final IconData icon;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: 24,
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colors.secondaryContainer,
        border: Border.all(color: colors.outline.withValues(alpha: .65)),
      ),
      child: Icon(
        icon,
        size: 16,
        color: enabled
            ? colors.onSecondaryContainer
            : Theme.of(context).disabledColor,
      ),
    );
  }
}
