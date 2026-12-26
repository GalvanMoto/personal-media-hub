import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';
import '../models/media_models.dart';

/// Generic reusable sort configuration modal sheet.
class SortBottomSheet<T extends Enum> extends StatelessWidget {
  const SortBottomSheet({
    required this.title,
    required this.options,
    required this.labelBuilder,
    required this.current,
    required this.onApply,
    super.key,
  });

  final String title;
  final List<T> options;
  final String Function(T option) labelBuilder;
  final SortConfig<T> current;
  final ValueChanged<SortConfig<T>> onApply;

  static Future<void> show<T extends Enum>(
    BuildContext context, {
    required String title,
    required List<T> options,
    required String Function(T option) labelBuilder,
    required SortConfig<T> current,
    required ValueChanged<SortConfig<T>> onApply,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      builder: (_) => SortBottomSheet<T>(
        title: title,
        options: options,
        labelBuilder: labelBuilder,
        current: current,
        onApply: onApply,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final surfaces = context.surfaces;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(title, style: textTheme.titleLarge)),
                TextButton.icon(
                  onPressed: () {
                    onApply(current.copyWith(ascending: !current.ascending));
                    Navigator.of(context).pop();
                  },
                  icon: Icon(
                    current.ascending
                        ? Icons.arrow_upward_rounded
                        : Icons.arrow_downward_rounded,
                    size: 16,
                  ),
                  label: Text(current.ascending ? 'Ascending' : 'Descending'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            ...options.map((option) {
              final isSelected = option == current.field;
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                shape: const RoundedRectangleBorder(borderRadius: AppSpacing.borderRadiusMd),
                leading: Icon(
                  isSelected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_off_rounded,
                  color: isSelected ? surfaces.accent : surfaces.textTertiary,
                ),
                title: Text(
                  labelBuilder(option),
                  style: textTheme.bodyLarge!.copyWith(
                    color: isSelected ? surfaces.accent : surfaces.textPrimary,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
                onTap: () {
                  onApply(current.copyWith(field: option));
                  Navigator.of(context).pop();
                },
              );
            }),
          ],
        ),
      ),
    );
  }
}

/// Action descriptor rendered inside [MediaActionSheet].
class MediaActionItem {
  const MediaActionItem({
    required this.icon,
    required this.label,
    this.subtitle,
    this.isDestructive = false,
    this.trailingBadge,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String? subtitle;
  final bool isDestructive;
  final String? trailingBadge;
  final VoidCallback? onTap;
}

/// Reusable context-menu sheet for media, folder, and file items.
class MediaActionSheet extends StatelessWidget {
  const MediaActionSheet({
    required this.title,
    this.subtitle,
    required this.actions,
    super.key,
  });

  final String title;
  final String? subtitle;
  final List<MediaActionItem> actions;

  static Future<void> show(
    BuildContext context, {
    required String title,
    String? subtitle,
    required List<MediaActionItem> actions,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      builder: (_) => MediaActionSheet(
        title: title,
        subtitle: subtitle,
        actions: actions,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final surfaces = context.surfaces;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: textTheme.titleLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
            if (subtitle != null) ...[
              const SizedBox(height: 2),
              Text(subtitle!, style: textTheme.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
            const SizedBox(height: AppSpacing.sm),
            const Divider(),
            const SizedBox(height: AppSpacing.xxs),
            ...actions.map((action) {
              final color = action.isDestructive
                  ? surfaces.error
                  : (action.onTap == null ? surfaces.textDisabled : surfaces.textPrimary);
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                shape: const RoundedRectangleBorder(borderRadius: AppSpacing.borderRadiusMd),
                enabled: action.onTap != null,
                leading: Icon(action.icon, color: color, size: 22),
                title: Text(action.label, style: textTheme.bodyLarge!.copyWith(color: color)),
                subtitle: action.subtitle != null
                    ? Text(action.subtitle!, style: textTheme.bodySmall)
                    : null,
                trailing: action.trailingBadge != null
                    ? Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: surfaces.surfaceHigh,
                          borderRadius: AppSpacing.borderRadiusXs,
                          border: Border.all(color: surfaces.borderSubtle),
                        ),
                        child: Text(
                          action.trailingBadge!,
                          style: textTheme.labelSmall,
                        ),
                      )
                    : null,
                onTap: action.onTap == null
                    ? null
                    : () {
                        Navigator.of(context).pop();
                        action.onTap!();
                      },
              );
            }),
          ],
        ),
      ),
    );
  }
}

/// Contextual multi-selection bar shown above library grids/lists.
class SelectionToolbar extends StatelessWidget {
  const SelectionToolbar({
    required this.selectedCount,
    required this.onClear,
    this.onSelectAll,
    this.actions = const <Widget>[],
    super.key,
  });

  final int selectedCount;
  final VoidCallback onClear;
  final VoidCallback? onSelectAll;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return Container(
      margin: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.xs),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 4),
      decoration: BoxDecoration(
        color: surfaces.accentContainer,
        borderRadius: AppSpacing.borderRadiusMd,
        border: Border.all(color: surfaces.accent.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Clear selection',
            onPressed: onClear,
            icon: Icon(Icons.close_rounded, color: surfaces.textPrimary, size: 20),
          ),
          Expanded(
            child: Text(
              '$selectedCount selected',
              style: Theme.of(context).textTheme.titleSmall!.copyWith(
                    color: surfaces.textPrimary,
                  ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (onSelectAll != null)
            TextButton(
              onPressed: onSelectAll,
              child: const Text('Select all'),
            ),
          ...actions,
        ],
      ),
    );
  }
}
