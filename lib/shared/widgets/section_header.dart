import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';

/// Heading above a group, with an optional action at the end of the line.
class SectionHeader extends StatelessWidget {
  const SectionHeader({required this.title, this.actionLabel, this.onAction, super.key});

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final label = actionLabel;
    return Padding(
      padding: const EdgeInsets.only(left: AppSpacing.xxs),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  style: textTheme.titleLarge!.copyWith(fontSize: 17),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            if (label != null && onAction != null)
              TextButton(onPressed: onAction, child: Text(label)),
          ],
        ),
      ),
    );
  }
}
