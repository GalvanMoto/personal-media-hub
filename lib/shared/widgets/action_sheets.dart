import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/database/daos/media_library_dao.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';
import 'app_group.dart';
import 'glass.dart';

/// Floating panel that rises from the bottom, clear of the screen edges. Scrolls when
/// it does not fit, so it works in landscape too.
Future<T?> showAppSheet<T>(
  BuildContext context, {
  required String title,
  String? subtitle,
  required List<Widget> Function(BuildContext context) children,
}) {
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    elevation: 0,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (context) {
      final surfaces = context.surfaces;
      final textTheme = Theme.of(context).textTheme;
      final media = MediaQuery.of(context);
      return Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.sm,
          0,
          AppSpacing.sm,
          math.max(media.padding.bottom, AppSpacing.sm),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: media.size.height * 0.82),
          child: CustomPaint(
            foregroundPainter: ContourPainter(
              borderRadius: AppSpacing.borderRadiusSheet,
              brightness: Theme.of(context).brightness,
            ),
            child: Material(
              color: surfaces.surfaceElevated,
              borderRadius: AppSpacing.borderRadiusSheet,
              clipBehavior: Clip.antiAlias,
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        margin: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: surfaces.border,
                          borderRadius: AppSpacing.borderRadiusPill,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 4, AppSpacing.lg, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: textTheme.titleLarge,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (subtitle != null)
                            Text(
                              subtitle,
                              style: textTheme.bodySmall,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      ),
                    ),
                    ...children(context),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// Lets the user pick one of several options. Resolves to null when dismissed.
Future<T?> showChoiceSheet<T>(
  BuildContext context, {
  required String title,
  required List<T> options,
  required String Function(T option) labelBuilder,
  required T selected,
}) {
  return showAppSheet<T>(
    context,
    title: title,
    children: (context) => [
      for (final option in options)
        AppRow(
          title: labelBuilder(option),
          titleColor: option == selected ? context.surfaces.accent : null,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 10),
          trailing: option == selected
              ? Icon(Icons.check_rounded, color: context.surfaces.accent)
              : null,
          onTap: () => Navigator.of(context).pop(option),
        ),
    ],
  );
}

/// Sort field and direction. Picking the current field again keeps it.
abstract final class SortSheet {
  static Future<void> show<T extends Enum>(
    BuildContext context, {
    required String title,
    required List<T> options,
    required String Function(T option) labelBuilder,
    required T selected,
    required bool ascending,
    required void Function(T field, bool ascending) onApply,
  }) {
    return showAppSheet<void>(
      context,
      title: title,
      children: (context) => [
        for (final option in options)
          AppRow(
            title: labelBuilder(option),
            titleColor: option == selected ? context.surfaces.accent : null,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 10),
            trailing: option == selected
                ? Icon(Icons.check_rounded, color: context.surfaces.accent)
                : null,
            onTap: () {
              onApply(option, ascending);
              Navigator.of(context).pop();
            },
          ),
        const Divider(indent: AppSpacing.lg, endIndent: AppSpacing.lg),
        AppRow(
          title: 'Reverse order',
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 10),
          trailing: Icon(
            ascending ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
            color: context.surfaces.textSecondary,
          ),
          onTap: () {
            onApply(selected, !ascending);
            Navigator.of(context).pop();
          },
        ),
      ],
    );
  }
}

class SheetAction {
  const SheetAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isDestructive = false,
  });

  final IconData icon;
  final String label;
  final bool isDestructive;
  final VoidCallback onTap;
}

/// What can be done with one item.
Future<void> showActionSheet(
  BuildContext context, {
  required String title,
  String? subtitle,
  required List<SheetAction> actions,
}) {
  return showAppSheet<void>(
    context,
    title: title,
    subtitle: subtitle,
    children: (context) => [
      for (final action in actions)
        AppRow(
          title: action.label,
          icon: action.icon,
          iconColor: action.isDestructive ? context.surfaces.error : null,
          titleColor: action.isDestructive ? context.surfaces.error : null,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 8),
          onTap: () {
            Navigator.of(context).pop();
            action.onTap();
          },
        ),
    ],
  );
}

/// Asks before something that cannot be undone. The button repeats the action's name.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String actionLabel,
  bool isDestructive = true,
}) async {
  final surfaces = context.surfaces;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: isDestructive
              ? FilledButton.styleFrom(
                  backgroundColor: surfaces.errorContainer,
                  foregroundColor: surfaces.error,
                )
              : null,
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(actionLabel),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

/// Asks for a name. Resolves to null when cancelled or left blank.
Future<String?> promptForName(
  BuildContext context, {
  required String title,
  required String label,
  required String actionLabel,
  String initial = '',
}) async {
  final result = await showDialog<String>(
    context: context,
    builder: (_) => _NameDialog(
      title: title,
      label: label,
      actionLabel: actionLabel,
      initial: initial,
    ),
  );
  final name = result?.trim() ?? '';
  return name.isEmpty ? null : name;
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({
    required this.title,
    required this.label,
    required this.actionLabel,
    required this.initial,
  });

  final String title;
  final String label;
  final String actionLabel;
  final String initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final TextEditingController _controller = TextEditingController(text: widget.initial)
    ..selection = TextSelection(baseOffset: 0, extentOffset: widget.initial.length);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (_controller.text.trim().isNotEmpty) Navigator.of(context).pop(_controller.text);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      scrollable: true,
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        style: Theme.of(context).textTheme.bodyLarge,
        decoration: InputDecoration(labelText: widget.label),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _controller,
          builder: (_, value, _) => FilledButton(
            onPressed: value.text.trim().isEmpty ? null : _submit,
            child: Text(widget.actionLabel),
          ),
        ),
      ],
    );
  }
}

/// Short confirmation of what just happened, with an optional way back.
void showMessage(
  BuildContext context,
  String message, {
  String? actionLabel,
  VoidCallback? onAction,
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        persist: false,
        action: actionLabel == null || onAction == null
            ? null
            : SnackBarAction(label: actionLabel, onPressed: onAction),
      ),
    );
}

/// Actions for the items picked by long-pressing. Floats above the navigation.
class SelectionBar extends StatelessWidget {
  const SelectionBar({required this.count, required this.onClear, required this.actions, super.key});

  final int count;
  final VoidCallback onClear;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return GlassSurface(
      child: SizedBox(
        height: 60,
        child: Row(
          children: [
            const SizedBox(width: 6),
            IconButton(
              tooltip: 'Clear selection',
              onPressed: onClear,
              icon: const Icon(Icons.close_rounded),
            ),
            Expanded(
              child: Text(
                '$count selected',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            ...actions,
            const SizedBox(width: 6),
          ],
        ),
      ),
    );
  }
}

/// A one-line heads-up inside a page, with something the user can do about it.
class NoticeRow extends StatelessWidget {
  const NoticeRow({required this.text, required this.actionLabel, required this.onAction, super.key});

  final String text;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return AppGroup(
      children: [
        AppRow(
          title: text,
          icon: Icons.info_outline_rounded,
          iconColor: context.surfaces.warning,
          trailing: TextButton(onPressed: onAction, child: Text(actionLabel)),
        ),
      ],
    );
  }
}

typedef PlaylistPick = ({bool isNew, String id, String name});

Future<PlaylistPick?> showPlaylistSheet(BuildContext context, List<PlaylistSummary> playlists) {
  return showAppSheet<PlaylistPick>(
    context,
    title: 'Add to playlist',
    children: (context) => [
      AppRow(
        title: 'New playlist',
        icon: Icons.add_rounded,
        iconColor: context.surfaces.accent,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 8),
        onTap: () => Navigator.of(context).pop((isNew: true, id: '', name: '')),
      ),
      for (final p in playlists)
        AppRow(
          title: p.name,
          subtitle: p.trackCount == 1 ? '1 song' : '${p.trackCount} songs',
          icon: Icons.queue_music_rounded,
          iconColor: context.surfaces.music,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 8),
          onTap: () => Navigator.of(context).pop((isNew: false, id: p.id, name: p.name)),
        ),
    ],
  );
}
