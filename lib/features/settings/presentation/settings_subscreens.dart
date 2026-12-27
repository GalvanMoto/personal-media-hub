import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/database/converters.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/database/daos/media_library_dao.dart';
import '../../../core/di/providers.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utilities/formatters.dart';
import '../../../shared/media_actions.dart';
import '../../../shared/models/app_preferences.dart';
import '../../../shared/widgets/action_sheets.dart';
import '../../../shared/widgets/app_empty_state.dart';
import '../../../shared/widgets/app_group.dart';
import '../../../shared/widgets/app_loading.dart';
import '../../../shared/widgets/app_page.dart';
import '../../../shared/widgets/glass.dart';
import '../../../shared/widgets/media_card.dart';
import '../../../shared/widgets/media_feed.dart';
import '../../../shared/widgets/media_hub_logo.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/storage_indicator.dart';

/// When and how the library is read, and which folders are part of it.
class LibrarySettingsScreen extends ConsumerWidget {
  const LibrarySettingsScreen({super.key});

  static String _qualityLabel(String quality) => quality == 'high' ? 'Sharper' : 'Standard';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surfaces = context.surfaces;
    final prefs = ref.watch(appPreferencesProvider).asData?.value ?? const AppPreferences();
    final notifier = ref.read(appPreferencesProvider.notifier);
    final sync = ref.watch(mediaSyncProvider);
    final syncNotifier = ref.read(mediaSyncProvider.notifier);
    final lastScanAt = prefs.lastScanAtMs;
    final quality = prefs.thumbnailQuality == 'high' ? 'high' : 'balanced';

    return AppPage(
      title: 'Scanning and folders',
      maxContentWidth: AppSpacing.readableWidth,
      slivers: (context, layout) => [
        layout.box(
          AppGroup(
            children: [
              AppRow(
                icon: sync.lastError != null && !sync.isScanning
                    ? Icons.error_outline_rounded
                    : Icons.sync_rounded,
                iconColor: sync.lastError != null && !sync.isScanning
                    ? surfaces.error
                    : surfaces.accent,
                title: sync.isScanning
                    ? 'Scanning'
                    : sync.lastError != null
                        ? "The last scan didn't finish"
                        : 'Scan for new and changed files',
                subtitle: sync.isScanning
                    ? '${sync.scannedCount} of ${sync.totalCount} files'
                    : lastScanAt == null
                        ? 'Not scanned yet'
                        : 'Checked ${AppFormatters.formatWhen(
                            DateTime.fromMillisecondsSinceEpoch(lastScanAt),
                            DateTime.now(),
                          )}',
                trailing: TextButton(
                  onPressed: () => unawaited(
                    sync.isScanning ? syncNotifier.cancelScan() : syncNotifier.startFullScan(),
                  ),
                  child: Text(sync.isScanning ? 'Stop' : 'Scan now'),
                ),
              ),
              AppSwitchRow(
                icon: Icons.bolt_rounded,
                title: 'Scan when the app opens',
                subtitle: 'Checks only what changed',
                value: prefs.autoScanEnabled,
                onChanged: (v) => unawaited(notifier.setAutoScanEnabled(v)),
              ),
              AppRow(
                icon: Icons.image_outlined,
                title: 'Thumbnail quality',
                value: _qualityLabel(quality),
                showChevron: true,
                onTap: () async {
                  final picked = await showChoiceSheet<String>(
                    context,
                    title: 'Thumbnail quality',
                    options: const ['balanced', 'high'],
                    labelBuilder: (q) =>
                        q == 'high' ? 'Sharper, uses more space' : 'Standard',
                    selected: quality,
                  );
                  if (picked != null) await notifier.setThumbnailQuality(picked);
                },
              ),
            ],
          ),
          bottom: AppSpacing.md,
        ),
        ...ref.watch(foldersByTypeProvider(null)).when(
              loading: () => [layout.box(const LoadingSkeleton(itemCount: 3))],
              error: (_, _) => [
                LoadErrorSliver(onRetry: () => ref.invalidate(foldersByTypeProvider(null))),
              ],
              data: (folders) => folders.isEmpty
                  ? const <Widget>[]
                  : [
                      layout.box(const SectionHeader(title: 'Folders in your library')),
                      layout.box(
                        Text(
                          'Turn a folder off to hide it everywhere in the app. '
                          'Its files stay on your phone.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        bottom: AppSpacing.xs,
                      ),
                      SliverPadding(
                        padding: layout.padding,
                        sliver: SliverList.builder(
                          itemCount: folders.length,
                          itemBuilder: (_, i) {
                            final f = folders[i];
                            return AppSwitchRow(
                              title: f.displayName,
                              subtitle: AppFormatters.count(f.itemCount, 'item'),
                              icon: Icons.folder_rounded,
                              iconColor: f.isExcluded ? null : surfaces.folder,
                              value: !f.isExcluded,
                              onChanged: (shown) => unawaited(
                                ref
                                    .read(mediaLibraryDaoProvider)
                                    .setFolderExcluded(f.id, !shown),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
            ),
      ],
    );
  }
}

/// Files that share a name and size, with a way to look at and remove the extra copies.
class DuplicatesScreen extends ConsumerStatefulWidget {
  const DuplicatesScreen({super.key});

  @override
  ConsumerState<DuplicatesScreen> createState() => _DuplicatesScreenState();
}

class _DuplicatesScreenState extends ConsumerState<DuplicatesScreen> {
  late Future<List<DuplicateFileGroup>> _groups = _find();

  Future<List<DuplicateFileGroup>> _find() =>
      ref.read(mediaLibraryDaoProvider).findPotentialDuplicates();

  void _reload() => setState(() {
        _groups = _find();
      });

  Future<void> _showCopies(DuplicateFileGroup group) async {
    final copies = await ref.read(mediaLibraryDaoProvider).filesInDuplicateGroup(group);
    if (!mounted) return;
    final picked = await showAppSheet<(String, bool)>(
      context,
      title: group.displayName,
      subtitle: 'Open each copy to compare before you delete one.',
      children: (context) => [
        for (final c in copies)
          AppRow(
            leading: SizedBox.square(
              dimension: 48,
              child: MediaThumb(
                contentUri: c.file.contentUri,
                type: c.file.mediaType,
                borderRadius: c.file.mediaType == MediaType.audio
                    ? AppSpacing.borderRadiusSm
                    : BorderRadius.zero,
                iconSize: 22,
              ),
            ),
            title: c.folder,
            subtitle: 'Added ${AppFormatters.formatWhen(
              DateTime.fromMillisecondsSinceEpoch(c.file.dateAddedMs),
              DateTime.now(),
            )}',
            padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 8, AppSpacing.xs, 8),
            trailing: IconButton(
              tooltip: 'Delete this copy',
              color: context.surfaces.error,
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () => Navigator.of(context).pop((c.file.id, true)),
            ),
            onTap: () => Navigator.of(context).pop((c.file.id, false)),
          ),
      ],
    );
    if (picked == null || !mounted) return;
    final (id, delete) = picked;
    final file = copies.firstWhere((c) => c.file.id == id).file;
    if (!delete) {
      await openMedia(
        context,
        ref,
        contentUri: file.contentUri,
        mimeType: file.mimeType,
        showPlayer: true,
      );
      return;
    }
    final deleted = await deleteMedia(
      context,
      ref,
      uris: [file.contentUri],
      singular: 'copy',
      plural: 'copies',
    );
    if (deleted && mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: 'Find duplicates',
      maxContentWidth: AppSpacing.readableWidth,
      actions: [
        RoundIconButton(
          icon: Icons.refresh_rounded,
          tooltip: 'Check again',
          onPressed: _reload,
        ),
      ],
      slivers: (context, layout) => [
        FutureBuilder<List<DuplicateFileGroup>>(
          future: _groups,
          builder: (context, snapshot) {
            if (snapshot.hasError) return LoadErrorSliver(onRetry: _reload);
            final groups = snapshot.data;
            if (groups == null) return layout.box(const LoadingSkeleton());
            if (groups.isEmpty) {
              return PageMessage(
                child: AppEmptyState(
                  icon: Icons.check_rounded,
                  accentColor: context.surfaces.success,
                  title: 'No duplicates found',
                  description: 'No two files in your library share the same name and size.',
                ),
              );
            }
            return AdaptiveRows(
              layout: layout,
              itemCount: groups.length,
              itemBuilder: (context, i) {
                final g = groups[i];
                return AppRow(
                  rounded: true,
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 8),
                  icon: Icons.copy_all_rounded,
                  iconColor: context.surfaces.music,
                  title: g.displayName,
                  subtitle: '${g.count} copies, ${AppFormatters.formatBytes(g.sizeBytes)} each',
                  subtitleLines: 1,
                  showChevron: true,
                  onTap: () => unawaited(_showCopies(g)),
                );
              },
            );
          },
        ),
      ],
    );
  }
}

/// Which outside services this build can reach. Reports only what is really there.
class CloudSettingsScreen extends ConsumerWidget {
  const CloudSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surfaces = context.surfaces;
    final network = ref.watch(connectivityStreamProvider).asData?.value;
    final online = network?['connected'] ?? false;
    final wifi = network?['wifi'] ?? false;

    return AppPage(
      title: 'Cloud and casting',
      maxContentWidth: AppSpacing.readableWidth,
      slivers: (context, layout) => [
        ...ref.watch(cloudConfigStatusProvider).when(
              loading: () => [layout.box(const LoadingSkeleton(itemCount: 3))],
              error: (_, _) => [
                LoadErrorSliver(onRetry: () => ref.invalidate(cloudConfigStatusProvider)),
              ],
              data: (status) => [
                layout.box(
                  AppGroup(
                    footer: 'These are not finished yet. Nothing leaves your phone.',
                    children: [
                      AppRow(
                        icon: Icons.add_to_drive_rounded,
                        title: 'Google Drive',
                        value: status.googleOAuthConfigured ? 'Not linked' : 'Not set up',
                      ),
                      AppRow(
                        icon: Icons.smart_display_outlined,
                        title: 'YouTube uploads',
                        value: status.googleOAuthConfigured ? 'Not linked' : 'Not set up',
                      ),
                      AppRow(
                        icon: Icons.cast_rounded,
                        title: 'Cast to a TV',
                        value: status.castSdkIntegrated ? 'Ready' : 'Not available',
                      ),
                      AppRow(
                        icon: wifi ? Icons.wifi_rounded : Icons.signal_cellular_alt_rounded,
                        iconColor: online ? surfaces.success : null,
                        title: 'Internet',
                        value: online ? (wifi ? 'Wi-Fi' : 'Mobile data') : 'Offline',
                      ),
                    ],
                  ),
                  bottom: AppSpacing.md,
                ),
                layout.box(
                  AppGroup(
                    title: 'Setup details',
                    children: [
                      Padding(
                        padding: AppSpacing.cardPadding,
                        child: Text(
                          status.message,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
      ],
    );
  }
}

class _AppStorageFiles {
  const _AppStorageFiles({required this.dbBytes, required this.tempBytes});

  final int dbBytes;
  final int tempBytes;
}

/// Where the phone's space goes, and what this app itself takes up.
class StorageSettingsScreen extends ConsumerStatefulWidget {
  const StorageSettingsScreen({super.key});

  @override
  ConsumerState<StorageSettingsScreen> createState() => _StorageSettingsScreenState();
}

class _StorageSettingsScreenState extends ConsumerState<StorageSettingsScreen> {
  late Future<_AppStorageFiles> _appFiles = _measureAppFiles();
  bool _clearing = false;

  void _refresh() {
    ref
      ..invalidate(thumbnailCacheSizeProvider)
      ..invalidate(deviceDiagnosticsProvider);
    setState(() {
      _appFiles = _measureAppFiles();
    });
  }

  Future<_AppStorageFiles> _measureAppFiles() async {
    var dbBytes = 0;
    try {
      final docsDir = await getApplicationDocumentsDirectory();
      final supportDir = await getApplicationSupportDirectory();
      final checked = <String>{};
      for (final dir in [docsDir, supportDir]) {
        if (!dir.existsSync()) continue;
        for (final entity in dir.listSync(followLinks: false)) {
          if (entity is File &&
              p.basename(entity.path).startsWith(AppConstants.databaseName) &&
              checked.add(entity.path)) {
            dbBytes += entity.lengthSync();
          }
        }
      }
    } catch (_) {
      // Ignore if sandbox paths unavailable during isolated tests.
    }

    var tempBytes = 0;
    try {
      final tmpDir = await getTemporaryDirectory();
      if (tmpDir.existsSync()) {
        for (final entity in tmpDir.listSync(recursive: true, followLinks: false)) {
          if (entity is! File) continue;
          final path = entity.path;
          if (path.contains('${p.separator}pmh_thumbnails${p.separator}') ||
              path.contains('${p.separator}pmh_previews${p.separator}')) {
            continue;
          }
          tempBytes += entity.lengthSync();
        }
      }
    } catch (_) {
      // Ignore in headless tests.
    }
    return _AppStorageFiles(dbBytes: dbBytes, tempBytes: tempBytes);
  }

  /// Frees everything the app can make again: thumbnails, previews and leftovers.
  Future<void> _clearCache() async {
    setState(() => _clearing = true);
    var message = 'Cache cleared';
    try {
      await ref.read(systemPlatformServiceProvider).clearThumbnailCache();
      final tmpDir = await getTemporaryDirectory();
      if (tmpDir.existsSync()) {
        for (final entity in tmpDir.listSync(followLinks: false)) {
          final name = p.basename(entity.path);
          if (name == 'pmh_thumbnails' || name == 'pmh_previews') continue;
          try {
            entity.deleteSync(recursive: true);
          } catch (_) {
            // Android is still using this one.
          }
        }
      }
      // Pages still open would otherwise point at the deleted thumbnails.
      ref
        ..invalidate(thumbnailPathProvider)
        ..invalidate(shownThumbnailsProvider);
    } catch (_) {
      message = "Couldn't clear all of the cache.";
    }
    if (!mounted) return;
    setState(() => _clearing = false);
    showMessage(context, message);
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final totals =
        ref.watch(indexedStorageTotalsProvider).asData?.value ?? IndexedStorageTotals.empty;
    final thumbnails = ref.watch(thumbnailCacheSizeProvider).asData?.value;

    return AppPage(
      title: 'Storage',
      maxContentWidth: AppSpacing.readableWidth,
      slivers: (context, layout) => [
        layout.box(
          MediaCard(
            padding: AppSpacing.cardPadding,
            child: ref.watch(deviceDiagnosticsProvider).when(
                  loading: () => const AppSkeletonBox(height: 72),
                  error: (_, _) => const StorageIndicator(totalBytes: 0, availableBytes: 0),
                  data: (d) => StorageIndicator(
                    totalBytes: d.storageTotalBytes,
                    availableBytes: d.storageAvailableBytes,
                    shares: [
                      StorageShare('Videos', totals.videoBytes, surfaces.video),
                      StorageShare('Music', totals.audioBytes, surfaces.music),
                      StorageShare('Photos', totals.imageBytes, surfaces.photo),
                    ],
                  ),
                ),
          ),
          bottom: AppSpacing.md,
        ),
        layout.box(
          FutureBuilder<_AppStorageFiles>(
            future: _appFiles,
            builder: (context, snapshot) {
              final files = snapshot.data;
              final cache =
                  files == null || thumbnails == null ? null : thumbnails + files.tempBytes;
              return AppGroup(
                title: 'Used by this app',
                footer: 'Clearing the cache never touches your media. Thumbnails are made '
                    'again as you scroll.',
                children: [
                  AppRow(
                    title: 'Library index',
                    value: files == null ? 'Measuring' : AppFormatters.formatBytes(files.dbBytes),
                  ),
                  AppRow(
                    title: 'Cache',
                    value: cache == null ? 'Measuring' : AppFormatters.formatBytes(cache),
                  ),
                  AppRow(
                    title: 'Clear cache',
                    titleColor: _clearing ? surfaces.textDisabled : surfaces.accent,
                    onTap: _clearing ? null : () => unawaited(_clearCache()),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

/// How to stop the phone from pausing long scans.
class ColorOsGuidanceScreen extends ConsumerWidget {
  const ColorOsGuidanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surfaces = context.surfaces;
    final platform = ref.read(systemPlatformServiceProvider);
    return AppPage(
      title: 'Battery and background use',
      maxContentWidth: AppSpacing.readableWidth,
      slivers: (context, layout) => ref.watch(deviceDiagnosticsProvider).when(
            loading: () => [layout.box(const LoadingSkeleton(itemCount: 4))],
            error: (_, _) => [
              LoadErrorSliver(onRetry: () => ref.invalidate(deviceDiagnosticsProvider)),
            ],
            data: (d) => [
              layout.box(
                AppGroup(
                  children: [
                    AppRow(
                      icon: Icons.battery_charging_full_rounded,
                      iconColor: d.isIgnoringBatteryOptimizations
                          ? surfaces.success
                          : surfaces.warning,
                      title: d.isIgnoringBatteryOptimizations
                          ? 'Can run in the background'
                          : 'Battery saving is on for this app',
                      subtitle: d.isIgnoringBatteryOptimizations
                          ? 'Long scans keep going when you leave the app.'
                          : 'Fine for everyday use. A very long scan may pause when you leave '
                              'the app.',
                      subtitleLines: 3,
                    ),
                    AppRow(
                      icon: Icons.notifications_none_rounded,
                      iconColor: d.notificationsEnabled ? surfaces.success : surfaces.warning,
                      title: d.notificationsEnabled ? 'Notifications are on' : 'Notifications are off',
                      subtitle: 'Used to show scan progress.',
                    ),
                  ],
                ),
                bottom: AppSpacing.md,
              ),
              layout.box(
                AppGroup(
                  title: d.isOplusFamily ? 'If scans pause on ColorOS' : 'If scans pause',
                  children: [
                    AppRow(
                      title: 'Allow background activity',
                      subtitle: d.isOplusFamily
                          ? 'In battery settings, find this app and allow background activity.'
                          : 'In battery settings, find this app and choose Unrestricted.',
                      showChevron: true,
                      onTap: () => unawaited(platform.openBatteryOptimizationSettings()),
                    ),
                    AppRow(
                      title: 'Notification settings',
                      showChevron: true,
                      onTap: () => unawaited(platform.openNotificationSettings()),
                    ),
                    AppRow(
                      title: 'App info',
                      showChevron: true,
                      onTap: () => unawaited(platform.openAppSettings()),
                    ),
                  ],
                ),
              ),
            ],
          ),
    );
  }
}

/// What the phone reports about itself, for checking formats and support.
class DeviceDiagnosticsScreen extends ConsumerWidget {
  const DeviceDiagnosticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Widget names(String title, List<String> values, String none) => AppGroup(
          title: title,
          children: values.isEmpty
              ? [AppRow(title: none)]
              : [for (final v in values) AppRow(title: v)],
        );

    return AppPage(
      title: 'Device info',
      actions: [
        RoundIconButton(
          icon: Icons.refresh_rounded,
          tooltip: 'Refresh',
          onPressed: () => ref.invalidate(deviceDiagnosticsProvider),
        ),
      ],
      slivers: (context, layout) => ref.watch(deviceDiagnosticsProvider).when(
            loading: () => [layout.box(const LoadingSkeleton())],
            error: (_, _) => [
              LoadErrorSliver(onRetry: () => ref.invalidate(deviceDiagnosticsProvider)),
            ],
            data: (d) => [
              layout.box(
                AdaptiveColumns(
                  layout: layout,
                  first: [
                    AppGroup(
                      title: 'Phone',
                      children: [
                        AppRow(title: 'Model', value: '${d.brand} ${d.model}'),
                        AppRow(
                          title: 'Android',
                          value: '${d.androidVersion} (API ${d.apiLevel})',
                        ),
                        if (d.colorOsVersion case final String v)
                          AppRow(title: 'ColorOS', value: v),
                        AppRow(title: 'Security update', value: d.securityPatch),
                        AppRow(title: 'Processor type', value: d.supportedAbis.join(', ')),
                      ],
                    ),
                    AppGroup(
                      title: 'Screen',
                      children: [
                        AppRow(
                          title: 'Resolution',
                          value: '${d.displayWidthPx} × ${d.displayHeightPx}',
                        ),
                        AppRow(
                          title: 'Refresh rate',
                          value: '${d.refreshRateHz.toStringAsFixed(0)} Hz',
                        ),
                        AppRow(
                          title: 'HDR',
                          value: d.supportedHdrTypes.isEmpty
                              ? 'None reported'
                              : d.supportedHdrTypes.join(', '),
                        ),
                      ],
                    ),
                    names('Sound outputs', d.audioOutputs, 'None reported'),
                  ],
                  second: [
                    names('Hardware video formats', d.hardwareVideoDecoders, 'None reported'),
                    names('Hardware audio formats', d.hardwareAudioDecoders, 'None reported'),
                  ],
                ),
              ),
            ],
          ),
    );
  }
}

class AboutSettingsScreen extends StatelessWidget {
  const AboutSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AppPage(
      title: 'About',
      maxContentWidth: AppSpacing.readableWidth,
      slivers: (context, layout) => [
        layout.box(
          MediaCard(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const MediaHubLogo(size: 56),
                const SizedBox(height: AppSpacing.md),
                Text(AppConstants.appName, style: textTheme.titleLarge),
                Text('Version ${AppConstants.appVersion}', style: textTheme.bodySmall),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Your videos, music and photos in one place. Everything stays on this phone: '
                  'no ads, no tracking, no uploads.',
                  style: textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          bottom: AppSpacing.md,
        ),
        layout.box(
          AppGroup(
            children: [
              AppRow(
                title: 'Open-source licenses',
                showChevron: true,
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: AppConstants.appName,
                  applicationVersion: AppConstants.appVersion,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
