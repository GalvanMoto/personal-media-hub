import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';
import 'glass.dart';

/// Solid card with a soft contour edge. Interactive cards give slightly on press.
class MediaCard extends StatelessWidget {
  const MediaCard({
    required this.child,
    this.onTap,
    this.onLongPress,
    this.selected = false,
    this.padding = EdgeInsets.zero,
    this.borderRadius = AppSpacing.borderRadiusLg,
    super.key,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool selected;
  final EdgeInsetsGeometry padding;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final interactive = onTap != null || onLongPress != null;
    final content = Padding(padding: padding, child: child);

    return PressScale(
      enabled: interactive,
      scale: 0.98,
      child: CustomPaint(
        foregroundPainter: ContourPainter(
          borderRadius: borderRadius,
          brightness: Theme.of(context).brightness,
          selected: selected ? surfaces.accent : null,
        ),
        child: Material(
          color: selected
              ? Color.alphaBlend(surfaces.selectedTint, surfaces.surfaceElevated)
              : surfaces.surfaceElevated,
          borderRadius: borderRadius,
          clipBehavior: Clip.antiAlias,
          child: interactive
              ? InkWell(onTap: onTap, onLongPress: onLongPress, child: content)
              : content,
        ),
      ),
    );
  }
}
