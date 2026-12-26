import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_spacing.dart';
import 'app_typography.dart';

/// User-selectable visual surface preset (persisted in Drift `app_settings`).
enum AppThemePreset {
  amoled('amoled', 'AMOLED Black'),
  dark('dark', 'Dark Charcoal'),
  light('light', 'Light');

  const AppThemePreset(this.storageKey, this.label);

  final String storageKey;
  final String label;

  bool get isDark => this != AppThemePreset.light;

  static AppThemePreset fromStorageKey(String? raw) {
    return switch (raw) {
      'dark' => AppThemePreset.dark,
      'light' => AppThemePreset.light,
      _ => AppThemePreset.amoled,
    };
  }
}

/// Real user-selectable accent color applied live across the entire theme.
enum AppAccentColor {
  indigo('indigo', 'Indigo', Color(0xFF7B9CFF), Color(0xFF3355D4), Color(0xFF19233D), Color(0xFFE4EAFF)),
  teal('teal', 'Teal', Color(0xFF45DFBF), Color(0xFF0B8A72), Color(0xFF0F2B27), Color(0xFFD7F3EC)),
  amber('amber', 'Amber', Color(0xFFFBBF24), Color(0xFFB45309), Color(0xFF2B210B), Color(0xFFFEF3C7)),
  rose('rose', 'Rose', Color(0xFFFB7185), Color(0xFFBE123C), Color(0xFF2F141A), Color(0xFFFFE4E6));

  const AppAccentColor(
    this.storageKey,
    this.label,
    this.darkColor,
    this.lightColor,
    this.darkContainer,
    this.lightContainer,
  );

  final String storageKey;
  final String label;
  final Color darkColor;
  final Color lightColor;
  final Color darkContainer;
  final Color lightContainer;

  static AppAccentColor fromStorageKey(String? raw) {
    return AppAccentColor.values.firstWhere(
      (e) => e.storageKey == raw,
      orElse: () => AppAccentColor.indigo,
    );
  }
}

/// Complete surface, border, ink, and accent palette shared by all components.
@immutable
class AppSurfacePalette extends ThemeExtension<AppSurfacePalette> {
  const AppSurfacePalette({
    required this.background,
    required this.surface,
    required this.surfaceElevated,
    required this.surfaceHigh,
    required this.border,
    required this.borderSubtle,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.textDisabled,
    required this.accent,
    required this.onAccent,
    required this.accentContainer,
    required this.secondary,
    required this.secondaryContainer,
    required this.success,
    required this.successContainer,
    required this.warning,
    required this.warningContainer,
    required this.error,
    required this.errorContainer,
    required this.info,
    required this.infoContainer,
  });

  final Color background;
  final Color surface;
  final Color surfaceElevated;
  final Color surfaceHigh;
  final Color border;
  final Color borderSubtle;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color textDisabled;
  final Color accent;
  final Color onAccent;
  final Color accentContainer;
  final Color secondary;
  final Color secondaryContainer;
  final Color success;
  final Color successContainer;
  final Color warning;
  final Color warningContainer;
  final Color error;
  final Color errorContainer;
  final Color info;
  final Color infoContainer;

  static const AppSurfacePalette amoled = AppSurfacePalette(
    background: AppColors.amoledBackground,
    surface: AppColors.amoledSurface,
    surfaceElevated: AppColors.amoledSurfaceElevated,
    surfaceHigh: AppColors.amoledSurfaceHigh,
    border: AppColors.amoledBorder,
    borderSubtle: AppColors.amoledBorderSubtle,
    textPrimary: AppColors.textPrimary,
    textSecondary: AppColors.textSecondary,
    textTertiary: AppColors.textTertiary,
    textDisabled: AppColors.textDisabled,
    accent: AppColors.primary,
    onAccent: Color(0xFF0A0F1F),
    accentContainer: AppColors.primaryContainer,
    secondary: AppColors.secondary,
    secondaryContainer: AppColors.secondaryContainer,
    success: AppColors.success,
    successContainer: AppColors.successContainer,
    warning: AppColors.warning,
    warningContainer: AppColors.warningContainer,
    error: AppColors.error,
    errorContainer: AppColors.errorContainer,
    info: AppColors.info,
    infoContainer: AppColors.infoContainer,
  );

  static const AppSurfacePalette dark = AppSurfacePalette(
    background: AppColors.darkBackground,
    surface: AppColors.darkSurface,
    surfaceElevated: AppColors.darkSurfaceElevated,
    surfaceHigh: AppColors.darkSurfaceHigh,
    border: AppColors.darkBorder,
    borderSubtle: AppColors.darkBorderSubtle,
    textPrimary: AppColors.textPrimary,
    textSecondary: AppColors.textSecondary,
    textTertiary: AppColors.textTertiary,
    textDisabled: AppColors.textDisabled,
    accent: AppColors.primary,
    onAccent: Color(0xFF0A0F1F),
    accentContainer: AppColors.primaryContainer,
    secondary: AppColors.secondary,
    secondaryContainer: AppColors.secondaryContainer,
    success: AppColors.success,
    successContainer: AppColors.successContainer,
    warning: AppColors.warning,
    warningContainer: AppColors.warningContainer,
    error: AppColors.error,
    errorContainer: AppColors.errorContainer,
    info: AppColors.info,
    infoContainer: AppColors.infoContainer,
  );

  static const AppSurfacePalette light = AppSurfacePalette(
    background: AppColors.lightBackground,
    surface: AppColors.lightSurface,
    surfaceElevated: AppColors.lightSurfaceElevated,
    surfaceHigh: AppColors.lightSurfaceHigh,
    border: AppColors.lightBorder,
    borderSubtle: AppColors.lightBorderSubtle,
    textPrimary: AppColors.lightTextPrimary,
    textSecondary: AppColors.lightTextSecondary,
    textTertiary: AppColors.lightTextTertiary,
    textDisabled: AppColors.lightTextDisabled,
    accent: AppColors.lightPrimary,
    onAccent: Color(0xFFFFFFFF),
    accentContainer: AppColors.lightPrimaryContainer,
    secondary: AppColors.lightSecondary,
    secondaryContainer: AppColors.lightSecondaryContainer,
    success: AppColors.lightSuccess,
    successContainer: AppColors.lightSuccessContainer,
    warning: AppColors.lightWarning,
    warningContainer: AppColors.lightWarningContainer,
    error: AppColors.lightError,
    errorContainer: AppColors.lightErrorContainer,
    info: AppColors.lightInfo,
    infoContainer: AppColors.lightInfoContainer,
  );

  @override
  AppSurfacePalette copyWith({
    Color? background,
    Color? surface,
    Color? surfaceElevated,
    Color? surfaceHigh,
    Color? border,
    Color? borderSubtle,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? textDisabled,
    Color? accent,
    Color? onAccent,
    Color? accentContainer,
    Color? secondary,
    Color? secondaryContainer,
    Color? success,
    Color? successContainer,
    Color? warning,
    Color? warningContainer,
    Color? error,
    Color? errorContainer,
    Color? info,
    Color? infoContainer,
  }) {
    return AppSurfacePalette(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      surfaceHigh: surfaceHigh ?? this.surfaceHigh,
      border: border ?? this.border,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      textDisabled: textDisabled ?? this.textDisabled,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      accentContainer: accentContainer ?? this.accentContainer,
      secondary: secondary ?? this.secondary,
      secondaryContainer: secondaryContainer ?? this.secondaryContainer,
      success: success ?? this.success,
      successContainer: successContainer ?? this.successContainer,
      warning: warning ?? this.warning,
      warningContainer: warningContainer ?? this.warningContainer,
      error: error ?? this.error,
      errorContainer: errorContainer ?? this.errorContainer,
      info: info ?? this.info,
      infoContainer: infoContainer ?? this.infoContainer,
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
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textTertiary: Color.lerp(textTertiary, other.textTertiary, t)!,
      textDisabled: Color.lerp(textDisabled, other.textDisabled, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      accentContainer: Color.lerp(accentContainer, other.accentContainer, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      secondaryContainer: Color.lerp(secondaryContainer, other.secondaryContainer, t)!,
      success: Color.lerp(success, other.success, t)!,
      successContainer: Color.lerp(successContainer, other.successContainer, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningContainer: Color.lerp(warningContainer, other.warningContainer, t)!,
      error: Color.lerp(error, other.error, t)!,
      errorContainer: Color.lerp(errorContainer, other.errorContainer, t)!,
      info: Color.lerp(info, other.info, t)!,
      infoContainer: Color.lerp(infoContainer, other.infoContainer, t)!,
    );
  }
}

abstract final class AppTheme {
  static ThemeData build(
    AppThemePreset preset, {
    AppAccentColor accent = AppAccentColor.indigo,
  }) {
    final basePalette = switch (preset) {
      AppThemePreset.amoled => AppSurfacePalette.amoled,
      AppThemePreset.dark => AppSurfacePalette.dark,
      AppThemePreset.light => AppSurfacePalette.light,
    };
    final palette = basePalette.copyWith(
      accent: preset.isDark ? accent.darkColor : accent.lightColor,
      accentContainer: preset.isDark ? accent.darkContainer : accent.lightContainer,
      onAccent: preset.isDark ? const Color(0xFF0A0F1F) : Colors.white,
    );
    final brightness = preset.isDark ? Brightness.dark : Brightness.light;

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: palette.accent,
      onPrimary: palette.onAccent,
      primaryContainer: palette.accentContainer,
      onPrimaryContainer: palette.textPrimary,
      secondary: palette.secondary,
      onSecondary: preset.isDark ? const Color(0xFF041D18) : Colors.white,
      secondaryContainer: palette.secondaryContainer,
      onSecondaryContainer: palette.textPrimary,
      error: palette.error,
      onError: preset.isDark ? const Color(0xFF2B0B0D) : Colors.white,
      errorContainer: palette.errorContainer,
      onErrorContainer: palette.error,
      surface: palette.surface,
      onSurface: palette.textPrimary,
      onSurfaceVariant: palette.textSecondary,
      outline: palette.border,
      outlineVariant: palette.borderSubtle,
      surfaceContainerLowest: palette.background,
      surfaceContainerLow: palette.surface,
      surfaceContainer: palette.surfaceElevated,
      surfaceContainerHigh: palette.surfaceHigh,
      surfaceContainerHighest: palette.surfaceHigh,
    );

    final textTheme = AppTypography.buildTextTheme(
      primaryInk: palette.textPrimary,
      secondaryInk: palette.textSecondary,
      tertiaryInk: palette.textTertiary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: palette.background,
      textTheme: textTheme,
      extensions: <ThemeExtension<dynamic>>[palette],
      appBarTheme: AppBarTheme(
        backgroundColor: palette.background,
        foregroundColor: palette.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.headlineSmall,
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: palette.surface,
        indicatorColor: palette.accentContainer,
        selectedIconTheme: IconThemeData(color: palette.accent, size: 22),
        unselectedIconTheme: IconThemeData(color: palette.textTertiary, size: 22),
        selectedLabelTextStyle: textTheme.labelSmall!.copyWith(color: palette.accent),
        unselectedLabelTextStyle: textTheme.labelSmall!.copyWith(color: palette.textTertiary),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusXl)),
        ),
        showDragHandle: true,
        dragHandleColor: palette.border,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: AppSpacing.borderRadiusLg,
          side: BorderSide(color: palette.borderSubtle),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return palette.onAccent;
          return palette.textSecondary;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return palette.accent;
          return palette.surfaceHigh;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.transparent;
          return palette.border;
        }),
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
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: palette.surfaceHigh,
        contentTextStyle: textTheme.bodyMedium!.copyWith(color: palette.textPrimary),
        shape: RoundedRectangleBorder(
          borderRadius: AppSpacing.borderRadiusMd,
          side: BorderSide(color: palette.border),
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
      Theme.of(this).extension<AppSurfacePalette>() ?? AppSurfacePalette.amoled;
}
