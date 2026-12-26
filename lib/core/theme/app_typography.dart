import 'package:flutter/material.dart';

/// Type scale for ColorOS-style pages: one large page title, then calm, readable rows.
abstract final class AppTypography {
  /// Android's generic family. On ColorOS this resolves to OPPO's own system
  /// typeface; on other phones it is whatever the maker ships.
  static const String fontFamily = 'sans-serif';
  static const List<String> fontFamilyFallback = <String>['Roboto'];

  static TextTheme buildTextTheme({
    required Color primaryInk,
    required Color secondaryInk,
    required Color tertiaryInk,
  }) {
    TextStyle style(double size, FontWeight weight, double height, Color color) => TextStyle(
          fontFamily: fontFamily,
          fontFamilyFallback: fontFamilyFallback,
          fontSize: size,
          fontWeight: weight,
          height: height,
          letterSpacing: 0,
          color: color,
        );

    return TextTheme(
      displaySmall: style(32, FontWeight.w600, 1.2, primaryInk),
      headlineMedium: style(26, FontWeight.w600, 1.22, primaryInk),
      headlineSmall: style(22, FontWeight.w600, 1.25, primaryInk),
      titleLarge: style(18, FontWeight.w600, 1.3, primaryInk),
      titleMedium: style(16, FontWeight.w500, 1.35, primaryInk),
      titleSmall: style(14, FontWeight.w500, 1.35, primaryInk),
      bodyLarge: style(16, FontWeight.w400, 1.4, primaryInk),
      bodyMedium: style(14, FontWeight.w400, 1.45, secondaryInk),
      bodySmall: style(13, FontWeight.w400, 1.4, tertiaryInk),
      labelLarge: style(15, FontWeight.w600, 1.2, primaryInk),
      labelMedium: style(13, FontWeight.w500, 1.2, secondaryInk),
      labelSmall: style(11.5, FontWeight.w500, 1.2, tertiaryInk),
    );
  }
}
