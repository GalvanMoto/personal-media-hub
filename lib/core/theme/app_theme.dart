import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_page_transitions.dart';
import 'app_spacing.dart';
import 'app_typography.dart';

/// User-selectable surface preset (persisted in Drift `app_settings`).
enum AppThemePreset {
  /// Follows the phone: true black at night, light by day.
  system('system', 'Match phone'),
  amoled('amoled', 'Black'),
  dark('dark', 'Dark grey'),
  light('light', 'Light');

  const AppThemePreset(this.storageKey, this.label);

  final String storageKey;
  final String label;

  /// The concrete surface set to draw for the phone's current brightness.
  AppThemePreset resolve(Brightness platformBrightness) {
    if (this != AppThemePreset.system) return this;
    return platformBrightness == Brightness.dark ? AppThemePreset.amoled : AppThemePreset.light;
  }

  static AppThemePreset fromStorageKey(String? raw) {
    return AppThemePreset.values.firstWhere(
      (e) => e.storageKey == raw,
      orElse: () => AppThemePreset.system,
    );
  }
}

/// Accent tones Android derives from the wallpaper (Android 12 and later).
@immutable
class SystemPalette {
  const SystemPalette({
    required this.darkAccent,
    required this.onDarkAccent,
    required this.darkContainer,
    required this.lightAccent,
    required this.lightContainer,
  });

  final Color darkAccent;
  final Color onDarkAccent;
  final Color darkContainer;
  final Color lightAccent;
  final Color lightContainer;

  @override
  bool operator ==(Object other) =>
      other is SystemPalette &&
      other.darkAccent == darkAccent &&
      other.onDarkAccent == onDarkAccent &&
      other.darkContainer == darkContainer &&
      other.lightAccent == lightAccent &&
      other.lightContainer == lightContainer;

  @override
  int get hashCode =>
      Object.hash(darkAccent, onDarkAccent, darkContainer, lightAccent, lightContainer);
}

/// Accent applied live across the theme.
enum AppAccentColor {
  /// Uses [SystemPalette] when the phone provides one; these blues are the fallback.
  phone('phone', 'Wallpaper', Color(0xFF8DB8FF), Color(0xFF1F62D6), Color(0xFF17294A), Color(0xFFDFEAFF)),
  indigo('indigo', 'Indigo', Color(0xFF7B9CFF), Color(0xFF3355D4), Color(0xFF19233D), Color(0xFFE4EAFF)),
  teal('teal', 'Teal', Color(0xFF45DFBF), Color(0xFF0B7A65), Color(0xFF0F2B27), Color(0xFFD7F3EC)),
  amber('amber', 'Amber', Color(0xFFFBBF24), Color(0xFFA64B07), Color(0xFF2B210B), Color(0xFFFEF3C7)),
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
      orElse: () => AppAccentColor.phone,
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

  /// Behind selected rows and cards. A light wash of the accent, because the phone's own
  /// container colours can be strong enough to look like an error.
  Color get selectedTint => accent.withValues(alpha: 0.16);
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

  /// One hue per kind of media, used the same way on every screen.
  Color get video => info;
  Color get music => secondary;
  Color get photo => success;
  Color get folder => warning;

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
    accent: Color(0xFF8DB8FF),
    onAccent: Color(0xFF0A0F1F),
    accentContainer: Color(0xFF17294A),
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
    accent: Color(0xFF8DB8FF),
    onAccent: Color(0xFF0A0F1F),
    accentContainer: Color(0xFF17294A),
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
    accent: Color(0xFF1F62D6),
    onAccent: Color(0xFFFFFFFF),
    accentContainer: Color(0xFFDFEAFF),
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
    AppAccentColor accent = AppAccentColor.phone,
    SystemPalette? systemPalette,
    Brightness platformBrightness = Brightness.dark,
  }) {
    final resolved = preset.resolve(platformBrightness);
    final isDark = resolved != AppThemePreset.light;
    final base = switch (resolved) {
      AppThemePreset.system || AppThemePreset.amoled => AppSurfacePalette.amoled,
      AppThemePreset.dark => AppSurfacePalette.dark,
      AppThemePreset.light => AppSurfacePalette.light,
    };
    final wallpaper = accent == AppAccentColor.phone ? systemPalette : null;
    final palette = isDark
        ? base.copyWith(
            accent: wallpaper?.darkAccent ?? accent.darkColor,
            accentContainer: wallpaper?.darkContainer ?? accent.darkContainer,
            onAccent: wallpaper?.onDarkAccent ?? const Color(0xFF0A0F1F),
          )
        : base.copyWith(
            accent: wallpaper?.lightAccent ?? accent.lightColor,
            accentContainer: wallpaper?.lightContainer ?? accent.lightContainer,
            onAccent: Colors.white,
          );
    final brightness = isDark ? Brightness.dark : Brightness.light;

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: palette.accent,
      onPrimary: palette.onAccent,
      primaryContainer: palette.accentContainer,
      onPrimaryContainer: palette.textPrimary,
      secondary: palette.secondary,
      onSecondary: isDark ? const Color(0xFF17102E) : Colors.white,
      secondaryContainer: palette.secondaryContainer,
      onSecondaryContainer: palette.textPrimary,
      error: palette.error,
      onError: isDark ? const Color(0xFF2B0B0D) : Colors.white,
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
      fontFamily: AppTypography.fontFamily,
      fontFamilyFallback: AppTypography.fontFamilyFallback,
      scaffoldBackgroundColor: palette.background,
      textTheme: textTheme,
      extensions: <ThemeExtension<dynamic>>[palette],
      appBarTheme: AppBarTheme(
        backgroundColor: palette.background,
        foregroundColor: palette.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium,
        shape: const RoundedRectangleBorder(borderRadius: AppSpacing.borderRadiusSheet),
      ),
      inputDecorationTheme: InputDecorationTheme(
        hintStyle: textTheme.bodyLarge!.copyWith(color: palette.textTertiary),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(textStyle: textTheme.labelLarge),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: palette.accent,
          textStyle: textTheme.labelLarge,
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: palette.accent,
        linearTrackColor: palette.surfaceHigh,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return palette.onAccent;
          return isDark ? palette.textSecondary : Colors.white;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return palette.accent;
          return isDark ? palette.surfaceHigh : palette.border;
        }),
        trackOutlineColor: const WidgetStatePropertyAll<Color>(Colors.transparent),
      ),
      dividerTheme: DividerThemeData(
        color: palette.borderSubtle,
        thickness: 0.7,
        space: 0.7,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: palette.surfaceHigh,
        contentTextStyle: textTheme.bodyMedium!.copyWith(color: palette.textPrimary),
        shape: const RoundedRectangleBorder(borderRadius: AppSpacing.borderRadiusLg),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: AppPageTransitionsBuilder(),
        },
      ),
    );
  }
}

extension AppThemeContextX on BuildContext {
  AppSurfacePalette get surfaces =>
      Theme.of(this).extension<AppSurfacePalette>() ?? AppSurfacePalette.amoled;
}
