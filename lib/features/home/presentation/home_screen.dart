import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/converters.dart';
import '../../../core/di/providers.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utilities/formatters.dart';
import '../../../shared/models/media_models.dart';
import '../../../shared/widgets/app_bottom_navigation.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_loading.dart';
import '../../../shared/widgets/media_card.dart';
import '../../../shared/widgets/media_hub_logo.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/storage_indicator.dart';
import '../../../shared/widgets/video_card.dart';

/// Complete Phase 2 Home Dashboard.
///
/// Honest defaults: shows meaningful empty states when no local media is indexed,
/// real device storage from Kotlin `StatFs`, and real unlinked cloud/cast statuses.
/// Users can optionally toggle isolated **UI Preview Data** to inspect populated layouts.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  void _showPhaseNote(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final surfaces = context.surfaces;
    final animationsEnabled = ref.watch(animationsEnabledProvider);
    final previewEnabled = ref.watch(previewDataEnabledProvider);

    final continueWatching = ref.watch(continueWatchingProvider);
    final recentMedia = ref.watch(recentMediaProvider);
    final counts = ref.watch(libraryCountsProvider).asData?.value ?? LibraryCounts.empty;
    final services = ref.watch(connectedServicesProvider);
    final diagnostics = ref.watch(deviceDiagnosticsProvider);

    final greeting = AppFormatters.greetingForHour(DateTime.now().hour);

    return Scaffold(
      body: CustomScrollView(
        key: const PageStorageKey<String>('home-scroll'),
        slivers: [
          SliverToBoxAdapter(
            child: AppHeader(
              leading: const MediaHubLogo(size: 36),
              title: greeting,
              subtitle: AppConstants.appName,
              actions: [
                IconButton(
                  tooltip: 'Global search',
                  icon: Icon(Icons.search_rounded, color: surfaces.textPrimary),
                  onPressed: () => context.push(AppRoutes.search),
                ),
                IconButton(
                  tooltip: 'Settings',
                  icon: Icon(Icons.settings_outlined, color: surfaces.textPrimary),
                  onPressed: () => context.push(AppRoutes.settings),
                ),
              ],
            ),
          ),
          if (previewEnabled)
            SliverToBoxAdapter(
              child: PreviewModeBanner(
                onDisable: () => unawaited(
                  ref.read(appPreferencesProvider.notifier).setPreviewDataEnabled(false),
                ),
              ),
            )
          else
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  AppSpacing.md,
                ),
                child: MediaCard(
                  padding: AppSpacing.cardPadding,
                  animationsEnabled: animationsEnabled,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.library_add_check_outlined, size: 18, color: surfaces.accent),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: Text(
                              'Local Library Not Indexed Yet',
                              style: textTheme.titleSmall!.copyWith(color: surfaces.textPrimary),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'MediaStore scanning and Media3 playback begin in Phase 3. '
                        'Your library stays honestly empty until real files are indexed.',
                        style: textTheme.bodySmall,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: [
                          AppButton(
                            label: 'Preview UI Layout',
                            icon: Icons.visibility_outlined,
                            variant: AppButtonVariant.tonal,
                            compact: true,
                            onPressed: () => unawaited(
                              ref.read(appPreferencesProvider.notifier).setPreviewDataEnabled(true),
                            ),
                          ),
                          AppButton(
                            label: 'Device Diagnostics',
                            icon: Icons.memory_rounded,
                            variant: AppButtonVariant.outlined,
                            compact: true,
                            onPressed: () => context.push(AppRoutes.settingsDiagnostics),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // B. Continue Watching
          SliverToBoxAdapter(
            child: SectionHeader(
              title: 'Continue Watching',
              subtitle: previewEnabled ? 'Sample resume cards (Preview)' : null,
              actionLabel: 'Videos',
              onAction: () => context.go(AppRoutes.videos),
              padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.xs),
            ),
          ),
          SliverToBoxAdapter(
            child: continueWatching.when(
              data: (videos) {
                if (videos.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      0,
                      AppSpacing.md,
                      AppSpacing.lg,
                    ),
                    child: MediaCard(
                      padding: AppSpacing.cardPaddingCompact,
                      child: Row(
                        children: [
                          Icon(Icons.play_circle_outline_rounded, color: surfaces.textTertiary),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              'Nothing in progress. Resume positions appear here once Phase 3 playback starts.',
                              style: textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return SizedBox(
                  height: 204,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                    scrollDirection: Axis.horizontal,
                    itemCount: videos.length,
                    separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
                    itemBuilder: (context, index) {
                      final video = videos[index];
                      return SizedBox(
                        width: 248,
                        child: VideoCard(
                          video: video,
                          showResumeBadge: true,
                          animationsEnabled: animationsEnabled,
                          onTap: () => _showPhaseNote(
                            context,
                            'Preview item: "${video.title}". Media3 video playback arrives in Phase 3.',
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                child: AppSkeletonBox(height: 120),
              ),
              error: (err, _) => Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Text('Unable to load progress: $err', style: textTheme.bodySmall),
              ),
            ),
          ),

          // D. Your Library
          const SliverToBoxAdapter(
            child: SectionHeader(
              title: 'Your Library',
              padding: EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.lg, AppSpacing.md, AppSpacing.xs),
            ),
          ),
          SliverPadding(
            padding: AppSpacing.horizontalPadding,
            sliver: SliverLayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.crossAxisExtent >= 600 ? 4 : 2;
                final tiles = [
                  _LibraryStatTile(
                    icon: Icons.movie_outlined,
                    label: 'Videos',
                    count: '${counts.videos}',
                    accent: surfaces.accent,
                    onTap: () => context.go(AppRoutes.videos),
                  ),
                  _LibraryStatTile(
                    icon: Icons.music_note_outlined,
                    label: 'Music',
                    count: '${counts.audioTracks}',
                    accent: surfaces.secondary,
                    onTap: () => context.go(AppRoutes.audio),
                  ),
                  _LibraryStatTile(
                    icon: Icons.photo_library_outlined,
                    label: 'Photos',
                    count: '${counts.photos}',
                    accent: surfaces.info,
                    onTap: () => context.go(AppRoutes.photos),
                  ),
                  _LibraryStatTile(
                    icon: Icons.folder_outlined,
                    label: 'Folders',
                    count: '${counts.folders}',
                    accent: surfaces.warning,
                    onTap: () => context.go(AppRoutes.browse),
                  ),
                ];

                return SliverGrid.count(
                  crossAxisCount: columns,
                  mainAxisSpacing: AppSpacing.xs,
                  crossAxisSpacing: AppSpacing.xs,
                  childAspectRatio: columns == 4 ? 1.7 : 2.15,
                  children: tiles,
                );
              },
            ),
          ),

          // E. Quick Access
          const SliverToBoxAdapter(
            child: SectionHeader(
              title: 'Quick Access',
              padding: EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.lg, AppSpacing.md, AppSpacing.xs),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: AppSpacing.horizontalPadding,
              child: Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  _QuickAccessPill(
                    icon: Icons.favorite_outline_rounded,
                    label: 'Favorites (${counts.favorites})',
                    onTap: () => context.go(AppRoutes.photos),
                  ),
                  _QuickAccessPill(
                    icon: Icons.queue_music_rounded,
                    label: 'Playlists (${counts.playlists})',
                    onTap: () => context.go(AppRoutes.audio),
                  ),
                  _QuickAccessPill(
                    icon: Icons.download_outlined,
                    label: 'Downloads',
                    onTap: () => context.go(AppRoutes.browse),
                  ),
                  _QuickAccessPill(
                    icon: Icons.cloud_outlined,
                    label: 'Cloud Media',
                    onTap: () => context.push(AppRoutes.settingsCloud),
                  ),
                ],
              ),
            ),
          ),

          // C. Recently Played
          const SliverToBoxAdapter(
            child: SectionHeader(
              title: 'Recently Played',
              padding: EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.lg, AppSpacing.md, AppSpacing.xs),
            ),
          ),
          SliverToBoxAdapter(
            child: recentMedia.when(
              data: (items) {
                if (items.isEmpty) {
                  return Padding(
                    padding: AppSpacing.horizontalPadding,
                    child: MediaCard(
                      padding: AppSpacing.cardPaddingCompact,
                      child: Row(
                        children: [
                          Icon(Icons.history_rounded, color: surfaces.textTertiary),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              'No recent videos, tracks, or opened photos yet.',
                              style: textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return Padding(
                  padding: AppSpacing.horizontalPadding,
                  child: MediaCard(
                    padding: const EdgeInsets.all(AppSpacing.xs),
                    child: Column(
                      children: items.map((item) {
                        final typeIcon = switch (item.type) {
                          MediaType.video => Icons.movie_outlined,
                          MediaType.audio => Icons.music_note_outlined,
                          MediaType.image => Icons.photo_outlined,
                        };
                        return ListTile(
                          dense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                          leading: SizedBox(
                            width: 44,
                            height: 44,
                            child: ArtworkSurface(
                              tone: item.artwork,
                              borderRadius: AppSpacing.borderRadiusSm,
                              iconSize: 18,
                            ),
                          ),
                          title: Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleSmall!.copyWith(color: surfaces.textPrimary),
                          ),
                          subtitle: Text(
                            item.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall,
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (item.duration != null)
                                Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: Text(
                                    AppFormatters.formatDuration(item.duration!),
                                    style: textTheme.bodySmall,
                                  ),
                                ),
                              Icon(typeIcon, size: 16, color: surfaces.textTertiary),
                            ],
                          ),
                          onTap: () => _showPhaseNote(
                            context,
                            'Preview history item: "${item.title}". Opening media arrives in Phase 3/4.',
                          ),
                        );
                      }).toList(growable: false),
                    ),
                  ),
                );
              },
              loading: () => const Padding(
                padding: AppSpacing.horizontalPadding,
                child: LoadingSkeleton(itemCount: 2),
              ),
              error: (_, _) => const SizedBox.shrink(),
            ),
          ),

          // F. Connected Services (ALWAYS real unlinked status)
          const SliverToBoxAdapter(
            child: SectionHeader(
              title: 'Connected Services',
              subtitle: 'Real connection status (never mocked)',
              padding: EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.lg, AppSpacing.md, AppSpacing.xs),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: AppSpacing.horizontalPadding,
              child: MediaCard(
                padding: const EdgeInsets.all(AppSpacing.xs),
                child: services.when(
                  data: (list) => Column(
                    children: list.map((service) {
                      final icon = switch (service.id) {
                        'google_drive' => Icons.add_to_drive_rounded,
                        'youtube' => Icons.smart_display_outlined,
                        _ => Icons.cast_rounded,
                      };
                      final target = service.id == 'casting'
                          ? AppRoutes.settingsCasting
                          : AppRoutes.settingsCloud;
                      return ConnectionStatusTile(
                        service: service,
                        icon: icon,
                        onTap: () => context.push(target),
                      );
                    }).toList(growable: false),
                  ),
                  loading: () => const Padding(
                    padding: EdgeInsets.all(AppSpacing.md),
                    child: AppLoadingIndicator(),
                  ),
                  error: (_, _) => const Padding(
                    padding: EdgeInsets.all(AppSpacing.sm),
                    child: Text('Unable to read service status.'),
                  ),
                ),
              ),
            ),
          ),

          // G. Storage Overview (REAL device telemetry via Kotlin StatFs)
          const SliverToBoxAdapter(
            child: SectionHeader(
              title: 'Storage Overview',
              subtitle: 'Live internal storage from Android StatFs',
              padding: EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.lg, AppSpacing.md, AppSpacing.xs),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                0,
                AppSpacing.md,
                AppSpacing.xxl,
              ),
              child: MediaCard(
                padding: AppSpacing.cardPadding,
                onTap: () => context.push(AppRoutes.settingsStorage),
                child: diagnostics.when(
                  data: (d) => StorageIndicator(
                    totalBytes: d.storageTotalBytes,
                    availableBytes: d.storageAvailableBytes,
                    isAvailable: d.storageTotalBytes > 0,
                  ),
                  loading: () => const AppSkeletonBox(height: 54),
                  error: (_, _) => const StorageIndicator(
                    totalBytes: 0,
                    availableBytes: 0,
                    isAvailable: false,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LibraryStatTile extends StatelessWidget {
  const _LibraryStatTile({
    required this.icon,
    required this.label,
    required this.count,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String count;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final surfaces = context.surfaces;
    return MediaCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: AppSpacing.borderRadiusSm,
            ),
            child: Icon(icon, size: 19, color: accent),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  count,
                  style: textTheme.titleMedium!.copyWith(color: surfaces.textPrimary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  label,
                  style: textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickAccessPill extends StatelessWidget {
  const _QuickAccessPill({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return Material(
      color: surfaces.surfaceElevated,
      shape: RoundedRectangleBorder(
        borderRadius: AppSpacing.borderRadiusMd,
        side: BorderSide(color: surfaces.borderSubtle),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: AppSpacing.borderRadiusMd,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs + 2,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: surfaces.accent),
              const SizedBox(width: 6),
              Text(
                label,
                style: Theme.of(context).textTheme.labelMedium!.copyWith(
                      color: surfaces.textPrimary,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
