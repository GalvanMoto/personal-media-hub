import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/di/providers.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utilities/formatters.dart';
import '../../../shared/models/app_preferences.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_loading.dart';
import '../../../shared/widgets/media_card.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/storage_indicator.dart';

class VideoSettingsScreen extends ConsumerWidget {
  const VideoSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(appPreferencesProvider).asData?.value ?? const AppPreferences();
    final notifier = ref.read(appPreferencesProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Video Settings')),
      body: ListView(
        padding: AppSpacing.screenPadding,
        children: [
          const SectionHeader(
            title: 'Playback Defaults',
            subtitle: 'Persisted in SQLite — applied once Media3 lands in Phase 3',
          ),
          MediaCard(
            padding: const EdgeInsets.all(AppSpacing.xs),
            child: Column(
              children: [
                ListTile(
                  title: const Text('Default playback speed'),
                  subtitle: Text('${prefs.defaultVideoSpeed}×'),
                  trailing: DropdownButton<double>(
                    value: prefs.defaultVideoSpeed,
                    underline: const SizedBox.shrink(),
                    items: const [0.5, 0.75, 1.0, 1.25, 1.5, 2.0]
                        .map((s) => DropdownMenuItem(value: s, child: Text('$s×')))
                        .toList(growable: false),
                    onChanged: (v) {
                      if (v != null) unawaited(notifier.setDefaultVideoSpeed(v));
                    },
                  ),
                ),
                SwitchListTile(
                  title: const Text('Gesture controls'),
                  subtitle: const Text('Swipe for brightness, volume, and seeking'),
                  value: prefs.videoGesturesEnabled,
                  onChanged: (v) => unawaited(notifier.setVideoGesturesEnabled(v)),
                ),
                ListTile(
                  title: const Text('Default zoom mode'),
                  subtitle: Text(prefs.defaultZoomMode.toUpperCase()),
                  trailing: DropdownButton<String>(
                    value: prefs.defaultZoomMode,
                    underline: const SizedBox.shrink(),
                    items: const ['fit', 'fill', 'zoom']
                        .map((m) => DropdownMenuItem(value: m, child: Text(m.toUpperCase())))
                        .toList(growable: false),
                    onChanged: (v) {
                      if (v != null) unawaited(notifier.setDefaultZoomMode(v));
                    },
                  ),
                ),
                SwitchListTile(
                  title: const Text('Resume playback'),
                  subtitle: const Text('Remember last position per video'),
                  value: prefs.resumePlaybackEnabled,
                  onChanged: (v) => unawaited(notifier.setResumePlaybackEnabled(v)),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          const SectionHeader(title: 'Subtitles & Decoder'),
          MediaCard(
            padding: const EdgeInsets.all(AppSpacing.xs),
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Subtitles enabled by default'),
                  value: prefs.subtitlesEnabled,
                  onChanged: (v) => unawaited(notifier.setSubtitlesEnabled(v)),
                ),
                ListTile(
                  title: const Text('Subtitle size'),
                  trailing: DropdownButton<String>(
                    value: prefs.subtitleSize,
                    underline: const SizedBox.shrink(),
                    items: const ['small', 'medium', 'large']
                        .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                        .toList(growable: false),
                    onChanged: (v) {
                      if (v != null) unawaited(notifier.setSubtitleSize(v));
                    },
                  ),
                ),
                ListTile(
                  title: const Text('Decoder preference (placeholder)'),
                  subtitle: const Text('Honored by Media3 engine starting Phase 3'),
                  trailing: DropdownButton<String>(
                    value: prefs.decoderPreference,
                    underline: const SizedBox.shrink(),
                    items: const ['auto', 'hardware', 'software']
                        .map((d) => DropdownMenuItem(value: d, child: Text(d)))
                        .toList(growable: false),
                    onChanged: (v) {
                      if (v != null) unawaited(notifier.setDecoderPreference(v));
                    },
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

class AudioSettingsScreen extends ConsumerWidget {
  const AudioSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(appPreferencesProvider).asData?.value ?? const AppPreferences();
    final notifier = ref.read(appPreferencesProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Audio Settings')),
      body: ListView(
        padding: AppSpacing.screenPadding,
        children: [
          MediaCard(
            padding: const EdgeInsets.all(AppSpacing.xs),
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.equalizer_rounded, color: context.surfaces.secondary),
                  title: const Text('Equalizer & Audio Effects'),
                  subtitle: const Text('Runtime OEM AudioFX support checked in Phase 7'),
                  onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Equalizer integration is scheduled for Phase 7.'),
                    ),
                  ),
                ),
                ListTile(
                  title: const Text('Crossfade'),
                  subtitle: Text(
                    prefs.audioCrossfadeSeconds == 0
                        ? 'Off (gapless preferred)'
                        : '${prefs.audioCrossfadeSeconds} seconds',
                  ),
                  trailing: DropdownButton<int>(
                    value: prefs.audioCrossfadeSeconds,
                    underline: const SizedBox.shrink(),
                    items: const [0, 2, 4, 6, 8, 12]
                        .map((s) => DropdownMenuItem(value: s, child: Text(s == 0 ? 'Off' : '${s}s')))
                        .toList(growable: false),
                    onChanged: (v) {
                      if (v != null) unawaited(notifier.setAudioCrossfadeSeconds(v));
                    },
                  ),
                ),
                SwitchListTile(
                  title: const Text('Background playback'),
                  subtitle: const Text('Uses MediaLibraryService foreground notification (Phase 3)'),
                  value: prefs.backgroundPlaybackEnabled,
                  onChanged: (v) => unawaited(notifier.setBackgroundPlaybackEnabled(v)),
                ),
                ListTile(
                  title: const Text('Default sleep timer'),
                  subtitle: Text(
                    prefs.sleepTimerMinutes == 0 ? 'Off' : '${prefs.sleepTimerMinutes} minutes',
                  ),
                  trailing: DropdownButton<int>(
                    value: prefs.sleepTimerMinutes,
                    underline: const SizedBox.shrink(),
                    items: const [0, 15, 30, 45, 60, 90]
                        .map(
                          (m) => DropdownMenuItem(
                            value: m,
                            child: Text(m == 0 ? 'Off' : '$m min'),
                          ),
                        )
                        .toList(growable: false),
                    onChanged: (v) {
                      if (v != null) unawaited(notifier.setSleepTimerMinutes(v));
                    },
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

class LibrarySettingsScreen extends ConsumerWidget {
  const LibrarySettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(appPreferencesProvider).asData?.value ?? const AppPreferences();
    final notifier = ref.read(appPreferencesProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Library Settings')),
      body: ListView(
        padding: AppSpacing.screenPadding,
        children: [
          MediaCard(
            padding: const EdgeInsets.all(AppSpacing.xs),
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Automatic incremental scan'),
                  subtitle: const Text('Uses MediaStore GENERATION_MODIFIED in Phase 3'),
                  value: prefs.autoScanEnabled,
                  onChanged: (v) => unawaited(notifier.setAutoScanEnabled(v)),
                ),
                const ListTile(
                  title: Text('Included folders'),
                  subtitle: Text('No SAF directories added yet (Phase 3/4)'),
                ),
                const ListTile(
                  title: Text('Excluded folders'),
                  subtitle: Text('None configured'),
                ),
                ListTile(
                  title: const Text('Thumbnail quality'),
                  trailing: DropdownButton<String>(
                    value: prefs.thumbnailQuality,
                    underline: const SizedBox.shrink(),
                    items: const ['balanced', 'high']
                        .map((q) => DropdownMenuItem(value: q, child: Text(q)))
                        .toList(growable: false),
                    onChanged: (v) {
                      if (v != null) unawaited(notifier.setThumbnailQuality(v));
                    },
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

class CloudSettingsScreen extends ConsumerWidget {
  const CloudSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ref.watch(connectedServicesProvider);
    final surfaces = context.surfaces;
    return Scaffold(
      appBar: AppBar(title: const Text('Cloud Integrations')),
      body: ListView(
        padding: AppSpacing.screenPadding,
        children: [
          MediaCard(
            padding: const EdgeInsets.all(AppSpacing.xs),
            child: services.when(
              data: (list) => Column(
                children: list
                    .where((s) => s.id != 'casting')
                    .map(
                      (s) => ConnectionStatusTile(
                        service: s,
                        icon: s.id == 'google_drive'
                            ? Icons.add_to_drive_rounded
                            : Icons.smart_display_outlined,
                      ),
                    )
                    .toList(growable: false),
              ),
              loading: () => const Padding(
                padding: EdgeInsets.all(AppSpacing.md),
                child: AppLoadingIndicator(),
              ),
              error: (err, _) => Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: Text('Error: $err'),
              ),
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
                    Icon(Icons.lock_outline_rounded, size: 18, color: surfaces.secondary),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      'Privacy & Scope Guarantees',
                      style: Theme.of(context).textTheme.titleSmall!.copyWith(
                            color: surfaces.textPrimary,
                          ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '• Google Drive uses minimum non-sensitive drive.file scope.\n'
                  '• YouTube uploads ALWAYS default strictly to PRIVATE.\n'
                  '• OAuth tokens will be stored in Android Keystore + Tink DataStore (never SQLite).\n'
                  '• No account is required for local media playback.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class CastingSettingsScreen extends ConsumerWidget {
  const CastingSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(appPreferencesProvider).asData?.value ?? const AppPreferences();
    final notifier = ref.read(appPreferencesProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Casting Settings')),
      body: ListView(
        padding: AppSpacing.screenPadding,
        children: [
          MediaCard(
            padding: const EdgeInsets.all(AppSpacing.xs),
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Auto-discover devices on Wi-Fi'),
                  subtitle: const Text('Google Cast & DLNA/UPnP discovery lands in Phase 6'),
                  value: prefs.castAutoDiscoverEnabled,
                  onChanged: (v) => unawaited(notifier.setCastAutoDiscoverEnabled(v)),
                ),
                ListTile(
                  title: const Text('Preferred protocol'),
                  trailing: DropdownButton<String>(
                    value: prefs.defaultCastProtocol,
                    underline: const SizedBox.shrink(),
                    items: const {
                      'auto': 'Auto',
                      'google_cast': 'Google Cast',
                      'dlna': 'DLNA / UPnP',
                    }
                        .entries
                        .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                        .toList(growable: false),
                    onChanged: (v) {
                      if (v != null) unawaited(notifier.setDefaultCastProtocol(v));
                    },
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

class StorageSettingsScreen extends ConsumerStatefulWidget {
  const StorageSettingsScreen({super.key});

  @override
  ConsumerState<StorageSettingsScreen> createState() => _StorageSettingsScreenState();
}

class _StorageSettingsScreenState extends ConsumerState<StorageSettingsScreen> {
  int? _dbBytes;
  int? _tempBytes;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_measureAppStorage());
  }

  Future<void> _measureAppStorage() async {
    try {
      final docsDir = await getApplicationDocumentsDirectory();
      final dbFile = File(p.join(docsDir.path, '${AppConstants.databaseName}.sqlite'));
      final dbSize = await dbFile.exists() ? await dbFile.length() : 0;

      final tempDir = await getTemporaryDirectory();
      var tempSize = 0;
      if (await tempDir.exists()) {
        await for (final entity in tempDir.list(recursive: true, followLinks: false)) {
          if (entity is File) {
            tempSize += await entity.length();
          }
        }
      }
      if (mounted) {
        setState(() {
          _dbBytes = dbSize;
          _tempBytes = tempSize;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _clearTempCache() async {
    try {
      final tempDir = await getTemporaryDirectory();
      if (await tempDir.exists()) {
        await for (final entity in tempDir.list(followLinks: false)) {
          await entity.delete(recursive: true);
        }
      }
      await _measureAppStorage();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Temporary app cache cleared.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to clear cache: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final diagnostics = ref.watch(deviceDiagnosticsProvider);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Storage')),
      body: ListView(
        padding: AppSpacing.screenPadding,
        children: [
          const SectionHeader(title: 'Internal Device Storage (StatFs)'),
          MediaCard(
            padding: AppSpacing.cardPadding,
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
          const SizedBox(height: AppSpacing.lg),
          const SectionHeader(title: 'Application Storage'),
          MediaCard(
            padding: AppSpacing.cardPadding,
            child: _loading
                ? const AppLoadingIndicator(label: 'Measuring app files…')
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _DiagRow('SQLite database', _dbBytes == null ? 'Unavailable' : AppFormatters.formatBytes(_dbBytes!)),
                      _DiagRow('Temporary cache', _tempBytes == null ? 'Unavailable' : AppFormatters.formatBytes(_tempBytes!)),
                      const _DiagRow('Thumbnail cache', 'Created in Phase 3'),
                      const SizedBox(height: AppSpacing.md),
                      AppButton(
                        label: 'Clear Temporary Cache',
                        icon: Icons.cleaning_services_outlined,
                        variant: AppButtonVariant.outlined,
                        isExpanded: true,
                        onPressed: () => unawaited(_clearTempCache()),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Only deletes files inside this app\'s temporary directory. '
                        'Your personal media and saved preferences are never touched.',
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class DeviceDiagnosticsScreen extends ConsumerWidget {
  const DeviceDiagnosticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final diagnostics = ref.watch(deviceDiagnosticsProvider);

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
      body: ListView(
        padding: AppSpacing.screenPadding,
        children: [
          diagnostics.when(
            data: (d) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                MediaCard(
                  padding: AppSpacing.cardPadding,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('System', style: textTheme.titleMedium),
                      const SizedBox(height: AppSpacing.xs),
                      _DiagRow('Manufacturer', d.manufacturer),
                      _DiagRow('Brand / Model', '${d.brand} · ${d.model}'),
                      _DiagRow('Codename', d.device),
                      _DiagRow('Android', '${d.androidVersion} (API ${d.apiLevel})'),
                      _DiagRow('Security Patch', d.securityPatch),
                      _DiagRow('ColorOS / realme UI', d.colorOsVersion ?? 'Not detected'),
                      _DiagRow('ABIs', d.supportedAbis.join(', ')),
                      _DiagRow(
                        'Storage',
                        '${AppFormatters.formatBytes(d.storageAvailableBytes)} free / '
                            '${AppFormatters.formatBytes(d.storageTotalBytes)} total',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                MediaCard(
                  padding: AppSpacing.cardPadding,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Display & Audio Outputs', style: textTheme.titleMedium),
                      const SizedBox(height: AppSpacing.xs),
                      _DiagRow('Resolution', '${d.displayWidthPx}×${d.displayHeightPx}'),
                      _DiagRow('Refresh Rate', '${d.refreshRateHz.toStringAsFixed(1)} Hz'),
                      _DiagRow(
                        'HDR Profiles',
                        d.supportedHdrTypes.isEmpty
                            ? 'None reported'
                            : d.supportedHdrTypes.join(', '),
                      ),
                      _DiagRow(
                        'Audio Outputs',
                        d.audioOutputs.isEmpty ? 'None reported' : d.audioOutputs.join('\n'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                MediaCard(
                  padding: AppSpacing.cardPadding,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Hardware Decoders (${d.hardwareVideoDecoders.length} video · '
                        '${d.hardwareAudioDecoders.length} audio)',
                        style: textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      if (d.hardwareVideoDecoders.isEmpty)
                        Text('No hardware video decoders reported.', style: textTheme.bodySmall)
                      else
                        ...d.hardwareVideoDecoders.map(
                          (c) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Text(c, style: textTheme.bodySmall),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                MediaCard(
                  padding: AppSpacing.cardPadding,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Runtime Permissions', style: textTheme.titleMedium),
                      const SizedBox(height: AppSpacing.xs),
                      ...d.permissionStatuses.entries.map(
                        (e) => _DiagRow(e.key, e.value ? 'Granted' : 'Not granted'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            loading: () => const MediaCard(
              padding: EdgeInsets.all(AppSpacing.lg),
              child: AppLoadingIndicator(label: 'Collecting Android capabilities…'),
            ),
            error: (err, _) => MediaCard(
              padding: AppSpacing.cardPadding,
              child: Text(
                'Failed to query native diagnostics: $err',
                style: textTheme.bodyMedium!.copyWith(color: context.surfaces.error),
              ),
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
                Text(AppConstants.appName, style: textTheme.titleLarge),
                const SizedBox(height: 2),
                Text('Version ${AppConstants.appVersion} (Phase 2 UI Shell)', style: textTheme.bodySmall),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Privacy Commitment: Personal Media Hub has no analytics, no advertising, '
                  'and requires no login for local media playback. YouTube uploads default '
                  'strictly to PRIVATE and OAuth tokens are never stored in plain SQLite.',
                  style: textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.md),
                AppButton(
                  label: 'Open-Source Licenses',
                  icon: Icons.description_outlined,
                  variant: AppButtonVariant.tonal,
                  isExpanded: true,
                  onPressed: () => showLicensePage(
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

class _DiagRow extends StatelessWidget {
  const _DiagRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final surfaces = context.surfaces;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 2, child: Text(label, style: textTheme.bodySmall)),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            flex: 3,
            child: Text(
              value,
              style: textTheme.bodyMedium!.copyWith(color: surfaces.textPrimary),
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }
}
