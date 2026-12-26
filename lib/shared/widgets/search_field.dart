import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';

/// Pill search box with a clear button.
class SearchField extends StatelessWidget {
  const SearchField({
    required this.controller,
    required this.hintText,
    this.autofocus = false,
    this.onChanged,
    this.onSubmitted,
    super.key,
  });

  final TextEditingController controller;
  final String hintText;
  final bool autofocus;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return Material(
      color: surfaces.surfaceElevated,
      shape: const StadiumBorder(),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
        child: Row(
          children: [
            const SizedBox(width: AppSpacing.md),
            Icon(Icons.search_rounded, size: 21, color: surfaces.textTertiary),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: controller,
                autofocus: autofocus,
                onChanged: onChanged,
                onSubmitted: onSubmitted,
                onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
                textInputAction: TextInputAction.search,
                style: Theme.of(context).textTheme.bodyLarge,
                decoration: InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  hintText: hintText,
                  hintMaxLines: 1,
                ),
              ),
            ),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (_, value, _) => value.text.isEmpty
                  ? const SizedBox(width: AppSpacing.md)
                  : IconButton(
                      tooltip: 'Clear search',
                      icon: Icon(Icons.cancel_rounded, size: 19, color: surfaces.textTertiary),
                      onPressed: () {
                        controller.clear();
                        onChanged?.call('');
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Selectable pill used to switch between views of the same page.
class AppFilterChip extends StatelessWidget {
  const AppFilterChip({
    required this.label,
    required this.selected,
    required this.onSelected,
    this.onClear,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  /// Shows a close mark: the chip is a filter that tapping removes.
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final ink = selected ? surfaces.onAccent : surfaces.textSecondary;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? surfaces.accent : surfaces.surfaceElevated,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onClear ?? onSelected,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 36),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 200),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelLarge!.copyWith(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: ink,
                          ),
                    ),
                  ),
                  if (onClear != null) ...[
                    const SizedBox(width: 6),
                    Icon(Icons.close_rounded, size: 16, color: ink),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Horizontally scrolling line of chips that bleeds to the page edges.
class ChipBar extends StatelessWidget {
  const ChipBar({required this.gutter, required this.children, super.key});

  final double gutter;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.symmetric(horizontal: gutter, vertical: 6),
      child: Row(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(width: AppSpacing.xs),
            children[i],
          ],
        ],
      ),
    );
  }
}
