import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';

enum AppButtonVariant { primary, tonal, outlined, destructive }

/// Theme-aware high-contrast button aligned to AMOLED, Charcoal Dark, and Light palettes.
class AppButton extends StatelessWidget {
  const AppButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.variant = AppButtonVariant.primary,
    this.isExpanded = false,
    this.compact = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final AppButtonVariant variant;
  final bool isExpanded;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;

    final (background, foreground, side) = switch (variant) {
      AppButtonVariant.primary => (
          surfaces.accent,
          surfaces.onAccent,
          BorderSide.none,
        ),
      AppButtonVariant.tonal => (
          surfaces.accentContainer,
          surfaces.textPrimary,
          BorderSide(color: surfaces.borderSubtle),
        ),
      AppButtonVariant.outlined => (
          Colors.transparent,
          surfaces.textPrimary,
          BorderSide(color: surfaces.border),
        ),
      AppButtonVariant.destructive => (
          surfaces.errorContainer,
          surfaces.error,
          BorderSide(color: surfaces.error.withValues(alpha: 0.35)),
        ),
    };

    final effectiveForeground = onPressed == null ? surfaces.textDisabled : foreground;

    final child = Row(
      mainAxisSize: isExpanded ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[
          Icon(icon, size: compact ? 16 : 18, color: effectiveForeground),
          const SizedBox(width: AppSpacing.xs),
        ],
        Flexible(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
        ),
      ],
    );

    final button = Material(
      color: onPressed == null ? surfaces.surfaceHigh : background,
      shape: RoundedRectangleBorder(
        borderRadius: AppSpacing.borderRadiusMd,
        side: onPressed == null ? BorderSide(color: surfaces.borderSubtle) : side,
      ),
      child: InkWell(
        onTap: onPressed,
        borderRadius: AppSpacing.borderRadiusMd,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: compact ? 38 : AppSpacing.minTouchTarget,
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? AppSpacing.sm : AppSpacing.md,
              vertical: compact ? AppSpacing.xs : AppSpacing.sm,
            ),
            child: Center(
              widthFactor: isExpanded ? null : 1,
              child: DefaultTextStyle.merge(
                style: Theme.of(context).textTheme.labelLarge!.copyWith(
                      color: effectiveForeground,
                    ),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );

    return isExpanded ? SizedBox(width: double.infinity, child: button) : button;
  }
}
