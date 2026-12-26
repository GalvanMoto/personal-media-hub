import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';

enum AppButtonVariant { primary, tonal, outlined, destructive }

/// Restrained, high-contrast button component aligned to the dark/AMOLED design system.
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

    final (background, foreground, side) = switch (variant) {
      AppButtonVariant.primary => (
          AppColors.primary,
          const Color(0xFF0A0F1F),
          BorderSide.none,
        ),
      AppButtonVariant.tonal => (
          AppColors.primaryContainer,
          AppColors.textPrimary,
          BorderSide(color: surfaces.borderSubtle),
        ),
      AppButtonVariant.outlined => (
          Colors.transparent,
          AppColors.textPrimary,
          BorderSide(color: surfaces.border),
        ),
      AppButtonVariant.destructive => (
          AppColors.errorContainer,
          AppColors.error,
          BorderSide(color: AppColors.error.withValues(alpha: 0.35)),
        ),
    };

    final child = Row(
      mainAxisSize: isExpanded ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 18, color: onPressed == null ? AppColors.textDisabled : foreground),
          const SizedBox(width: AppSpacing.xs),
        ],
        Flexible(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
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
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: DefaultTextStyle.merge(
            style: Theme.of(context).textTheme.labelLarge!.copyWith(
                  color: onPressed == null ? AppColors.textDisabled : foreground,
                ),
            child: child,
          ),
        ),
      ),
    );

    return isExpanded ? SizedBox(width: double.infinity, child: button) : button;
  }
}
