import 'package:flutter/material.dart';

import 'app_blueprint.dart';
import 'app_colors.dart';
import 'stroyka_design.dart';

class FlatStroykaCards extends InheritedWidget {
  const FlatStroykaCards({super.key, required super.child});

  static bool enabled(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FlatStroykaCards>() != null;

  @override
  bool updateShouldNotify(FlatStroykaCards oldWidget) => false;
}

class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? margin;
  final EdgeInsetsGeometry padding;
  final bool blueprintCorners;
  final bool dimmed;
  final String texture;

  const AppCard({
    super.key,
    required this.child,
    this.margin,
    this.padding = const EdgeInsets.all(16),
    this.blueprintCorners = true,
    this.dimmed = false,
    this.texture = "assets/branding/texture_light_triangles.jpg",
  });

  @override
  Widget build(BuildContext context) {
    final flat = FlatStroykaCards.enabled(context);
    return Container(
      width: double.infinity,
      margin: margin,
      decoration: BoxDecoration(
        color: dimmed ? AppColors.surfaceAlt : AppColors.surface,
        borderRadius: StroykaDesign.paper,
        border: Border.all(color: AppColors.border),
        boxShadow: flat
            ? null
            : const [
                BoxShadow(
                  color: Color(0x18041A30),
                  blurRadius: 4,
                  offset: Offset(0, 2),
                ),
              ],
      ),
      child: CustomPaint(
        painter: const BlueprintDecorationPainter.paper(),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Retains Material's ink, shape and hit testing while drawing beneath content.
class PaperCard extends StatelessWidget {
  const PaperCard({
    super.key,
    required this.child,
    this.margin,
    this.shape,
    this.color,
    this.elevation,
    this.clipBehavior,
  });

  final Widget child;
  final ShapeBorder? shape;
  final Color? color;
  final double? elevation;
  final Clip? clipBehavior;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) => Card(
    color: color,
    shape: shape,
    clipBehavior: clipBehavior,
    elevation: elevation,
    margin: margin,
    child: CustomPaint(
      painter: const BlueprintDecorationPainter.paper(),
      child: child,
    ),
  );
}
