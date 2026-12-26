import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/di/providers.dart';
import '../../../core/platform/generated/system_api.g.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/models/app_preferences.dart';
import '../../../shared/widgets/media_card.dart';

/// Persisted real Settings screen.
/// ONLY live, operational preferences backed by Drift SQLite and real Android APIs
/// are exposed — zero dead switches or placeholder sections.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  String _tabLabel(int index) => switch (index) {
        1 => 'Videos',
        2 => 'Music',
        3 => 'Photos',
        4 => 'Browse',
        _ => 'Home',
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surfaces = context.surfaces;
    final textTheme = Theme.of(context).textTheme;
    final prefs = ref.watch(appPreferencesProvider).asData?.value ?? const AppPreferences();
    final diagnostics = ref.watch(deviceDiagnosticsProvider).asData?.value;
    final perms = ref.watch(permissionsProvider).asData?.value;
    final notifPerm = perms?.where((p) => p.key == 'notifications').firstOrNull;
    final notifStatusLabel = switch (notifPerm?.status) {
      PermissionStatusDto.granted => 'Enabled',
      PermissionStatusDto.restricted => 'Blocked by system',
      PermissionStatusDto.permanentlyDenied => 'Permanently denied',
      PermissionStatusDto.denied => 'Denied',
      PermissionStatusDto.notRequested => 'Not requested',
      _ => 'Unknown',
    };

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: AppSpacing.screenPadding,
        children: [
          const _SectionLabel('General'),
          MediaCard(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Theme',
                  style: textTheme.titleSmall!.copyWith(color: surfaces.textPrimary),
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: AppThemePreset.values.map((preset) {
                    final selected = prefs.themePreset == preset;
                    return ChoiceChip(
                      label: Text(preset.label),
                      selected: selected,
                      onSelected: (_) => unawaited(
                        ref.read(appPreferencesProvider.notifier).setThemePreset(preset),
                      ),
                    );
                  }).toList(growable: false),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Accent Color',
                  style: textTheme.titleSmall!.copyWith(color: surfaces.textPrimary),
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: AppAccentColor.values.map((color) {
                    final selected = prefs.accentColor == color;
                    final swatch = prefs.themePreset.isDark ? color.darkColor : color.lightColor;
                    return InkWell(
                      borderRadius: const BorderRadius.all(Radius.circular(AppSpacing.radiusPill)),
                      onTap: () => unawaited(
                        ref.read(appPreferencesProvider.notifier).setAccentColor(color),
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          borderRadius: const BorderRadius.all(
                            Radius.circular(AppSpacing.radiusPill),
                          ),
                          border: Border.all(
                            color: selected ? swatch : surfaces.borderSubtle,
                            width: selected ? 1.8 : 1,
                          ),
                          color: selected ? swatch.withValues(alpha: 0.14) : Colors.transparent,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(color: swatch, shape: BoxShape.circle),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              color.label,
                              style: textTheme.labelMedium!.copyWith(
                                color: selected ? surfaces.textPrimary : surfaces.textSecondary,
                                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(growable: false),
                ),
                const SizedBox(height: AppSpacing.sm),
                const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.language_rounded, color: surfaces.textSecondary),
                  title: const Text('Language'),
                  subtitle: Text(prefs.languageCode == 'en' ? 'English' : 'Follow system'),
                  trailing: DropdownButton<String>(
                    value: prefs.languageCode == 'en' ? 'en' : 'system',
                    underline: const SizedBox.shrink(),
                    items: const [
                      DropdownMenuItem(value: 'system', child: Text('System')),
                      DropdownMenuItem(value: 'en', child: Text('English')),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        unawaited(ref.read(appPreferencesProvider.notifier).setLanguageCode(value));
                      }
                    },
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.tab_rounded, color: surfaces.textSecondary),
                  title: const Text('Default Landing Tab'),
                  subtitle: Text('Opens ${_tabLabel(prefs.defaultTabIndex)} on launch'),
                  trailing: DropdownButton<int>(
                    value: prefs.defaultTabIndex.clamp(0, 4),
                    underline: const SizedBox.shrink(),
                    items: const [
                      DropdownMenuItem(value: 0, child: Text('Home')),
                      DropdownMenuItem(value: 1, child: Text('Videos')),
                      DropdownMenuItem(value: 2, child: Text('Music')),
                      DropdownMenuItem(value: 3, child: Text('Photos')),
                      DropdownMenuItem(value: 4, child: Text('Browse')),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        unawaited(
                          ref.read(appPreferencesProvider.notifier).setDefaultTabIndex(value),
                        );
                      }
                    },
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: Icon(Icons.animation_rounded, color: surfaces.textSecondary),
                  title: const Text('Animations'),
                  subtitle: const Text('Smooth tab & card transitions'),
                  value: prefs.animationsEnabled,
                  onChanged: (v) => unawaited(
                    ref.read(appPreferencesProvider.notifier).setAnimationsEnabled(v),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: Icon(Icons.vibration_rounded, color: surfaces.textSecondary),
                  title: const Text('Haptic Feedback'),
                  subtitle: const Text('Subtle selection click on tab changes'),
                  value: prefs.hapticsEnabled,
                  onChanged: (v) => unawaited(
                    ref.read(appPreferencesProvider.notifier).setHapticsEnabled(v),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          const _SectionLabel('Library & Sync'),
          MediaCard(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: Column(
              children: [
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                  leading: Icon(Icons.perm_media_outlined, color: surfaces.accent),
                  title: const Text('Library & Indexing'),
                  subtitle: Text(
                    'Auto-scan ${prefs.autoScanEnabled ? 'on' : 'off'} · '
                    'Thumbnails: ${prefs.thumbnailQuality == 'high' ? 'High (512 px)' : 'Balanced (320 px)'}',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push(AppRoutes.settingsLibrary),
                ),
                const Divider(),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                  leading: Icon(Icons.find_replace_rounded, color: surfaces.warning),
                  title: const Text('Potential Duplicates'),
                  subtitle: const Text('Same filename and byte size across MediaStore'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push(AppRoutes.settingsDuplicates),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          const _SectionLabel('Notifications'),
          MediaCard(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: Column(
              children: [
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                  leading: Icon(Icons.notifications_outlined, color: surfaces.info),
                  title: const Text('System Notification Status'),
                  subtitle: Text(notifStatusLabel),
                  trailing: TextButton(
                    onPressed: () => unawaited(
                      ref.read(systemPlatformServiceProvider).openNotificationSettings(),
                    ),
                    child: const Text('Manage'),
                  ),
                ),
                const Divider(),
                SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                  secondary: Icon(Icons.sync_rounded, color: surfaces.textSecondary),
                  title: const Text('Scan Progress Notification'),
                  subtitle: const Text('Real MediaStore indexing progress in status shade'),
                  value: prefs.scanNotificationsEnabled,
                  onChanged: (v) => unawaited(
                    ref.read(appPreferencesProvider.notifier).setScanNotificationsEnabled(v),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          const _SectionLabel('System'),
          MediaCard(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: Column(
              children: [
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                  leading: Icon(Icons.shield_outlined, color: surfaces.success),
                  title: const Text('Permissions'),
                  subtitle: const Text('Media, notifications, nearby Wi-Fi, Bluetooth'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push(AppRoutes.settingsPermissions),
                ),
                if (diagnostics?.isOplusFamily == true) ...[
                  const Divider(),
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                    leading: Icon(Icons.battery_saver_rounded, color: surfaces.warning),
                    title: const Text('ColorOS / OPPO Background Guide'),
                    subtitle: Text(
                      diagnostics?.colorOsVersion != null
                          ? 'Detected ColorOS ${diagnostics!.colorOsVersion}'
                          : 'Device-specific battery & notification checklist',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push(AppRoutes.settingsColorOs),
                  ),
                ],
                const Divider(),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                  leading: Icon(Icons.cloud_outlined, color: surfaces.textSecondary),
                  title: const Text('Cloud & Casting Status'),
                  subtitle: const Text('Live BuildConfig OAuth & Cast SDK check'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push(AppRoutes.settingsCloud),
                ),
                const Divider(),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                  leading: Icon(Icons.storage_rounded, color: surfaces.accent),
                  title: const Text('Storage & Cache'),
                  subtitle: const Text('Device StatFs, indexed media, DB & cache'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push(AppRoutes.settingsStorage),
                ),
                const Divider(),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                  leading: Icon(Icons.memory_rounded, color: surfaces.info),
                  title: const Text('Device Diagnostics'),
                  subtitle: Text(
                    diagnostics != null
                        ? '${diagnostics.manufacturer} ${diagnostics.model} · Android ${diagnostics.androidVersion}'
                        : 'Live hardware codecs, HDR, display & audio outputs',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push(AppRoutes.settingsDiagnostics),
                ),
                if (diagnostics?.isOplusFamily != true) ...[
                  const Divider(),
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                    leading: Icon(Icons.battery_saver_rounded, color: surfaces.textSecondary),
                    title: const Text('ColorOS / Battery Background Guide'),
                    subtitle: const Text('Battery optimization status & manufacturer tips'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push(AppRoutes.settingsColorOs),
                  ),
                ],
                const Divider(),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                  leading: Icon(Icons.info_outline_rounded, color: surfaces.textSecondary),
                  title: const Text('About'),
                  subtitle: const Text('Version ${AppConstants.appVersion} · Privacy & licenses'),
                  trailing: const Icon(Icons.chevron_right_rounded),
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

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 2, bottom: AppSpacing.xs),
      child: Text(
        label.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall!.copyWith(
              color: context.surfaces.textTertiary,
              letterSpacing: 0.9,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}
