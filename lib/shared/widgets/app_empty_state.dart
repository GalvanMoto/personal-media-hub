import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';
import 'app_button.dart';

/// Theme-aware empty, error, offline, and permission-denied presentation view.
class AppEmptyState extends StatelessWidget {
  const AppEmptyState({
    required this.icon,
    required this.title,
    required this.description,
    this.actionLabel,
    this.onAction,
    this.secondaryLabel,
    this.onSecondaryAction,
    this.accentColor,
    super.key,
  });

  final IconData icon;
  final String title;
  final String description;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondaryAction;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final surfaces = context.surfaces;
    final effectiveAccent = accentColor ?? surfaces.accent;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: surfaces.surfaceElevated,
                  borderRadius: AppSpacing.borderRadiusLg,
                  border: Border.all(color: surfaces.borderSubtle),
                ),
                child: Icon(icon, size: 26, color: effectiveAccent),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                title,
                style: textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                description,
                style: textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: AppSpacing.lg),
                AppButton(
                  label: actionLabel!,
                  onPressed: onAction,
                  variant: AppButtonVariant.tonal,
                ),
              ],
              if (secondaryLabel != null && onSecondaryAction != null) ...[
                const SizedBox(height: AppSpacing.xs),
                AppButton(
                  label: secondaryLabel!,
                  onPressed: onSecondaryAction,
                  variant: AppButtonVariant.outlined,
                  compact: true,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Alias matching Phase 2 design-system naming.
typedef EmptyState = AppEmptyState;
