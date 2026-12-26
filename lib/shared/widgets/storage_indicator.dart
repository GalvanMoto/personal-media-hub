import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utilities/formatters.dart';
import '../models/media_models.dart';

/// Displays REAL device storage stats sourced from Kotlin `StatFs` via Pigeon.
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
        'Device storage telemetry unavailable on this platform.',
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
          label: 'Storage used ${(usedRatio * 100).round()} percent',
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

/// Displays REAL connection status for Google Drive, YouTube, and Casting.
class ConnectionStatusTile extends StatelessWidget {
  const ConnectionStatusTile({
    required this.service,
    required this.icon,
    this.onTap,
    super.key,
  });

  final ConnectedServiceStatus service;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final surfaces = context.surfaces;
    final dotColor = service.isConnected ? surfaces.success : surfaces.textTertiary;

    return InkWell(
      onTap: onTap,
      borderRadius: AppSpacing.borderRadiusMd,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: AppSpacing.xs + 2,
        ),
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
                    service.name,
                    style: textTheme.titleSmall!.copyWith(color: surfaces.textPrimary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 1),
                  Text(
                    service.detail,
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
                color: service.isConnected ? surfaces.successContainer : surfaces.surfaceHigh,
                borderRadius: const BorderRadius.all(Radius.circular(AppSpacing.radiusPill)),
                border: Border.all(
                  color: service.isConnected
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
                    service.statusLabel,
                    style: textTheme.labelSmall!.copyWith(
                      color: service.isConnected ? surfaces.success : surfaces.textSecondary,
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
