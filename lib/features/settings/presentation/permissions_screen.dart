import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/platform/generated/system_api.g.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_empty_state.dart';
import '../../../shared/widgets/app_loading.dart';
import '../../../shared/widgets/media_card.dart';

/// Centralized Android permission status & contextual request screen.
/// Automatically refreshes on app resume so revocations and Settings returns
/// reflect real OS state immediately.
class PermissionsScreen extends ConsumerWidget {
  const PermissionsScreen({super.key});

  String _statusLabel(PermissionStatusDto status) => switch (status) {
        PermissionStatusDto.granted => 'Granted',
        PermissionStatusDto.limitedAccess => 'Limited Access',
        PermissionStatusDto.denied => 'Denied',
        PermissionStatusDto.permanentlyDenied => 'Permanently Denied',
        PermissionStatusDto.restricted => 'Restricted',
        PermissionStatusDto.notRequested => 'Not Requested',
        PermissionStatusDto.notApplicable => 'Not Applicable',
      };

  Color _statusColor(BuildContext context, PermissionStatusDto status) {
    final s = context.surfaces;
    return switch (status) {
      PermissionStatusDto.granted => s.success,
      PermissionStatusDto.limitedAccess => s.warning,
      PermissionStatusDto.denied || PermissionStatusDto.permanentlyDenied => s.error,
      PermissionStatusDto.restricted => s.warning,
      PermissionStatusDto.notRequested => s.textSecondary,
      PermissionStatusDto.notApplicable => s.textTertiary,
    };
  }

  Color _statusBg(BuildContext context, PermissionStatusDto status) {
    final s = context.surfaces;
    return switch (status) {
      PermissionStatusDto.granted => s.successContainer,
      PermissionStatusDto.limitedAccess || PermissionStatusDto.restricted => s.warningContainer,
      PermissionStatusDto.denied || PermissionStatusDto.permanentlyDenied => s.errorContainer,
      PermissionStatusDto.notRequested || PermissionStatusDto.notApplicable => s.surfaceHigh,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final permsAsync = ref.watch(permissionsProvider);
    final surfaces = context.surfaces;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Permissions'),
        actions: [
          IconButton(
            tooltip: 'Refresh permissions',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => unawaited(ref.read(permissionsProvider.notifier).refresh()),
          ),
          IconButton(
            tooltip: 'Open Android app settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => unawaited(ref.read(systemPlatformServiceProvider).openAppSettings()),
          ),
        ],
      ),
      body: permsAsync.when(
        loading: () => const LoadingSkeleton(itemCount: 6),
        error: (err, _) => AppEmptyState(
          icon: Icons.error_outline_rounded,
          title: 'Unable to Read Permissions',
          description: '$err',
          actionLabel: 'Retry',
          onAction: () => unawaited(ref.read(permissionsProvider.notifier).refresh()),
        ),
        data: (entries) {
          final grouped = <String, List<PermissionEntryDto>>{};
          for (final entry in entries) {
            grouped.putIfAbsent(entry.category, () => <PermissionEntryDto>[]).add(entry);
          }
          const categoryOrder = ['Media', 'Notifications', 'Casting & Devices'];
          final orderedKeys = [
            ...categoryOrder.where(grouped.containsKey),
            ...grouped.keys.where((k) => !categoryOrder.contains(k)),
          ];

          return ListView(
            padding: AppSpacing.screenPadding,
            children: [
              MediaCard(
                padding: AppSpacing.cardPadding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.shield_outlined, size: 18, color: surfaces.accent),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            'Contextual Android Permissions',
                            style: textTheme.titleSmall!.copyWith(color: surfaces.textPrimary),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Permissions are requested only when needed. Returning from Android '
                      'Settings refreshes live statuses automatically. Android 14+ selected-photo '
                      'access is supported honestly.',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              ...orderedKeys.map((category) {
                final items = grouped[category]!;
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(left: 2, bottom: AppSpacing.xs),
                        child: Text(
                          category.toUpperCase(),
                          style: textTheme.labelSmall!.copyWith(
                            color: surfaces.textTertiary,
                            letterSpacing: 0.9,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      ...items.map((entry) {
                        final fg = _statusColor(context, entry.status);
                        final bg = _statusBg(context, entry.status);
                        final isNotApplicable = entry.status == PermissionStatusDto.notApplicable;
                        final isGranted = entry.status == PermissionStatusDto.granted;
                        final showOpenSettings = entry.status == PermissionStatusDto.denied ||
                            entry.status == PermissionStatusDto.permanentlyDenied ||
                            entry.status == PermissionStatusDto.restricted ||
                            entry.status == PermissionStatusDto.limitedAccess;

                        return Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                          child: MediaCard(
                            padding: AppSpacing.cardPadding,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            entry.title,
                                            style: textTheme.titleSmall!.copyWith(
                                              color: isNotApplicable
                                                  ? surfaces.textTertiary
                                                  : surfaces.textPrimary,
                                            ),
                                          ),
                                          if (entry.androidPermission.isNotEmpty) ...[
                                            const SizedBox(height: 2),
                                            Text(
                                              entry.androidPermission,
                                              style: textTheme.labelSmall!.copyWith(
                                                color: surfaces.textTertiary,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.xs),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: bg,
                                        borderRadius: const BorderRadius.all(
                                          Radius.circular(AppSpacing.radiusPill),
                                        ),
                                      ),
                                      child: Text(
                                        _statusLabel(entry.status),
                                        style: textTheme.labelSmall!.copyWith(
                                          color: fg,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(entry.rationale, style: textTheme.bodySmall),
                                if (!isNotApplicable && (!isGranted || entry.key == 'notifications')) ...[
                                  const SizedBox(height: AppSpacing.sm),
                                  Wrap(
                                    spacing: AppSpacing.xs,
                                    runSpacing: AppSpacing.xs,
                                    children: [
                                      if (entry.canRequestInApp)
                                        AppButton(
                                          label: entry.status == PermissionStatusDto.limitedAccess
                                              ? 'Manage Selection'
                                              : 'Request',
                                          variant: AppButtonVariant.tonal,
                                          compact: true,
                                          onPressed: () async {
                                            await ref
                                                .read(permissionsProvider.notifier)
                                                .request(entry.key);
                                            if (entry.category == 'Media' &&
                                                entry.key != 'media_location') {
                                              unawaited(
                                                ref
                                                    .read(mediaSyncProvider.notifier)
                                                    .startFullScan(),
                                              );
                                            }
                                          },
                                        ),
                                      if (entry.key == 'notifications')
                                        AppButton(
                                          label: 'Notification Settings',
                                          variant: AppButtonVariant.outlined,
                                          compact: true,
                                          onPressed: () => unawaited(
                                            ref
                                                .read(systemPlatformServiceProvider)
                                                .openNotificationSettings(),
                                          ),
                                        )
                                      else if (showOpenSettings)
                                        AppButton(
                                          label: 'Open App Settings',
                                          variant: AppButtonVariant.outlined,
                                          compact: true,
                                          onPressed: () => unawaited(
                                            ref.read(systemPlatformServiceProvider).openAppSettings(),
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }
}
