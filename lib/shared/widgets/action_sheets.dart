import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';

/// Shared real sort direction/field modal sheet.
class SortSheet<T extends Enum> extends StatelessWidget {
  const SortSheet({
    required this.title,
    required this.options,
    required this.labelBuilder,
    required this.selected,
    required this.ascending,
    required this.onApply,
    super.key,
  });

  final String title;
  final List<T> options;
  final String Function(T option) labelBuilder;
  final T selected;
  final bool ascending;
  final void Function(T field, bool ascending) onApply;

  static Future<void> show<T extends Enum>(
    BuildContext context, {
    required String title,
    required List<T> options,
    required String Function(T option) labelBuilder,
    required T selected,
    required bool ascending,
    required void Function(T field, bool ascending) onApply,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      builder: (_) => SortSheet<T>(
        title: title,
        options: options,
        labelBuilder: labelBuilder,
        selected: selected,
        ascending: ascending,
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
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(title, style: textTheme.titleLarge)),
                TextButton.icon(
                  onPressed: () {
                    onApply(selected, !ascending);
                    Navigator.of(context).pop();
                  },
                  icon: Icon(
                    ascending ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                    size: 16,
                  ),
                  label: Text(ascending ? 'Ascending' : 'Descending'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            ...options.map((opt) {
              final isSelected = opt == selected;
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
                  labelBuilder(opt),
                  style: textTheme.bodyLarge!.copyWith(
                    color: isSelected ? surfaces.accent : surfaces.textPrimary,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
                onTap: () {
                  onApply(opt, ascending);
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

class RealActionItem {
  const RealActionItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.subtitle,
    this.isDestructive = false,
  });

  final IconData icon;
  final String label;
  final String? subtitle;
  final bool isDestructive;
  final VoidCallback onTap;
}

class RealActionSheet extends StatelessWidget {
  const RealActionSheet({
    required this.title,
    this.subtitle,
    required this.actions,
    super.key,
  });

  final String title;
  final String? subtitle;
  final List<RealActionItem> actions;

  static Future<void> show(
    BuildContext context, {
    required String title,
    String? subtitle,
    required List<RealActionItem> actions,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      builder: (_) => RealActionSheet(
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
              Text(subtitle!, style: textTheme.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
            ],
            const SizedBox(height: AppSpacing.sm),
            const Divider(),
            ...actions.map((a) {
              final color = a.isDestructive ? surfaces.error : surfaces.textPrimary;
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                leading: Icon(a.icon, color: color, size: 22),
                title: Text(a.label, style: textTheme.bodyLarge!.copyWith(color: color)),
                subtitle: a.subtitle != null ? Text(a.subtitle!, style: textTheme.bodySmall) : null,
                onTap: () {
                  Navigator.of(context).pop();
                  a.onTap();
                },
              );
            }),
          ],
        ),
      ),
    );
  }
}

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
              style: Theme.of(context).textTheme.titleSmall!.copyWith(color: surfaces.textPrimary),
            ),
          ),
          if (onSelectAll != null)
            TextButton(onPressed: onSelectAll, child: const Text('Select all')),
          ...actions,
        ],
      ),
    );
  }
}
