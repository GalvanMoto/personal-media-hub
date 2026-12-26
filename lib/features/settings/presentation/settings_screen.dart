import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/di/providers.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/models/app_preferences.dart';
import '../../../shared/widgets/media_card.dart';
import '../../../shared/widgets/section_header.dart';

const List<String> _tabLabels = ['Home', 'Videos', 'Music', 'Photos', 'Browse'];

/// Complete Settings Hub with real Drift-persisted preferences and sub-screens
/// covering General, Video, Audio, Library, Cloud, Casting, Storage, and About.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(appPreferencesProvider).asData?.value ?? const AppPreferences();
    final notifier = ref.read(appPreferencesProvider.notifier);
    final surfaces = context.surfaces;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: AppSpacing.screenPadding,
        children: [
          const SectionHeader(title: 'General'),
          MediaCard(
            padding: const EdgeInsets.all(AppSpacing.xs),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.xs,
                    AppSpacing.xs,
                    AppSpacing.xs,
                    AppSpacing.xxs,
                  ),
                  child: Text('Theme', style: textTheme.titleSmall),
                ),
                ...AppThemePreset.values.map((preset) {
                  final selected = prefs.themePreset == preset;
                  final subtitle = switch (preset) {
                    AppThemePreset.amoled => 'True #000000 black for OLED panels',
                    AppThemePreset.dark => 'Deep charcoal layered surfaces',
                    AppThemePreset.light => 'Crisp daylight light theme',
                  };
                  return ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                    shape: const RoundedRectangleBorder(borderRadius: AppSpacing.borderRadiusMd),
                    leading: Icon(
                      selected
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_off_rounded,
                      color: selected ? surfaces.accent : surfaces.textTertiary,
                    ),
                    title: Text(preset.label, style: textTheme.bodyLarge),
                    subtitle: Text(subtitle, style: textTheme.bodySmall),
                    onTap: () => unawaited(notifier.setThemePreset(preset)),
                  );
                }),
                const Divider(),
                ListTile(
                  leading: Icon(Icons.language_rounded, color: surfaces.textSecondary),
                  title: const Text('Language'),
                  subtitle: Text(prefs.languageCode == 'system' ? 'Follow system' : 'English'),
                  trailing: Icon(Icons.chevron_right_rounded, color: surfaces.textTertiary),
                  onTap: () => _pickStringOption(
                    context,
                    title: 'Language',
                    current: prefs.languageCode,
                    options: const {'system': 'Follow system', 'en': 'English'},
                    onSelected: (v) => unawaited(notifier.setLanguageCode(v)),
                  ),
                ),
                ListTile(
                  leading: Icon(Icons.home_outlined, color: surfaces.textSecondary),
                  title: const Text('Default landing tab'),
                  subtitle: Text(_tabLabels[prefs.defaultTabIndex.clamp(0, 4)]),
                  trailing: Icon(Icons.chevron_right_rounded, color: surfaces.textTertiary),
                  onTap: () => _pickStringOption(
                    context,
                    title: 'Default landing tab',
                    current: '${prefs.defaultTabIndex}',
                    options: {
                      for (var i = 0; i < _tabLabels.length; i++) '$i': _tabLabels[i],
                    },
                    onSelected: (v) => unawaited(notifier.setDefaultTabIndex(int.parse(v))),
                  ),
                ),
                SwitchListTile(
                  secondary: Icon(Icons.animation_rounded, color: surfaces.textSecondary),
                  title: const Text('Animations'),
                  subtitle: const Text('Also respects OS reduced-motion setting'),
                  value: prefs.animationsEnabled,
                  onChanged: (v) => unawaited(notifier.setAnimationsEnabled(v)),
                ),
                SwitchListTile(
                  secondary: Icon(Icons.visibility_outlined, color: surfaces.warning),
                  title: const Text('UI Preview Data'),
                  subtitle: const Text('Isolated sample items only (never mixed with real files)'),
                  value: prefs.previewDataEnabled,
                  onChanged: (v) => unawaited(notifier.setPreviewDataEnabled(v)),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          const SectionHeader(title: 'Preferences'),
          MediaCard(
            padding: const EdgeInsets.all(AppSpacing.xs),
            child: Column(
              children: [
                _SettingsLinkTile(
                  icon: Icons.movie_outlined,
                  title: 'Video',
                  subtitle: 'Speed ${prefs.defaultVideoSpeed}× · Zoom ${prefs.defaultZoomMode} · Subtitles',
                  onTap: () => context.push(AppRoutes.settingsVideo),
                ),
                _SettingsLinkTile(
                  icon: Icons.music_note_outlined,
                  title: 'Audio',
                  subtitle: 'Crossfade ${prefs.audioCrossfadeSeconds}s · Background playback · Sleep timer',
                  onTap: () => context.push(AppRoutes.settingsAudio),
                ),
                _SettingsLinkTile(
                  icon: Icons.folder_outlined,
                  title: 'Library',
                  subtitle: 'Scanning rules, folders, thumbnail quality & cache',
                  onTap: () => context.push(AppRoutes.settingsLibrary),
                ),
                _SettingsLinkTile(
                  icon: Icons.cloud_outlined,
                  title: 'Cloud',
                  subtitle: 'Google Drive & YouTube (not connected)',
                  onTap: () => context.push(AppRoutes.settingsCloud),
                ),
                _SettingsLinkTile(
                  icon: Icons.cast_rounded,
                  title: 'Casting',
                  subtitle: 'Google Cast & DLNA/UPnP preferences',
                  onTap: () => context.push(AppRoutes.settingsCasting),
                ),
                _SettingsLinkTile(
                  icon: Icons.storage_rounded,
                  title: 'Storage',
                  subtitle: 'Device storage telemetry, database size & cache',
                  onTap: () => context.push(AppRoutes.settingsStorage),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          const SectionHeader(title: 'About & System'),
          MediaCard(
            padding: const EdgeInsets.all(AppSpacing.xs),
            child: Column(
              children: [
                _SettingsLinkTile(
                  icon: Icons.memory_rounded,
                  title: 'Device Diagnostics',
                  subtitle: 'Live ColorOS, HDR, codecs, audio routes & permissions',
                  onTap: () => context.push(AppRoutes.settingsDiagnostics),
                ),
                _SettingsLinkTile(
                  icon: Icons.info_outline_rounded,
                  title: 'About',
                  subtitle: 'Version ${AppConstants.appVersion} · Licenses · Privacy',
                  onTap: () => context.push(AppRoutes.settingsAbout),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }
}

class _SettingsLinkTile extends StatelessWidget {
  const _SettingsLinkTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return ListTile(
      leading: Icon(icon, color: surfaces.textSecondary),
      title: Text(title),
      subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Icon(Icons.chevron_right_rounded, color: surfaces.textTertiary),
      onTap: onTap,
    );
  }
}

Future<void> _pickStringOption(
  BuildContext context, {
  required String title,
  required String current,
  required Map<String, String> options,
  required ValueChanged<String> onSelected,
}) {
  return showModalBottomSheet<void>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: AppSpacing.xs),
            ...options.entries.map(
              (entry) => ListTile(
                leading: Icon(
                  entry.key == current
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_off_rounded,
                  color: entry.key == current
                      ? ctx.surfaces.accent
                      : ctx.surfaces.textTertiary,
                ),
                title: Text(entry.value),
                onTap: () {
                  onSelected(entry.key);
                  Navigator.of(ctx).pop();
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
