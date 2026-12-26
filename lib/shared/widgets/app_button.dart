import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';
import 'glass.dart';

enum AppButtonVariant { primary, tonal, destructive }

/// Pill button. Always at least 48 dp tall.
class AppButton extends StatelessWidget {
  const AppButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.variant = AppButtonVariant.primary,
    this.isExpanded = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final AppButtonVariant variant;
  final bool isExpanded;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final (background, foreground) = switch (variant) {
      AppButtonVariant.primary => (surfaces.accent, surfaces.onAccent),
      AppButtonVariant.tonal => (surfaces.surfaceHigh, surfaces.textPrimary),
      AppButtonVariant.destructive => (surfaces.errorContainer, surfaces.error),
    };
    final style = FilledButton.styleFrom(
      backgroundColor: background,
      foregroundColor: foreground,
      disabledBackgroundColor: surfaces.surfaceHigh,
      disabledForegroundColor: surfaces.textDisabled,
      minimumSize: const Size(64, AppSpacing.minTouchTarget),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
      shape: const StadiumBorder(),
    );
    final glyph = icon;
    final text = Text(label, maxLines: 1, overflow: TextOverflow.ellipsis);
    final button = PressScale(
      enabled: onPressed != null,
      child: glyph == null
          ? FilledButton(onPressed: onPressed, style: style, child: text)
          : FilledButton.icon(
              onPressed: onPressed,
              style: style,
              icon: Icon(glyph, size: 19),
              label: text,
            ),
    );
    return isExpanded ? SizedBox(width: double.infinity, child: button) : button;
  }
}
