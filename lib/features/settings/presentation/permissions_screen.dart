import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/platform/generated/system_api.g.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/media_actions.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_group.dart';
import '../../../shared/widgets/app_loading.dart';
import '../../../shared/widgets/app_page.dart';
import '../../../shared/widgets/media_feed.dart';

/// What the app may use, in plain words, with one button that does the right thing for
/// each. Statuses refresh by themselves on return from Android settings.
class PermissionsScreen extends ConsumerWidget {
  const PermissionsScreen({super.key});

  static (String, Color) _status(BuildContext context, PermissionStatusDto status) {
    final s = context.surfaces;
    return switch (status) {
      PermissionStatusDto.granted => ('Allowed', s.success),
      PermissionStatusDto.limitedAccess => ('Only the items you picked', s.warning),
      PermissionStatusDto.notRequested => ('Not allowed yet', s.textSecondary),
      PermissionStatusDto.restricted => ('Blocked by the phone', s.warning),
      _ => ('Not allowed', s.error),
    };
  }

  Future<void> _change(WidgetRef ref, PermissionEntryDto entry) async {
    if (entry.isMediaLibrary) return requestAccess(ref, entry);
    if (entry.canRequestInApp) {
      await ref.read(permissionsProvider.notifier).request(entry.key);
      return;
    }
    final platform = ref.read(systemPlatformServiceProvider);
    await (entry.key == 'notifications'
        ? platform.openNotificationSettings()
        : platform.openAppSettings());
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppPage(
      title: 'Permissions',
      maxContentWidth: AppSpacing.readableWidth,
      slivers: (context, layout) => ref.watch(permissionsProvider).when(
            loading: () => [layout.box(const LoadingSkeleton())],
            error: (_, _) => [
              LoadErrorSliver(
                onRetry: () => unawaited(ref.read(permissionsProvider.notifier).refresh()),
              ),
            ],
            data: (entries) {
              // Permissions this Android version does not have are left out.
              final groups = <String, List<PermissionEntryDto>>{};
              for (final e in entries) {
                if (e.status == PermissionStatusDto.notApplicable) continue;
                groups.putIfAbsent(e.category, () => <PermissionEntryDto>[]).add(e);
              }
              return [
                for (final MapEntry(key: category, value: items) in groups.entries)
                  layout.box(
                    AppGroup(
                      title: category,
                      children: [for (final e in items) _row(context, ref, e)],
                    ),
                    bottom: AppSpacing.md,
                  ),
                layout.box(
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
                    child: Text(
                      'You can change any of these later in Android settings.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  bottom: AppSpacing.sm,
                ),
                layout.box(
                  AppButton(
                    label: 'Open Android settings',
                    variant: AppButtonVariant.tonal,
                    isExpanded: true,
                    onPressed: () =>
                        unawaited(ref.read(systemPlatformServiceProvider).openAppSettings()),
                  ),
                ),
              ];
            },
          ),
    );
  }

  Widget _row(BuildContext context, WidgetRef ref, PermissionEntryDto entry) {
    final surfaces = context.surfaces;
    final textTheme = Theme.of(context).textTheme;
    final (label, color) = _status(context, entry.status);
    final granted = entry.status == PermissionStatusDto.granted;
    final (icon, tint) = switch (entry.key) {
      'media_video' => (Icons.play_arrow_rounded, surfaces.video),
      'media_audio' => (Icons.music_note_rounded, surfaces.music),
      'media_images' => (Icons.photo_rounded, surfaces.photo),
      'media_location' => (Icons.place_outlined, surfaces.photo),
      'notifications' => (Icons.notifications_none_rounded, surfaces.textSecondary),
      'legacy_storage' => (Icons.perm_media_outlined, surfaces.video),
      _ => (Icons.devices_other_rounded, surfaces.textSecondary),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, 12, AppSpacing.xs, 12),
      child: Row(
        children: [
          IconBadge(icon: icon, color: tint),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(entry.title, style: textTheme.titleMedium),
                Text(entry.rationale, style: textTheme.bodySmall),
                const SizedBox(height: 2),
                Text(label, style: textTheme.labelMedium!.copyWith(color: color)),
              ],
            ),
          ),
          if (granted)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: Icon(Icons.check_rounded, color: surfaces.success),
            )
          else
            TextButton(
              onPressed: () => unawaited(_change(ref, entry)),
              child: Text(
                entry.status == PermissionStatusDto.limitedAccess
                    ? 'Pick more'
                    : entry.canRequestInApp
                        ? 'Allow'
                        : 'Settings',
              ),
            ),
        ],
      ),
    );
  }
}
