import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utilities/formatters.dart';

/// Displays REAL device storage stats sourced from Kotlin `StatFs`.
/// Never invents fictional byte figures when unavailable.
class StorageIndicator extends StatelessWidget {
  const StorageIndicator({
    required this.totalBytes,
    required this.availableBytes,
    this.isAvailable = true,
    super.key,
  });

  final int totalBytes;
  final int availableBytes;
  final bool isAvailable;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final surfaces = context.surfaces;

    if (!isAvailable || totalBytes <= 0) {
      return Text(
        'Device storage telemetry unavailable.',
        style: textTheme.bodyMedium,
      );
    }

    final clampedAvailable = availableBytes.clamp(0, totalBytes);
    final usedBytes = totalBytes - clampedAvailable;
    final usedRatio = (usedBytes / totalBytes).clamp(0.0, 1.0);
    final isLow = usedRatio >= 0.90;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${AppFormatters.formatBytes(usedBytes)} used',
                style: textTheme.titleSmall!.copyWith(color: surfaces.textPrimary),
              ),
            ),
            Text(
              '${AppFormatters.formatBytes(clampedAvailable)} free',
              style: textTheme.bodySmall!.copyWith(
                color: isLow ? surfaces.warning : surfaces.textSecondary,
                fontWeight: isLow ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Semantics(
          label: 'Device storage used ${(usedRatio * 100).round()} percent',
          child: ClipRRect(
            borderRadius: const BorderRadius.all(Radius.circular(AppSpacing.radiusPill)),
            child: LinearProgressIndicator(
              value: usedRatio,
              minHeight: 8,
              backgroundColor: surfaces.surfaceHigh,
              valueColor: AlwaysStoppedAnimation<Color>(
                isLow ? surfaces.warning : surfaces.accent,
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Total: ${AppFormatters.formatBytes(totalBytes)}', style: textTheme.bodySmall),
            Text('${(usedRatio * 100).round()}% occupied', style: textTheme.bodySmall),
          ],
        ),
      ],
    );
  }
}

/// Real status row for external integrations (Drive / YouTube / Cast / Network).
class RealStatusTile extends StatelessWidget {
  const RealStatusTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.statusLabel,
    required this.isActive,
    this.onTap,
    super.key,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String statusLabel;
  final bool isActive;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final surfaces = context.surfaces;
    final dotColor = isActive ? surfaces.success : surfaces.textTertiary;

    return InkWell(
      onTap: onTap,
      borderRadius: AppSpacing.borderRadiusMd,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: AppSpacing.xs + 2),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: surfaces.surfaceHigh,
                borderRadius: AppSpacing.borderRadiusSm,
              ),
              child: Icon(icon, size: 20, color: surfaces.textSecondary),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: textTheme.titleSmall!.copyWith(color: surfaces.textPrimary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    style: textTheme.bodySmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: isActive ? surfaces.successContainer : surfaces.surfaceHigh,
                borderRadius: const BorderRadius.all(Radius.circular(AppSpacing.radiusPill)),
                border: Border.all(
                  color: isActive
                      ? surfaces.success.withValues(alpha: 0.35)
                      : surfaces.borderSubtle,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    statusLabel,
                    style: textTheme.labelSmall!.copyWith(
                      color: isActive ? surfaces.success : surfaces.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
