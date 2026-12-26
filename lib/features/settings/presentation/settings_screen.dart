import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/di/providers.dart';
import '../../../core/platform/generated/system_api.g.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utilities/formatters.dart';
import '../../../shared/models/app_preferences.dart';
import '../../../shared/widgets/action_sheets.dart';
import '../../../shared/widgets/app_group.dart';
import '../../../shared/widgets/app_page.dart';
import '../../../shared/widgets/glass.dart';
import '../../../shared/widgets/media_card.dart';
import '../../../shared/widgets/section_header.dart';

/// Every row here changes something real; nothing is listed before it works.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static const List<String> _tabs = ['Home', 'Videos', 'Music', 'Photos', 'Browse'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surfaces = context.surfaces;
    final prefs = ref.watch(appPreferencesProvider).asData?.value ?? const AppPreferences();
    final notifier = ref.read(appPreferencesProvider.notifier);
    final diagnostics = ref.watch(deviceDiagnosticsProvider).asData?.value;
    final permissions = ref.watch(permissionsProvider).asData?.value;
    final notifications = permissions?.where((p) => p.key == 'notifications').firstOrNull;
    final notificationsOff =
        notifications != null && notifications.status != PermissionStatusDto.granted;
    final media = permissions
        ?.where((p) => p.isMediaLibrary && p.status != PermissionStatusDto.notApplicable);
    final lastScanAt = prefs.lastScanAtMs;
    final tabIndex = prefs.defaultTabIndex.clamp(0, 4);

    void open(String route) => unawaited(context.push(route));

    return AppPage(
      title: 'Settings',
      slivers: (context, layout) => [
        layout.box(
          AdaptiveColumns(
            layout: layout,
            first: [
              _Appearance(prefs: prefs),
              AppGroup(
                title: 'Behavior',
                children: [
                  AppRow(
                    icon: Icons.tab_rounded,
                    title: 'Start on',
                    value: _tabs[tabIndex],
                    showChevron: true,
                    onTap: () async {
                      final picked = await showChoiceSheet<int>(
                        context,
                        title: 'Start on',
                        options: const [0, 1, 2, 3, 4],
                        labelBuilder: (i) => _tabs[i],
                        selected: tabIndex,
                      );
                      if (picked != null) await notifier.setDefaultTabIndex(picked);
                    },
                  ),
                  AppSwitchRow(
                    icon: Icons.animation_rounded,
                    title: 'Animations',
                    value: prefs.animationsEnabled,
                    onChanged: (v) => unawaited(notifier.setAnimationsEnabled(v)),
                  ),
                  AppSwitchRow(
                    icon: Icons.vibration_rounded,
                    title: 'Vibrate on tab change',
                    value: prefs.hapticsEnabled,
                    onChanged: (v) => unawaited(notifier.setHapticsEnabled(v)),
                  ),
                  AppSwitchRow(
                    icon: Icons.notifications_none_rounded,
                    title: 'Scan progress notification',
                    subtitle: notificationsOff ? 'Notifications are off for this app' : null,
                    value: prefs.scanNotificationsEnabled && !notificationsOff,
                    onChanged: (v) async {
                      if (v && notificationsOff) {
                        final platform = ref.read(systemPlatformServiceProvider);
                        if (notifications.canRequestInApp) {
                          final status = await ref
                              .read(permissionsProvider.notifier)
                              .request('notifications');
                          if (status != PermissionStatusDto.granted) return;
                        } else {
                          await platform.openNotificationSettings();
                        }
                      }
                      await notifier.setScanNotificationsEnabled(v);
                    },
                  ),
                ],
              ),
            ],
            second: [
              AppGroup(
                title: 'Library',
                children: [
                  AppRow(
                    icon: Icons.shield_outlined,
                    iconColor: surfaces.photo,
                    title: 'Permissions',
                    subtitle: media == null
                        ? null
                        : media.every((p) => p.status == PermissionStatusDto.granted)
                            ? 'Videos, music and photos allowed'
                            : media.any((p) => p.allowsReading)
                                ? 'Some media is not allowed yet'
                                : 'No media allowed yet',
                    showChevron: true,
                    onTap: () => open(AppRoutes.settingsPermissions),
                  ),
                  AppRow(
                    icon: Icons.video_library_outlined,
                    iconColor: surfaces.video,
                    title: 'Scanning and folders',
                    subtitle: lastScanAt == null
                        ? 'Not scanned yet'
                        : 'Checked ${AppFormatters.formatWhen(
                            DateTime.fromMillisecondsSinceEpoch(lastScanAt),
                            DateTime.now(),
                          )}',
                    showChevron: true,
                    onTap: () => open(AppRoutes.settingsLibrary),
                  ),
                  AppRow(
                    icon: Icons.pie_chart_outline_rounded,
                    iconColor: surfaces.folder,
                    title: 'Storage',
                    showChevron: true,
                    onTap: () => open(AppRoutes.settingsStorage),
                  ),
                  AppRow(
                    icon: Icons.copy_all_rounded,
                    iconColor: surfaces.music,
                    title: 'Find duplicates',
                    showChevron: true,
                    onTap: () => open(AppRoutes.settingsDuplicates),
                  ),
                ],
              ),
              AppGroup(
                title: 'Phone and app',
                children: [
                  AppRow(
                    icon: Icons.battery_charging_full_rounded,
                    title: 'Battery and background use',
                    subtitle: diagnostics == null
                        ? null
                        : diagnostics.isIgnoringBatteryOptimizations
                            ? 'Can keep running in the background'
                            : 'Android may pause long scans',
                    showChevron: true,
                    onTap: () => open(AppRoutes.settingsColorOs),
                  ),
                  AppRow(
                    icon: Icons.cast_rounded,
                    title: 'Cloud and casting',
                    showChevron: true,
                    onTap: () => open(AppRoutes.settingsCloud),
                  ),
                  AppRow(
                    icon: Icons.phone_android_rounded,
                    title: 'Device info',
                    subtitle: diagnostics == null
                        ? null
                        : '${diagnostics.brand} ${diagnostics.model}, '
                            'Android ${diagnostics.androidVersion}',
                    showChevron: true,
                    onTap: () => open(AppRoutes.settingsDiagnostics),
                  ),
                  AppRow(
                    icon: Icons.info_outline_rounded,
                    title: 'About',
                    value: AppConstants.appVersion,
                    showChevron: true,
                    onTap: () => open(AppRoutes.settingsAbout),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Appearance extends ConsumerWidget {
  const _Appearance({required this.prefs});

  final AppPreferences prefs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surfaces = context.surfaces;
    final notifier = ref.read(appPreferencesProvider.notifier);
    final palette = ref.watch(systemPaletteProvider).asData?.value;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'Appearance'),
        MediaCard(
          padding: AppSpacing.cardPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final preset in AppThemePreset.values) ...[
                    if (preset != AppThemePreset.values.first)
                      const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: _Option(
                        label: preset.label,
                        selected: prefs.themePreset == preset,
                        onTap: () => unawaited(notifier.setThemePreset(preset)),
                        child: _ThemePreview(
                          preset: preset,
                          accent: surfaces.accent,
                          selected: prefs.themePreset == preset,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final color in AppAccentColor.values)
                    Expanded(
                      child: _Option(
                        label: color.label,
                        selected: prefs.accentColor == color,
                        onTap: () => unawaited(notifier.setAccentColor(color)),
                        child: _AccentDot(
                          color: color == AppAccentColor.phone && palette != null
                              ? (isDark ? palette.darkAccent : palette.lightAccent)
                              : (isDark ? color.darkColor : color.lightColor),
                          selected: prefs.accentColor == color,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.child,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return Semantics(
      button: true,
      selected: selected,
      child: PressScale(
        scale: 0.94,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Column(
            children: [
              child,
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15),
                style: Theme.of(context).textTheme.labelSmall!.copyWith(
                      color: selected ? surfaces.accent : surfaces.textSecondary,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A tiny page in the theme it stands for. "Match phone" shows both halves.
class _ThemePreview extends StatelessWidget {
  const _ThemePreview({required this.preset, required this.accent, required this.selected});

  final AppThemePreset preset;
  final Color accent;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final halves = switch (preset) {
      AppThemePreset.system => const [AppSurfacePalette.light, AppSurfacePalette.amoled],
      AppThemePreset.amoled => const [AppSurfacePalette.amoled],
      AppThemePreset.dark => const [AppSurfacePalette.dark],
      AppThemePreset.light => const [AppSurfacePalette.light],
    };
    return CustomPaint(
      foregroundPainter: ContourPainter(
        borderRadius: AppSpacing.borderRadiusMd,
        brightness: Theme.of(context).brightness,
        selected: selected ? accent : null,
      ),
      child: ClipRRect(
        borderRadius: AppSpacing.borderRadiusMd,
        child: SizedBox(
          height: 92,
          child: Row(
            children: [
              for (final p in halves)
                Expanded(
                  child: ColoredBox(
                    color: p.background,
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _bar(p.textPrimary, 5, 0.6),
                          const SizedBox(height: 7),
                          Expanded(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: p.surfaceElevated,
                                borderRadius: AppSpacing.borderRadiusXs,
                              ),
                              child: const SizedBox.expand(),
                            ),
                          ),
                          const SizedBox(height: 7),
                          _bar(accent, 8, 1),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _bar(Color color, double height, double widthFactor) => FractionallySizedBox(
        widthFactor: widthFactor,
        child: Container(
          height: height,
          decoration: BoxDecoration(color: color, borderRadius: AppSpacing.borderRadiusPill),
        ),
      );
}

class _AccentDot extends StatelessWidget {
  const _AccentDot({required this.color, required this.selected});

  final Color color;
  final bool selected;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: AppMotion.effective(context, AppMotion.fast),
        width: 40,
        height: 40,
        padding: EdgeInsets.all(selected ? 4 : 0),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: selected ? color : Colors.transparent, width: 2),
        ),
        child: DecoratedBox(decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
      );
}
