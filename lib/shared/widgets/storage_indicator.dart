import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utilities/formatters.dart';

class StorageShare {
  const StorageShare(this.label, this.bytes, this.color);

  final String label;
  final int bytes;
  final Color color;
}

/// The phone's storage as one bar. Media shares are measured from the library;
/// whatever else is in use shows as "Other".
class StorageIndicator extends StatelessWidget {
  const StorageIndicator({
    required this.totalBytes,
    required this.availableBytes,
    this.shares = const <StorageShare>[],
    super.key,
  });

  final int totalBytes;
  final int availableBytes;
  final List<StorageShare> shares;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final surfaces = context.surfaces;
    if (totalBytes <= 0) {
      return Text("Android didn't report how much storage is in use.", style: textTheme.bodyMedium);
    }

    final free = availableBytes.clamp(0, totalBytes);
    final used = totalBytes - free;
    final isLow = used / totalBytes >= 0.9;
    final shown = shares.where((s) => s.bytes > 0).toList();
    final known = shown.fold<int>(0, (sum, s) => sum + s.bytes);
    final other = StorageShare(
      shown.isEmpty ? 'In use' : 'Other',
      (used - known).clamp(0, used),
      shown.isEmpty ? (isLow ? surfaces.warning : surfaces.accent) : surfaces.textTertiary,
    );
    final segments = [...shown, if (other.bytes > 0) other];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Text(
                '${AppFormatters.formatBytes(used)} used',
                style: textTheme.titleLarge,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text(
              '${AppFormatters.formatBytes(free)} free',
              style: textTheme.bodyMedium!.copyWith(color: isLow ? surfaces.warning : null),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Semantics(
          label: '${(used / totalBytes * 100).round()} percent of storage used',
          child: ClipRRect(
            borderRadius: AppSpacing.borderRadiusPill,
            child: ColoredBox(
              color: surfaces.surfaceHigh,
              child: SizedBox(
                height: 12,
                child: Row(
                  children: [
                    for (final s in segments) ...[
                      Expanded(
                        flex: (s.bytes / totalBytes * 1000).ceil(),
                        child: ColoredBox(color: s.color, child: const SizedBox.expand()),
                      ),
                      const SizedBox(width: 2),
                    ],
                    Expanded(flex: (free / totalBytes * 1000).ceil(), child: const SizedBox()),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (shown.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: 6,
            children: [
              for (final s in segments)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(color: s.color, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${s.label} ${AppFormatters.formatBytes(s.bytes)}',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
            ],
          ),
        ],
      ],
    );
  }
}
