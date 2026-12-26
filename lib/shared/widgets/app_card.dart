import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';

/// Restrained dark/AMOLED surface card with crisp subtle hairline border.
class AppCard extends StatelessWidget {
  const AppCard({
    required this.child,
    this.padding = AppSpacing.cardPadding,
    this.onTap,
    this.elevated = false,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final bg = elevated ? surfaces.surfaceHigh : surfaces.surfaceElevated;

    final content = Padding(
      padding: padding,
      child: child,
    );

    if (onTap == null) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: AppSpacing.borderRadiusLg,
          border: Border.all(color: surfaces.borderSubtle),
        ),
        child: content,
      );
    }

    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: AppSpacing.borderRadiusLg,
        side: BorderSide(color: surfaces.borderSubtle),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: AppSpacing.borderRadiusLg,
        child: content,
      ),
    );
  }
}
