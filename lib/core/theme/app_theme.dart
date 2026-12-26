import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_spacing.dart';
import 'app_typography.dart';

/// User-selectable visual surface preset (persisted in Drift AppSettings).
enum AppThemePreset {
  dark('dark', 'Dark Charcoal'),
  amoled('amoled', 'AMOLED Black');

  const AppThemePreset(this.storageKey, this.label);

  final String storageKey;
  final String label;

  static AppThemePreset fromStorageKey(String? raw) {
    return switch (raw) {
      'amoled' => AppThemePreset.amoled,
      _ => AppThemePreset.dark,
    };
  }
}

/// Theme extension carrying custom surface and border tokens unavailable on [ColorScheme].
@immutable
class AppSurfacePalette extends ThemeExtension<AppSurfacePalette> {
  const AppSurfacePalette({
    required this.background,
    required this.surface,
    required this.surfaceElevated,
    required this.surfaceHigh,
    required this.border,
    required this.borderSubtle,
  });

  final Color background;
  final Color surface;
  final Color surfaceElevated;
  final Color surfaceHigh;
  final Color border;
  final Color borderSubtle;

  static const AppSurfacePalette dark = AppSurfacePalette(
    background: AppColors.darkBackground,
    surface: AppColors.darkSurface,
    surfaceElevated: AppColors.darkSurfaceElevated,
    surfaceHigh: AppColors.darkSurfaceHigh,
    border: AppColors.darkBorder,
    borderSubtle: AppColors.darkBorderSubtle,
  );

  static const AppSurfacePalette amoled = AppSurfacePalette(
    background: AppColors.amoledBackground,
    surface: AppColors.amoledSurface,
    surfaceElevated: AppColors.amoledSurfaceElevated,
    surfaceHigh: AppColors.amoledSurfaceHigh,
    border: AppColors.amoledBorder,
    borderSubtle: AppColors.amoledBorderSubtle,
  );

  @override
  AppSurfacePalette copyWith({
    Color? background,
    Color? surface,
    Color? surfaceElevated,
    Color? surfaceHigh,
    Color? border,
    Color? borderSubtle,
  }) {
    return AppSurfacePalette(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      surfaceHigh: surfaceHigh ?? this.surfaceHigh,
      border: border ?? this.border,
      borderSubtle: borderSubtle ?? this.borderSubtle,
    );
  }

  @override
  AppSurfacePalette lerp(ThemeExtension<AppSurfacePalette>? other, double t) {
    if (other is! AppSurfacePalette) return this;
    return AppSurfacePalette(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      surfaceHigh: Color.lerp(surfaceHigh, other.surfaceHigh, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderSubtle: Color.lerp(borderSubtle, other.borderSubtle, t)!,
    );
  }
}

abstract final class AppTheme {
  static ThemeData build(AppThemePreset preset) {
    final palette = preset == AppThemePreset.amoled
        ? AppSurfacePalette.amoled
        : AppSurfacePalette.dark;

    final colorScheme = ColorScheme(
      brightness: Brightness.dark,
      primary: AppColors.primary,
      onPrimary: const Color(0xFF0A0F1F),
      primaryContainer: AppColors.primaryContainer,
      onPrimaryContainer: AppColors.textPrimary,
      secondary: AppColors.secondary,
      onSecondary: const Color(0xFF05201B),
      secondaryContainer: AppColors.secondaryContainer,
      onSecondaryContainer: AppColors.textPrimary,
      error: AppColors.error,
      onError: const Color(0xFF2B0B0D),
      errorContainer: AppColors.errorContainer,
      onErrorContainer: AppColors.error,
      surface: palette.surface,
      onSurface: AppColors.textPrimary,
      onSurfaceVariant: AppColors.textSecondary,
      outline: palette.border,
      outlineVariant: palette.borderSubtle,
      surfaceContainerLowest: palette.background,
      surfaceContainerLow: palette.surface,
      surfaceContainer: palette.surfaceElevated,
      surfaceContainerHigh: palette.surfaceHigh,
      surfaceContainerHighest: palette.surfaceHigh,
    );

    final textTheme = AppTypography.buildTextTheme();

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: palette.background,
      textTheme: textTheme,
      extensions: <ThemeExtension<dynamic>>[palette],
      appBarTheme: AppBarTheme(
        backgroundColor: palette.background,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.headlineSmall,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: palette.surface,
        elevation: 0,
        height: 68,
        indicatorColor: AppColors.primaryContainer,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return textTheme.labelSmall!.copyWith(
            color: isSelected ? AppColors.primary : AppColors.textTertiary,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: isSelected ? AppColors.primary : AppColors.textTertiary,
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: palette.surface,
        indicatorColor: AppColors.primaryContainer,
        selectedIconTheme: const IconThemeData(color: AppColors.primary, size: 22),
        unselectedIconTheme: const IconThemeData(color: AppColors.textTertiary, size: 22),
        selectedLabelTextStyle: textTheme.labelSmall!.copyWith(color: AppColors.primary),
        unselectedLabelTextStyle: textTheme.labelSmall!.copyWith(color: AppColors.textTertiary),
      ),
      dividerTheme: DividerThemeData(
        color: palette.borderSubtle,
        thickness: 1,
        space: 1,
      ),
      cardTheme: CardThemeData(
        color: palette.surfaceElevated,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: AppSpacing.borderRadiusLg,
          side: BorderSide(color: palette.borderSubtle),
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        },
      ),
    );
  }
}

extension AppThemeContextX on BuildContext {
  AppSurfacePalette get surfaces =>
      Theme.of(this).extension<AppSurfacePalette>() ?? AppSurfacePalette.dark;
}
