import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/converters.dart';
import '../../../core/database/daos/media_library_dao.dart';
import '../../../core/di/providers.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utilities/formatters.dart';
import '../../../shared/widgets/app_bottom_navigation.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_loading.dart';
import '../../../shared/widgets/media_card.dart';
import '../../../shared/widgets/media_hub_logo.dart';
import '../../../shared/widgets/real_thumbnail.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/storage_indicator.dart';

/// 100% real-data Home Dashboard.
/// Every count, thumbnail, storage figure, and connection status comes directly
/// from Drift SQLite, Android MediaStore, StatFs, ConnectivityManager, and BuildConfig.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  String _formatScanTime(int? ms) {
    if (ms == null) return 'Never scanned';
    final dt = DateTime.fromMillisecondsSinceEpoch(ms);
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return 'Last scan ${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} $hh:$mm';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final surfaces = context.surfaces;
    final animationsEnabled = ref.watch(animationsEnabledProvider);

    final prefs = ref.watch(appPreferencesProvider).asData?.value;
    final syncState = ref.watch(mediaSyncProvider);
    final totals =
        ref.watch(indexedStorageTotalsProvider).asData?.value ?? IndexedStorageTotals.empty;
    final recentFiles = ref.watch(recentlyAddedFilesProvider);
    final diagnostics = ref.watch(deviceDiagnosticsProvider);
    final cloudConfig = ref.watch(cloudConfigStatusProvider).asData?.value;
    final connectivity = ref.watch(connectivityStreamProvider).asData?.value;
    final perms = ref.watch(permissionsProvider).asData?.value;

    final hasMediaAccess = perms?.any(
          (p) =>
              p.category == 'Media' &&
              p.key != 'media_location' &&
              (p.status.name == 'granted' || p.status.name == 'limitedAccess'),
        ) ??
        false;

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
                  tooltip: 'Search library',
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

          // Live indexing / permission status card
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
                        Icon(
                          syncState.isScanning
                              ? Icons.sync_rounded
                              : hasMediaAccess
                                  ? Icons.check_circle_outline_rounded
                                  : Icons.perm_media_outlined,
                          size: 18,
                          color: hasMediaAccess ? surfaces.accent : surfaces.warning,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            syncState.isScanning
                                ? 'Indexing ${syncState.phaseLabel}…'
                                : hasMediaAccess
                                    ? 'Library Sync Ready'
                                    : 'Media Access Needed',
                            style: textTheme.titleSmall!.copyWith(color: surfaces.textPrimary),
                          ),
                        ),
                        if (syncState.observerActive)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: surfaces.secondaryContainer,
                              borderRadius: AppSpacing.borderRadiusXs,
                            ),
                            child: Text(
                              'LIVE SYNC',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                color: surfaces.secondary,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    if (syncState.isScanning) ...[
                      LinearProgressIndicator(
                        value: syncState.progress,
                        backgroundColor: surfaces.surfaceHigh,
                        valueColor: AlwaysStoppedAnimation<Color>(surfaces.accent),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        syncState.totalCount > 0
                            ? '${syncState.scannedCount} / ${syncState.totalCount} files checked'
                            : 'Querying MediaStore…',
                        style: textTheme.bodySmall,
                      ),
                    ] else if (syncState.lastError != null) ...[
                      Text(
                        'Last scan error: ${syncState.lastError}',
                        style: textTheme.bodySmall!.copyWith(color: surfaces.error),
                      ),
                    ] else ...[
                      Text(
                        hasMediaAccess
                            ? _formatScanTime(prefs?.lastScanAtMs)
                            : 'Grant Videos, Audio, or Photos access to index real files from your device.',
                        style: textTheme.bodySmall,
                      ),
                    ],
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        if (syncState.isScanning)
                          AppButton(
                            label: 'Cancel Scan',
                            icon: Icons.stop_rounded,
                            variant: AppButtonVariant.destructive,
                            compact: true,
                            onPressed: () =>
                                unawaited(ref.read(mediaSyncProvider.notifier).cancelScan()),
                          )
                        else if (hasMediaAccess)
                          AppButton(
                            label: 'Scan Library Now',
                            icon: Icons.refresh_rounded,
                            variant: AppButtonVariant.tonal,
                            compact: true,
                            onPressed: () =>
                                unawaited(ref.read(mediaSyncProvider.notifier).startFullScan()),
                          )
                        else
                          AppButton(
                            label: 'Manage Permissions',
                            icon: Icons.shield_outlined,
                            variant: AppButtonVariant.primary,
                            compact: true,
                            onPressed: () => context.push(AppRoutes.settingsPermissions),
                          ),
                        AppButton(
                          label: 'Diagnostics',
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

          // Your Library (real Drift SQL aggregates)
          const SliverToBoxAdapter(
            child: SectionHeader(
              title: 'Your Library',
              padding: EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.xs),
            ),
          ),
          SliverPadding(
            padding: AppSpacing.horizontalPadding,
            sliver: SliverLayoutBuilder(
              builder: (_, constraints) {
                final columns = constraints.crossAxisExtent >= 600 ? 4 : 2;
                return SliverGrid.count(
                  crossAxisCount: columns,
                  mainAxisSpacing: AppSpacing.xs,
                  crossAxisSpacing: AppSpacing.xs,
                  childAspectRatio: columns == 4 ? 1.7 : 2.1,
                  children: [
                    _LibraryCountTile(
                      icon: Icons.movie_outlined,
                      label: 'Videos',
                      count: '${totals.videoCount}',
                      subtitle: AppFormatters.formatBytes(totals.videoBytes),
                      accent: surfaces.accent,
                      onTap: () => context.go(AppRoutes.videos),
                    ),
                    _LibraryCountTile(
                      icon: Icons.music_note_outlined,
                      label: 'Music',
                      count: '${totals.audioCount}',
                      subtitle: AppFormatters.formatBytes(totals.audioBytes),
                      accent: surfaces.secondary,
                      onTap: () => context.go(AppRoutes.audio),
                    ),
                    _LibraryCountTile(
                      icon: Icons.photo_library_outlined,
                      label: 'Photos',
                      count: '${totals.imageCount}',
                      subtitle: AppFormatters.formatBytes(totals.imageBytes),
                      accent: surfaces.info,
                      onTap: () => context.go(AppRoutes.photos),
                    ),
                    _LibraryCountTile(
                      icon: Icons.folder_outlined,
                      label: 'Folders',
                      count: '${totals.folderCount}',
                      subtitle: '${totals.favoriteCount} fav · ${totals.playlistCount} pl',
                      accent: surfaces.warning,
                      onTap: () => context.go(AppRoutes.browse),
                    ),
                  ],
                );
              },
            ),
          ),

          // Recently Added (real MediaStore records)
          const SliverToBoxAdapter(
            child: SectionHeader(
              title: 'Recently Added',
              subtitle: 'Real device files ordered by MediaStore date added',
              padding: EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.xs,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: recentFiles.when(
              data: (files) {
                if (files.isEmpty) {
                  return Padding(
                    padding: AppSpacing.horizontalPadding,
                    child: MediaCard(
                      padding: AppSpacing.cardPaddingCompact,
                      child: Row(
                        children: [
                          Icon(Icons.inbox_outlined, color: surfaces.textTertiary),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              hasMediaAccess
                                  ? 'No media files found in accessible storage yet.'
                                  : 'Grant media access to see your recently added videos, audio, and photos.',
                              style: textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                return SizedBox(
                  height: 158,
                  child: ListView.separated(
                    padding: AppSpacing.horizontalPadding,
                    scrollDirection: Axis.horizontal,
                    itemCount: files.length,
                    separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
                    itemBuilder: (context, index) {
                      final f = files[index];
                      return SizedBox(
                        width: 128,
                        child: MediaCard(
                          onTap: () => unawaited(
                            ref.read(systemPlatformServiceProvider).openWithSystem(
                                  contentUri: f.contentUri,
                                  mimeType: f.mimeType,
                                ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: RealThumbnail(
                                  contentUri: f.contentUri,
                                  mediaType: f.mediaType.storageKey,
                                  borderRadius: BorderRadius.zero,
                                  fallbackIcon: switch (f.mediaType) {
                                    MediaType.video => Icons.movie_outlined,
                                    MediaType.audio => Icons.music_note_outlined,
                                    MediaType.image => Icons.photo_outlined,
                                  },
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.all(6),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      f.title,
                                      style: textTheme.labelMedium!.copyWith(
                                        color: surfaces.textPrimary,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    Text(
                                      AppFormatters.formatBytes(f.sizeBytes),
                                      style: textTheme.labelSmall,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
              loading: () => const Padding(
                padding: AppSpacing.horizontalPadding,
                child: AppSkeletonBox(height: 110),
              ),
              error: (err, _) => Padding(
                padding: AppSpacing.horizontalPadding,
                child: Text('Database error: $err', style: textTheme.bodySmall),
              ),
            ),
          ),

          // Continue Watching / Playback History (honest empty state until Media3 engine)
          const SliverToBoxAdapter(
            child: SectionHeader(
              title: 'Continue Watching',
              padding: EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.xs,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: AppSpacing.horizontalPadding,
              child: MediaCard(
                padding: AppSpacing.cardPaddingCompact,
                child: Row(
                  children: [
                    Icon(Icons.history_rounded, color: surfaces.textTertiary),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'No playback history recorded. The native Media3 playback engine is scheduled for the next phase — tap any indexed file to open it with your system player meanwhile.',
                        style: textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Real Connectivity & Cloud Status
          const SliverToBoxAdapter(
            child: SectionHeader(
              title: 'System & Connections',
              padding: EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.xs,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: AppSpacing.horizontalPadding,
              child: MediaCard(
                padding: const EdgeInsets.all(AppSpacing.xs),
                child: Column(
                  children: [
                    RealStatusTile(
                      icon: (connectivity?['wifi'] ?? false)
                          ? Icons.wifi_rounded
                          : Icons.signal_cellular_alt_rounded,
                      title: 'Network',
                      subtitle: (connectivity?['connected'] ?? false)
                          ? ((connectivity?['wifi'] ?? false) ? 'Connected via Wi-Fi' : 'Connected via Mobile Data')
                          : 'Offline',
                      statusLabel: (connectivity?['connected'] ?? false) ? 'Online' : 'Offline',
                      isActive: connectivity?['connected'] ?? false,
                    ),
                    RealStatusTile(
                      icon: Icons.add_to_drive_rounded,
                      title: 'Google Drive',
                      subtitle: cloudConfig?.googleOAuthConfigured == true
                          ? 'OAuth client configured — sign-in flow pending'
                          : 'OAuth client not configured in this build',
                      statusLabel: cloudConfig?.googleOAuthConfigured == true
                          ? 'Configured'
                          : 'Not configured',
                      isActive: false,
                      onTap: () => context.push(AppRoutes.settingsCloud),
                    ),
                    RealStatusTile(
                      icon: Icons.smart_display_outlined,
                      title: 'YouTube',
                      subtitle: cloudConfig?.googleOAuthConfigured == true
                          ? 'OAuth configured — uploads default strictly to PRIVATE'
                          : 'OAuth client not configured in this build',
                      statusLabel: cloudConfig?.googleOAuthConfigured == true
                          ? 'Configured'
                          : 'Not configured',
                      isActive: false,
                      onTap: () => context.push(AppRoutes.settingsCloud),
                    ),
                    const RealStatusTile(
                      icon: Icons.cast_rounded,
                      title: 'Casting & DLNA',
                      subtitle: 'Cast SDK / jUPnP not integrated in this build',
                      statusLabel: 'Unavailable',
                      isActive: false,
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Real Device Storage (StatFs) vs Indexed Media Size
          const SliverToBoxAdapter(
            child: SectionHeader(
              title: 'Device Storage',
              subtitle: 'Internal /data partition via Android StatFs',
              padding: EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.xs,
              ),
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    diagnostics.when(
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
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Indexed media size: ${AppFormatters.formatBytes(totals.totalBytes)} '
                      '(tracked separately from OS/app storage)',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LibraryCountTile extends StatelessWidget {
  const _LibraryCountTile({
    required this.icon,
    required this.label,
    required this.count,
    required this.subtitle,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String count;
  final String subtitle;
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
                  '$count $label',
                  style: textTheme.titleSmall!.copyWith(color: surfaces.textPrimary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  subtitle,
                  style: textTheme.labelSmall,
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
