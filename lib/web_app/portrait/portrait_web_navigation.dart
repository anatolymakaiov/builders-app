import 'dart:ui' show SemanticsRole;

import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import 'portrait_web_section.dart';

class PortraitWebNavigation extends StatelessWidget {
  const PortraitWebNavigation({
    super.key,
    required this.selected,
    required this.onSelected,
    this.isEmployer = false,
    this.applicationCount = 0,
    this.chatCount = 0,
  });

  final PortraitWebSection selected;
  final ValueChanged<PortraitWebSection> onSelected;
  final bool isEmployer;
  final int applicationCount;
  final int chatCount;

  @override
  Widget build(BuildContext context) {
    final visible = PortraitWebSection.values
        .where(
          (section) =>
              (section != PortraitWebSection.talent || isEmployer) &&
              (section != PortraitWebSection.sites || isEmployer) &&
              section != PortraitWebSection.calendar &&
              section != PortraitWebSection.workforce &&
              (section != PortraitWebSection.opportunities || !isEmployer),
        )
        .toList();
    // Give long destinations the spare width without shrinking any tap target.
    return Material(
      color: AppColors.navigation,
      child: SizedBox(
        height: 68,
        child: LayoutBuilder(
          builder: (context, box) {
            final slot =
                (box.maxWidth / (visible.length + (isEmployer ? 0.7 : 1.5)))
                    .clamp(44.0, double.infinity);
            final width = slot * visible.length;
            final row = Row(
              children: [
                for (final section in visible)
                  if (section == PortraitWebSection.applications ||
                      section == PortraitWebSection.opportunities)
                    Expanded(child: _destination(section))
                  else
                    SizedBox(width: slot, child: _destination(section)),
              ],
            );
            if (width <= box.maxWidth) return row;
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(width: width, child: row),
            );
          },
        ),
      ),
    );
  }

  Widget _destination(PortraitWebSection section) {
    final active = selected == section;
    final color = active
        ? AppColors.navigationActive
        : AppColors.navigationRest;
    return Semantics(
      selected: active,
      role: SemanticsRole.tab,
      child: InkWell(
        key: ValueKey('portrait-nav-${section.name}'),
        onTap: () => onSelected(section),
        child: Column(
          children: [
            Container(
              width: 34,
              height: 3,
              color: active ? color : Colors.transparent,
            ),
            const SizedBox(height: 9),
            Badge(
              isLabelVisible: _count(section) > 0,
              label: Text('${_count(section)}'),
              child: Icon(section.icon, color: color, size: 23),
            ),
            const SizedBox(height: 5),
            Flexible(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    section.label,
                    maxLines: 1,
                    style: TextStyle(
                      color: color,
                      fontSize: 12,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  int _count(PortraitWebSection section) => switch (section) {
    PortraitWebSection.applications => applicationCount,
    PortraitWebSection.chats => chatCount,
    _ => 0,
  };
}
