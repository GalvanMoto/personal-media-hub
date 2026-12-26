import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';
import 'media_card.dart';
import 'section_header.dart';

/// Rows gathered in one solid card, with an optional heading above.
class AppGroup extends StatelessWidget {
  const AppGroup({required this.children, this.title, this.footer, super.key});

  final String? title;
  final String? footer;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final heading = title;
    final note = footer;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (heading != null) SectionHeader(title: heading),
        MediaCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) const Divider(indent: AppSpacing.md, endIndent: AppSpacing.md),
                children[i],
              ],
            ],
          ),
        ),
        if (note != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, 0),
            child: Text(note, style: Theme.of(context).textTheme.bodySmall),
          ),
      ],
    );
  }
}

/// Tinted circle holding a row's icon.
class IconBadge extends StatelessWidget {
  const IconBadge({required this.icon, this.color, this.size = 38, super.key});

  final IconData icon;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tint = color ?? context.surfaces.textSecondary;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: tint.withValues(alpha: 0.16), shape: BoxShape.circle),
      child: Icon(icon, size: size * 0.53, color: tint),
    );
  }
}

/// One line in an [AppGroup] or list: icon or artwork, text, then a value or control.
class AppRow extends StatelessWidget {
  const AppRow({
    required this.title,
    this.subtitle,
    this.icon,
    this.iconColor,
    this.leading,
    this.value,
    this.trailing,
    this.titleColor,
    this.showChevron = false,
    this.selected = false,
    this.rounded = false,
    this.subtitleLines = 2,
    this.padding = const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 10),
    this.onTap,
    this.onLongPress,
    super.key,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Color? iconColor;
  final Widget? leading;
  final String? value;
  final Widget? trailing;
  final Color? titleColor;
  final bool showChevron;
  final bool selected;

  /// For rows that sit directly on the page rather than inside a card.
  final bool rounded;
  final int subtitleLines;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final textTheme = Theme.of(context).textTheme;
    final sub = subtitle;
    final end = value;
    final glyph = icon;
    final lead = leading ?? (glyph == null ? null : IconBadge(icon: glyph, color: iconColor));

    return Semantics(
      selected: selected ? true : null,
      child: Material(
        color: selected ? surfaces.accentContainer : Colors.transparent,
        borderRadius: rounded ? AppSpacing.borderRadiusMd : null,
        child: InkWell(
          borderRadius: rounded ? AppSpacing.borderRadiusMd : null,
          onTap: onTap,
          onLongPress: onLongPress,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 58),
            child: Padding(
              padding: padding,
              child: Row(
                children: [
                  if (lead != null) ...[lead, const SizedBox(width: 14)],
                  Expanded(
                    flex: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          maxLines: sub == null ? 2 : 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleMedium!.copyWith(color: titleColor),
                        ),
                        if (sub != null && sub.isNotEmpty) ...[
                          const SizedBox(height: 1),
                          Text(
                            sub,
                            maxLines: subtitleLines,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall,
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (end != null) ...[
                    const SizedBox(width: AppSpacing.sm),
                    Flexible(
                      flex: 2,
                      child: Text(
                        end,
                        textAlign: TextAlign.end,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodyMedium,
                      ),
                    ),
                  ],
                  if (trailing != null) ...[const SizedBox(width: AppSpacing.xs), trailing!],
                  if (showChevron) ...[
                    const SizedBox(width: AppSpacing.xxs),
                    Icon(Icons.chevron_right_rounded, size: 20, color: surfaces.textTertiary),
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

/// A row that is one big switch: tapping anywhere on it toggles.
class AppSwitchRow extends StatelessWidget {
  const AppSwitchRow({
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.icon,
    this.iconColor,
    super.key,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Color? iconColor;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: AppRow(
          title: title,
          subtitle: subtitle,
          icon: icon,
          iconColor: iconColor,
          onTap: () => onChanged(!value),
          trailing: Switch(value: value, onChanged: onChanged),
        ),
      );
}
