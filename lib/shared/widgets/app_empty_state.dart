import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';
import 'app_button.dart';
import 'app_group.dart';

/// Says what is going on and what to do next, for empty, error and no-access states.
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
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconBadge(icon: icon, color: accentColor ?? context.surfaces.accent, size: 72),
            const SizedBox(height: AppSpacing.lg),
            Text(title, style: textTheme.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.xs),
            Text(description, style: textTheme.bodyMedium, textAlign: TextAlign.center),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: AppSpacing.xl),
              AppButton(label: actionLabel!, onPressed: onAction),
            ],
            if (secondaryLabel != null && onSecondaryAction != null) ...[
              const SizedBox(height: AppSpacing.xxs),
              TextButton(onPressed: onSecondaryAction, child: Text(secondaryLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Nothing matched what was typed.
class NoMatches extends StatelessWidget {
  const NoMatches({required this.query, super.key});

  final String query;

  @override
  Widget build(BuildContext context) => AppEmptyState(
        icon: Icons.search_off_rounded,
        title: 'No matches for "$query"',
        description: 'Check the spelling, or try fewer words.',
      );
}
