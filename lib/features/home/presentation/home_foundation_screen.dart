import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/di/providers.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_loading.dart';
import '../../../shared/widgets/section_header.dart';

/// Phase 1 foundation home screen.
/// Displays ONLY real live status (Drift database health, active theme preset,
/// and native Kotlin device capability summary) — zero dummy media or dead buttons.
class HomeFoundationScreen extends ConsumerWidget {
  const HomeFoundationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final themePreset = ref.watch(themePresetProvider).maybeWhen(
          data: (preset) => preset,
          orElse: () => AppThemePreset.dark,
        );
    final dbSchema = ref.watch(dbSchemaVersionProvider);
    final diagnostics = ref.watch(deviceDiagnosticsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppConstants.appName),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.md),
            child: Chip(
              label: const Text('Phase 1'),
              backgroundColor: AppColors.primaryContainer,
              side: BorderSide(color: context.surfaces.borderSubtle),
              labelStyle: textTheme.labelSmall!.copyWith(color: AppColors.primary),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: AppSpacing.screenPadding,
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Architecture Foundation Active', style: textTheme.titleLarge),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Media playback, gallery indexing, Google Drive, YouTube, '
                  'and casting modules are intentionally unimplemented until '
                  'Phase 1 review completes.',
                  style: textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    _StatusChip(
                      icon: Icons.palette_outlined,
                      label: themePreset.label,
                      color: AppColors.primary,
                    ),
                    dbSchema.when(
                      data: (v) => _StatusChip(
                        icon: Icons.storage_rounded,
                        label: 'SQLite Ready (v$v)',
                        color: AppColors.success,
                      ),
                      loading: () => const _StatusChip(
                        icon: Icons.storage_rounded,
                        label: 'Checking DB…',
                        color: AppColors.textSecondary,
                      ),
                      error: (_, _) => const _StatusChip(
                        icon: Icons.error_outline_rounded,
                        label: 'DB Error',
                        color: AppColors.error,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          const SectionHeader(
            title: 'Live Android Device Snapshot',
            subtitle: 'Queried directly via Kotlin + Pigeon (no emulator defaults)',
          ),
          AppCard(
            child: diagnostics.when(
              data: (d) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _KeyValueRow('Device', '${d.manufacturer} ${d.model}'),
                  _KeyValueRow('Android', '${d.androidVersion} (API ${d.apiLevel})'),
                  if (d.colorOsVersion != null)
                    _KeyValueRow('ColorOS / realme UI', d.colorOsVersion!),
                  _KeyValueRow(
                    'Display',
                    '${d.displayWidthPx}×${d.displayHeightPx} @ '
                        '${d.refreshRateHz.toStringAsFixed(0)} Hz',
                  ),
                  _KeyValueRow(
                    'HDR Profiles',
                    d.supportedHdrTypes.isEmpty
                        ? 'None reported'
                        : d.supportedHdrTypes.join(', '),
                  ),
                  _KeyValueRow(
                    'HW Video Decoders',
                    '${d.hardwareVideoDecoders.length} detected',
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppButton(
                    label: 'Open Full Diagnostics & Theme',
                    icon: Icons.tune_rounded,
                    variant: AppButtonVariant.tonal,
                    isExpanded: true,
                    onPressed: () => context.go(AppRoutes.settings),
                  ),
                ],
              ),
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                child: AppLoadingIndicator(label: 'Reading device capabilities…'),
              ),
              error: (error, _) => Text(
                'Native diagnostics unavailable: $error',
                style: textTheme.bodyMedium!.copyWith(color: AppColors.error),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xxs + 2,
      ),
      decoration: BoxDecoration(
        color: surfaces.surfaceHigh,
        borderRadius: const BorderRadius.all(Radius.circular(AppSpacing.radiusPill)),
        border: Border.all(color: surfaces.borderSubtle),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium!.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}

class _KeyValueRow extends StatelessWidget {
  const _KeyValueRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(label, style: textTheme.bodySmall),
          ),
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
