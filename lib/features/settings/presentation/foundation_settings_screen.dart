import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_loading.dart';
import '../../../shared/widgets/section_header.dart';

/// Phase 1 Settings screen with two genuinely wired capabilities:
/// 1. Persistent Dark Charcoal / AMOLED Black theme switch (Drift SQLite).
/// 2. Live Android Device Diagnostics via Kotlin + Pigeon.
class FoundationSettingsScreen extends ConsumerWidget {
  const FoundationSettingsScreen({super.key});

  String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    const gb = 1024 * 1024 * 1024;
    const mb = 1024 * 1024;
    if (bytes >= gb) return '${(bytes / gb).toStringAsFixed(1)} GB';
    return '${(bytes / mb).toStringAsFixed(0)} MB';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final activePreset = ref.watch(themePresetProvider).maybeWhen(
          data: (preset) => preset,
          orElse: () => AppThemePreset.dark,
        );
    final diagnostics = ref.watch(deviceDiagnosticsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings & Diagnostics')),
      body: ListView(
        padding: AppSpacing.screenPadding,
        children: [
          const SectionHeader(
            title: 'Appearance',
            subtitle: 'Persisted locally in Drift SQLite (app_settings)',
          ),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: AppThemePreset.values.map((preset) {
                final isSelected = preset == activePreset;
                return InkWell(
                  onTap: () {
                    unawaited(ref.read(settingsRepositoryProvider).setThemePreset(preset));
                  },
                  borderRadius: AppSpacing.borderRadiusMd,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.xs,
                      horizontal: AppSpacing.xs,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isSelected
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_off_rounded,
                          size: 20,
                          color: isSelected ? AppColors.primary : AppColors.textTertiary,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(preset.label, style: textTheme.titleMedium),
                              Text(
                                preset == AppThemePreset.amoled
                                    ? 'True #000000 black background for OLED panels'
                                    : 'Deep charcoal layered surfaces',
                                style: textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(growable: false),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          SectionHeader(
            title: 'Device Diagnostics',
            subtitle: 'Real runtime capabilities reported by Android APIs',
            trailing: AppButton(
              label: 'Refresh',
              variant: AppButtonVariant.outlined,
              onPressed: () => ref.invalidate(deviceDiagnosticsProvider),
            ),
          ),
          diagnostics.when(
            data: (d) => Column(
              children: [
                AppCard(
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
                        '${_formatBytes(d.storageAvailableBytes)} free / '
                            '${_formatBytes(d.storageTotalBytes)} total',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Display & Audio Outputs', style: textTheme.titleMedium),
                      const SizedBox(height: AppSpacing.xs),
                      _DiagRow(
                        'Resolution',
                        '${d.displayWidthPx}×${d.displayHeightPx}',
                      ),
                      _DiagRow(
                        'Refresh Rate',
                        '${d.refreshRateHz.toStringAsFixed(1)} Hz',
                      ),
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
                AppCard(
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
                AppCard(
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
            loading: () => const AppCard(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
                child: AppLoadingIndicator(label: 'Collecting Android capabilities…'),
              ),
            ),
            error: (err, _) => AppCard(
              child: Text(
                'Failed to query native diagnostics: $err',
                style: textTheme.bodyMedium!.copyWith(color: AppColors.error),
              ),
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
              style: textTheme.bodyMedium!.copyWith(color: AppColors.textPrimary),
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }
}
