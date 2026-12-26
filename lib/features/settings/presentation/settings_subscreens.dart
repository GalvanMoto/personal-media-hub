import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/daos/media_library_dao.dart';
import '../../../core/di/providers.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utilities/formatters.dart';
import '../../../shared/models/app_preferences.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_empty_state.dart';
import '../../../shared/widgets/app_loading.dart';
import '../../../shared/widgets/media_card.dart';
import '../../../shared/widgets/storage_indicator.dart';

// ---------------------------------------------------------------------------
// Library & Indexing Settings
// ---------------------------------------------------------------------------

class LibrarySettingsScreen extends ConsumerWidget {
  const LibrarySettingsScreen({super.key});

  String _formatTimestamp(int? ms) {
    if (ms == null) return 'Never scanned';
    final dt = DateTime.fromMillisecondsSinceEpoch(ms);
    final mm = dt.month.toString().padLeft(2, '0');
    final dd = dt.day.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '${dt.year}-$mm-$dd $hh:$min';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(appPreferencesProvider).asData?.value ?? const AppPreferences();
    final sync = ref.watch(mediaSyncProvider);
    final foldersAsync = ref.watch(foldersByTypeProvider(null));
    final surfaces = context.surfaces;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Library & Indexing')),
      body: ListView(
        padding: AppSpacing.screenPadding,
        children: [
          MediaCard(
            padding: AppSpacing.cardPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'MediaStore Synchronization',
                  style: textTheme.titleSmall!.copyWith(color: surfaces.textPrimary),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  sync.isScanning
                      ? 'Scanning ${sync.phaseLabel}: ${sync.scannedCount} / ${sync.totalCount}'
                      : 'Last completed scan: ${_formatTimestamp(prefs.lastScanAtMs)}',
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: 2),
                Text(
                  sync.observerActive
                      ? 'Real-time ContentObserver active (debounced incremental updates).'
                      : 'ContentObserver inactive.',
                  style: textTheme.labelSmall!.copyWith(
                    color: sync.observerActive ? surfaces.success : surfaces.textTertiary,
                  ),
                ),
                if (sync.isScanning) ...[
                  const SizedBox(height: AppSpacing.xs),
                  LinearProgressIndicator(value: sync.progress),
                ],
                if (sync.lastError != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    sync.lastError!,
                    style: textTheme.bodySmall!.copyWith(color: surfaces.error),
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    if (sync.isScanning)
                      AppButton(
                        label: 'Cancel Scan',
                        icon: Icons.stop_rounded,
                        variant: AppButtonVariant.destructive,
                        compact: true,
                        onPressed: () =>
                            unawaited(ref.read(mediaSyncProvider.notifier).cancelScan()),
                      )
                    else ...[
                      AppButton(
                        label: 'Incremental Sync',
                        icon: Icons.sync_rounded,
                        variant: AppButtonVariant.tonal,
                        compact: true,
                        onPressed: () => unawaited(
                          ref.read(mediaSyncProvider.notifier).startIncrementalScan(),
                        ),
                      ),
                      AppButton(
                        label: 'Full Rescan',
                        icon: Icons.refresh_rounded,
                        variant: AppButtonVariant.outlined,
                        compact: true,
                        onPressed: () =>
                            unawaited(ref.read(mediaSyncProvider.notifier).startFullScan()),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          MediaCard(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
            child: Column(
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Auto-index on launch'),
                  subtitle: const Text('Runs incremental MediaStore scan when permission is granted'),
                  value: prefs.autoScanEnabled,
                  onChanged: (v) => unawaited(
                    ref.read(appPreferencesProvider.notifier).setAutoScanEnabled(v),
                  ),
                ),
                const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Thumbnail Quality'),
                  subtitle: const Text('Stored locally under app cache directory'),
                  trailing: DropdownButton<String>(
                    value: prefs.thumbnailQuality == 'high' ? 'high' : 'balanced',
                    underline: const SizedBox.shrink(),
                    items: const [
                      DropdownMenuItem(value: 'balanced', child: Text('Balanced (320 px)')),
                      DropdownMenuItem(value: 'high', child: Text('High (512 px)')),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        unawaited(
                          ref.read(appPreferencesProvider.notifier).setThumbnailQuality(value),
                        );
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Indexed Folders (Include / Exclude)',
            style: textTheme.titleSmall!.copyWith(color: surfaces.textPrimary),
          ),
          const SizedBox(height: AppSpacing.xs),
          foldersAsync.when(
            loading: () => const LoadingSkeleton(itemCount: 3),
            error: (e, _) => Text('Error: $e'),
            data: (folders) {
              if (folders.isEmpty) {
                return const MediaCard(
                  padding: AppSpacing.cardPaddingCompact,
                  child: Text('No MediaStore folders indexed yet.'),
                );
              }
              return Column(
                children: folders.map((f) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: MediaCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.xs,
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.folder_outlined, color: surfaces.textSecondary),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  f.displayName,
                                  style: textTheme.titleSmall!.copyWith(color: surfaces.textPrimary),
                                ),
                                Text(
                                  '${f.itemCount} items · ${f.relativePath ?? f.uri}',
                                  style: textTheme.bodySmall,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: !f.isExcluded,
                            onChanged: (included) => unawaited(
                              ref
                                  .read(mediaLibraryDaoProvider)
                                  .setFolderExcluded(f.id, !included),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(growable: false),
              );
            },
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Potential Duplicates Screen
// ---------------------------------------------------------------------------

class DuplicatesScreen extends ConsumerStatefulWidget {
  const DuplicatesScreen({super.key});

  @override
  ConsumerState<DuplicatesScreen> createState() => _DuplicatesScreenState();
}

class _DuplicatesScreenState extends ConsumerState<DuplicatesScreen> {
  Future<List<DuplicateFileGroup>>? _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    setState(() {
      _future = ref.read(mediaLibraryDaoProvider).findPotentialDuplicates();
    });
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Potential Duplicates'),
        actions: [
          IconButton(
            tooltip: 'Rescan duplicates',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _reload,
          ),
        ],
      ),
      body: FutureBuilder<List<DuplicateFileGroup>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingSkeleton(itemCount: 5);
          }
          if (snapshot.hasError) {
            return AppEmptyState(
              icon: Icons.error_outline_rounded,
              title: 'Query Failed',
              description: '${snapshot.error}',
            );
          }
          final groups = snapshot.data ?? const <DuplicateFileGroup>[];
          if (groups.isEmpty) {
            return const AppEmptyState(
              icon: Icons.check_circle_outline_rounded,
              title: 'No Duplicates Detected',
              description:
                  'No indexed files currently share the exact same display name and byte size.',
            );
          }
          return ListView.separated(
            padding: AppSpacing.screenPadding,
            itemCount: groups.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xs),
            itemBuilder: (_, i) {
              final g = groups[i];
              return MediaCard(
                padding: AppSpacing.cardPaddingCompact,
                child: Row(
                  children: [
                    Icon(Icons.file_copy_outlined, color: surfaces.warning),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            g.displayName,
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall!
                                .copyWith(color: surfaces.textPrimary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            '${g.count} copies · ${AppFormatters.formatBytes(g.sizeBytes)} each',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Cloud & Casting Status (Honest BuildConfig Check — zero fake connections)
// ---------------------------------------------------------------------------

class CloudSettingsScreen extends ConsumerWidget {
  const CloudSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statusAsync = ref.watch(cloudConfigStatusProvider);
    final connectivity = ref.watch(connectivityStreamProvider).asData?.value;
    final surfaces = context.surfaces;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Cloud & Casting Status')),
      body: ListView(
        padding: AppSpacing.screenPadding,
        children: [
          statusAsync.when(
            loading: () => const LoadingSkeleton(itemCount: 3),
            error: (err, _) => AppEmptyState(
              icon: Icons.error_outline_rounded,
              title: 'Unable to Check Configuration',
              description: '$err',
            ),
            data: (status) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                MediaCard(
                  padding: AppSpacing.cardPadding,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      RealStatusTile(
                        icon: Icons.add_to_drive_rounded,
                        title: 'Google Drive',
                        subtitle: status.googleOAuthConfigured
                            ? 'OAuth client ID present — account linking scheduled next'
                            : 'Not configured (GOOGLE_OAUTH_CLIENT_ID missing)',
                        statusLabel: status.googleOAuthConfigured ? 'Configured' : 'Missing config',
                        isActive: false,
                      ),
                      const Divider(),
                      RealStatusTile(
                        icon: Icons.smart_display_outlined,
                        title: 'YouTube Uploads',
                        subtitle: 'Default privacy enforced: ${AppConstants.defaultYouTubePrivacy.toUpperCase()}',
                        statusLabel: status.googleOAuthConfigured ? 'Configured' : 'Missing config',
                        isActive: false,
                      ),
                      const Divider(),
                      RealStatusTile(
                        icon: Icons.cast_rounded,
                        title: 'Google Cast / DLNA',
                        subtitle: status.castSdkIntegrated
                            ? 'Cast SDK integrated'
                            : 'Not integrated in this build',
                        statusLabel: status.castSdkIntegrated ? 'Ready' : 'Unavailable',
                        isActive: status.castSdkIntegrated,
                      ),
                      const Divider(),
                      RealStatusTile(
                        icon: (connectivity?['wifi'] ?? false)
                            ? Icons.wifi_rounded
                            : Icons.signal_cellular_alt_rounded,
                        title: 'Live Network State',
                        subtitle: (connectivity?['connected'] ?? false)
                            ? ((connectivity?['wifi'] ?? false) ? 'Wi-Fi connected' : 'Mobile data connected')
                            : 'Offline',
                        statusLabel: (connectivity?['connected'] ?? false) ? 'Online' : 'Offline',
                        isActive: connectivity?['connected'] ?? false,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                MediaCard(
                  padding: AppSpacing.cardPadding,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.info_outline_rounded, size: 18, color: surfaces.info),
                          const SizedBox(width: AppSpacing.xs),
                          Text(
                            'Configuration Details',
                            style: textTheme.titleSmall!.copyWith(color: surfaces.textPrimary),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(status.message, style: textTheme.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Storage & Cache Screen (Separates Device / Indexed / DB / Thumb / Temp)
// ---------------------------------------------------------------------------

class _AppStorageFiles {
  const _AppStorageFiles({required this.dbBytes, required this.tempBytes});
  final int dbBytes;
  final int tempBytes;
}

class StorageSettingsScreen extends ConsumerStatefulWidget {
  const StorageSettingsScreen({super.key});

  @override
  ConsumerState<StorageSettingsScreen> createState() => _StorageSettingsScreenState();
}

class _StorageSettingsScreenState extends ConsumerState<StorageSettingsScreen> {
  Future<_AppStorageFiles>? _appFilesFuture;
  bool _clearing = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _refresh() {
    ref.invalidate(thumbnailCacheSizeProvider);
    ref.invalidate(deviceDiagnosticsProvider);
    setState(() {
      _appFilesFuture = _measureAppFiles();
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

  Future<void> _clearThumbnails() async {
    setState(() => _clearing = true);
    try {
      await ref.read(systemPlatformServiceProvider).clearThumbnailCache();
      _showSnack('Thumbnail & preview cache cleared.');
    } finally {
      if (mounted) setState(() => _clearing = false);
      _refresh();
    }
  }

  Future<void> _clearTempFiles() async {
    setState(() => _clearing = true);
    try {
      final tmpDir = await getTemporaryDirectory();
      if (tmpDir.existsSync()) {
        for (final entity in tmpDir.listSync(followLinks: false)) {
          final name = p.basename(entity.path);
          if (name == 'pmh_thumbnails' || name == 'pmh_previews') continue;
          try {
            entity.deleteSync(recursive: true);
          } catch (_) {
            // Skip files held open by Android runtime.
          }
        }
      }
      _showSnack('Temporary files cleared.');
    } finally {
      if (mounted) setState(() => _clearing = false);
      _refresh();
    }
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final diagnostics = ref.watch(deviceDiagnosticsProvider);
    final totals =
        ref.watch(indexedStorageTotalsProvider).asData?.value ?? IndexedStorageTotals.empty;
    final thumbBytesAsync = ref.watch(thumbnailCacheSizeProvider);
    final surfaces = context.surfaces;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Storage & Cache'),
        actions: [
          IconButton(
            tooltip: 'Refresh storage metrics',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _refresh,
          ),
        ],
      ),
      body: ListView(
        padding: AppSpacing.screenPadding,
        children: [
          MediaCard(
            padding: AppSpacing.cardPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Device Storage (Android StatFs)',
                  style: textTheme.titleSmall!.copyWith(color: surfaces.textPrimary),
                ),
                const SizedBox(height: AppSpacing.sm),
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
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          MediaCard(
            padding: AppSpacing.cardPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Indexed Media Library (MediaStore SUM)',
                  style: textTheme.titleSmall!.copyWith(color: surfaces.textPrimary),
                ),
                const SizedBox(height: AppSpacing.xs),
                _MetricRow('Videos (${totals.videoCount})', AppFormatters.formatBytes(totals.videoBytes)),
                _MetricRow('Audio (${totals.audioCount})', AppFormatters.formatBytes(totals.audioBytes)),
                _MetricRow('Photos (${totals.imageCount})', AppFormatters.formatBytes(totals.imageBytes)),
                const Divider(),
                _MetricRow(
                  'Total Indexed',
                  AppFormatters.formatBytes(totals.totalBytes),
                  emphasize: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          FutureBuilder<_AppStorageFiles>(
            future: _appFilesFuture,
            builder: (context, snapshot) {
              final appFiles = snapshot.data;
              return MediaCard(
                padding: AppSpacing.cardPadding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'App Storage & Caches',
                      style: textTheme.titleSmall!.copyWith(color: surfaces.textPrimary),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    _MetricRow(
                      'SQLite Database',
                      appFiles != null ? AppFormatters.formatBytes(appFiles.dbBytes) : 'Measuring…',
                    ),
                    _MetricRow(
                      'Thumbnail & Preview Cache',
                      thumbBytesAsync.when(
                        data: AppFormatters.formatBytes,
                        loading: () => 'Measuring…',
                        error: (_, _) => 'Unavailable',
                      ),
                    ),
                    _MetricRow(
                      'Other Temporary Files',
                      appFiles != null ? AppFormatters.formatBytes(appFiles.tempBytes) : 'Measuring…',
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        AppButton(
                          label: 'Clear Thumbnail Cache',
                          icon: Icons.cleaning_services_outlined,
                          variant: AppButtonVariant.tonal,
                          compact: true,
                          onPressed: _clearing ? null : () => unawaited(_clearThumbnails()),
                        ),
                        AppButton(
                          label: 'Clear Temp Files',
                          icon: Icons.delete_sweep_outlined,
                          variant: AppButtonVariant.outlined,
                          compact: true,
                          onPressed: _clearing ? null : () => unawaited(_clearTempFiles()),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// ColorOS / OPPO / Realme Background Guidance Screen
// ---------------------------------------------------------------------------

class ColorOsGuidanceScreen extends ConsumerWidget {
  const ColorOsGuidanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final diagAsync = ref.watch(deviceDiagnosticsProvider);
    final surfaces = context.surfaces;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('ColorOS / Battery Guide')),
      body: diagAsync.when(
        loading: () => const LoadingSkeleton(itemCount: 4),
        error: (err, _) => AppEmptyState(
          icon: Icons.error_outline_rounded,
          title: 'Diagnostics Unavailable',
          description: '$err',
        ),
        data: (d) => ListView(
          padding: AppSpacing.screenPadding,
          children: [
            MediaCard(
              padding: AppSpacing.cardPadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Detected Device Status',
                    style: textTheme.titleSmall!.copyWith(color: surfaces.textPrimary),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  _MetricRow('Manufacturer / Model', '${d.manufacturer} ${d.model}'),
                  _MetricRow('Android / API', 'Android ${d.androidVersion} (API ${d.apiLevel})'),
                  _MetricRow('ColorOS / Oplus Family', d.isOplusFamily ? 'Yes' : 'No'),
                  if (d.colorOsVersion != null)
                    _MetricRow('ColorOS Version', d.colorOsVersion!),
                  _MetricRow(
                    'Battery Optimization',
                    d.isIgnoringBatteryOptimizations ? 'Unrestricted' : 'Optimized',
                  ),
                  _MetricRow(
                    'Notifications Enabled',
                    d.notificationsEnabled ? 'Yes' : 'No',
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            MediaCard(
              padding: AppSpacing.cardPadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Optional Manufacturer Settings',
                    style: textTheme.titleSmall!.copyWith(color: surfaces.textPrimary),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'This app never attempts to bypass Android or ColorOS restrictions. '
                    'If large scans or future background audio/uploads pause on OPPO, Realme, or OnePlus phones, '
                    'you can review these optional settings yourself:',
                    style: textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  const _BulletStep('1. Settings → Battery → App battery management → Personal Media Hub → Allow background activity.'),
                  const _BulletStep('2. Lock the app in Recents only when running very large cloud uploads later.'),
                  const _BulletStep('3. Keep App Notifications enabled so Android foreground tasks can show progress.'),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: [
                      AppButton(
                        label: 'Battery Settings',
                        icon: Icons.battery_saver_rounded,
                        variant: AppButtonVariant.tonal,
                        compact: true,
                        onPressed: () => unawaited(
                          ref.read(systemPlatformServiceProvider).openBatteryOptimizationSettings(),
                        ),
                      ),
                      AppButton(
                        label: 'App Info',
                        icon: Icons.settings_outlined,
                        variant: AppButtonVariant.outlined,
                        compact: true,
                        onPressed: () => unawaited(
                          ref.read(systemPlatformServiceProvider).openAppSettings(),
                        ),
                      ),
                      AppButton(
                        label: 'Notifications',
                        icon: Icons.notifications_outlined,
                        variant: AppButtonVariant.outlined,
                        compact: true,
                        onPressed: () => unawaited(
                          ref.read(systemPlatformServiceProvider).openNotificationSettings(),
                        ),
                      ),
                    ],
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

// ---------------------------------------------------------------------------
// Real Device Diagnostics Screen (Full-width cards)
// ---------------------------------------------------------------------------

class DeviceDiagnosticsScreen extends ConsumerWidget {
  const DeviceDiagnosticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final diagAsync = ref.watch(deviceDiagnosticsProvider);
    final surfaces = context.surfaces;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Device Diagnostics'),
        actions: [
          IconButton(
            tooltip: 'Refresh diagnostics',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref.invalidate(deviceDiagnosticsProvider),
          ),
        ],
      ),
      body: diagAsync.when(
        loading: () => const LoadingSkeleton(itemCount: 5),
        error: (err, _) => AppEmptyState(
          icon: Icons.error_outline_rounded,
          title: 'Diagnostics Unavailable',
          description: '$err',
          actionLabel: 'Retry',
          onAction: () => ref.invalidate(deviceDiagnosticsProvider),
        ),
        data: (d) => ListView(
          padding: AppSpacing.screenPadding,
          children: [
            _DiagCard(
              title: 'Hardware & OS',
              children: [
                _MetricRow('Manufacturer', d.manufacturer),
                _MetricRow('Brand / Model', '${d.brand} ${d.model}'),
                _MetricRow('Device Codename', d.device),
                _MetricRow('Android / API', 'Android ${d.androidVersion} (API ${d.apiLevel})'),
                _MetricRow('Security Patch', d.securityPatch),
                if (d.colorOsVersion != null) _MetricRow('ColorOS Version', d.colorOsVersion!),
                _MetricRow('Oplus / ColorOS Family', d.isOplusFamily ? 'Yes' : 'No'),
                _MetricRow('ABIs', d.supportedAbis.join(', ')),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            _DiagCard(
              title: 'Runtime State',
              children: [
                _MetricRow(
                  'Battery Optimization',
                  d.isIgnoringBatteryOptimizations ? 'Unrestricted' : 'Optimized',
                ),
                _MetricRow('Notifications', d.notificationsEnabled ? 'Enabled' : 'Disabled'),
                _MetricRow(
                  'Network',
                  d.isNetworkConnected ? (d.isWifiConnected ? 'Online (Wi-Fi)' : 'Online (Cellular)') : 'Offline',
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            _DiagCard(
              title: 'Display & HDR',
              children: [
                _MetricRow('Resolution', '${d.displayWidthPx} × ${d.displayHeightPx} px'),
                _MetricRow('Refresh Rate', '${d.refreshRateHz.toStringAsFixed(1)} Hz'),
                _MetricRow(
                  'HDR Capabilities',
                  d.supportedHdrTypes.isEmpty ? 'SDR only / none reported' : d.supportedHdrTypes.join(', '),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            _DiagCard(
              title: 'Storage (StatFs)',
              children: [
                StorageIndicator(
                  totalBytes: d.storageTotalBytes,
                  availableBytes: d.storageAvailableBytes,
                  isAvailable: d.storageTotalBytes > 0,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            _DiagCard(
              title: 'Hardware Video Decoders (${d.hardwareVideoDecoders.length})',
              children: d.hardwareVideoDecoders.isEmpty
                  ? [Text('None reported as hardware-accelerated.', style: textTheme.bodySmall)]
                  : d.hardwareVideoDecoders
                      .map(
                        (c) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Text(
                            c,
                            style: textTheme.bodySmall!.copyWith(color: surfaces.textPrimary),
                          ),
                        ),
                      )
                      .toList(growable: false),
            ),
            const SizedBox(height: AppSpacing.sm),
            _DiagCard(
              title: 'Hardware Audio Decoders (${d.hardwareAudioDecoders.length})',
              children: d.hardwareAudioDecoders.isEmpty
                  ? [
                      Text(
                        '0 codecs flagged hardware-accelerated via MediaCodecList.',
                        style: textTheme.bodySmall,
                      ),
                    ]
                  : d.hardwareAudioDecoders
                      .map(
                        (c) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Text(
                            c,
                            style: textTheme.bodySmall!.copyWith(color: surfaces.textPrimary),
                          ),
                        ),
                      )
                      .toList(growable: false),
            ),
            const SizedBox(height: AppSpacing.sm),
            _DiagCard(
              title: 'Audio Outputs (${d.audioOutputs.length})',
              children: d.audioOutputs.isEmpty
                  ? [Text('No active audio output devices reported.', style: textTheme.bodySmall)]
                  : d.audioOutputs
                      .map(
                        (o) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Text(
                            o,
                            style: textTheme.bodySmall!.copyWith(color: surfaces.textPrimary),
                          ),
                        ),
                      )
                      .toList(growable: false),
            ),
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }
}

class _DiagCard extends StatelessWidget {
  const _DiagCard({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return MediaCard(
      padding: AppSpacing.cardPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: Theme.of(context)
                .textTheme
                .titleSmall!
                .copyWith(color: context.surfaces.textPrimary),
          ),
          const SizedBox(height: AppSpacing.xs),
          ...children,
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// About Screen
// ---------------------------------------------------------------------------

class AboutSettingsScreen extends ConsumerWidget {
  const AboutSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final surfaces = context.surfaces;
    return Scaffold(
      appBar: AppBar(title: const Text('About')),
      body: ListView(
        padding: AppSpacing.screenPadding,
        children: [
          MediaCard(
            padding: AppSpacing.cardPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppConstants.appName,
                  style: textTheme.titleLarge!.copyWith(color: surfaces.textPrimary),
                ),
                const SizedBox(height: 2),
                Text('Version ${AppConstants.appVersion} (Android only)', style: textTheme.bodySmall),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Local-first media management built with Flutter, Riverpod, GoRouter, Drift SQLite, '
                  'and modular native Kotlin libraries. No analytics, no ads, no cloud transmission '
                  'without explicit user configuration.',
                  style: textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          MediaCard(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: Column(
              children: [
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                  leading: Icon(Icons.description_outlined, color: surfaces.textSecondary),
                  title: const Text('Open-Source Licenses'),
                  trailing: const Icon(Icons.chevron_right_rounded),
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
      ),
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow(this.label, this.value, {this.emphasize = false});
  final String label;
  final String value;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final surfaces = context.surfaces;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: emphasize
                  ? textTheme.titleSmall!.copyWith(color: surfaces.textPrimary)
                  : textTheme.bodySmall,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: emphasize
                  ? textTheme.titleSmall!.copyWith(color: surfaces.accent)
                  : textTheme.bodyMedium!.copyWith(color: surfaces.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

class _BulletStep extends StatelessWidget {
  const _BulletStep(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(text, style: Theme.of(context).textTheme.bodySmall),
    );
  }
}
