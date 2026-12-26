import 'package:flutter/material.dart';

/// Premium dark-first and AMOLED black color tokens.
///
/// Designed for comfortable OLED viewing, restrained accent contrast,
/// and subtle surface elevation rather than neon or generic Material defaults.
abstract final class AppColors {
  // Deep charcoal dark theme surfaces
  static const Color darkBackground = Color(0xFF0B0C10);
  static const Color darkSurface = Color(0xFF12141B);
  static const Color darkSurfaceElevated = Color(0xFF181B24);
  static const Color darkSurfaceHigh = Color(0xFF202430);
  static const Color darkBorder = Color(0xFF262B38);
  static const Color darkBorderSubtle = Color(0xFF1C202B);

  // True AMOLED black surfaces (zero-power pixels on OLED panels)
  static const Color amoledBackground = Color(0xFF000000);
  static const Color amoledSurface = Color(0xFF07080B);
  static const Color amoledSurfaceElevated = Color(0xFF0E1016);
  static const Color amoledSurfaceHigh = Color(0xFF151821);
  static const Color amoledBorder = Color(0xFF1D212C);
  static const Color amoledBorderSubtle = Color(0xFF13161E);

  // Elegant cool-indigo + mint-teal accents (restrained saturation)
  static const Color primary = Color(0xFF7C9BFF);
  static const Color primaryMuted = Color(0xFF536DC4);
  static const Color primaryContainer = Color(0xFF1B2440);
  static const Color secondary = Color(0xFF48E5C2);
  static const Color secondaryContainer = Color(0xFF112C29);

  // Typography ink hierarchy
  static const Color textPrimary = Color(0xFFF3F5FA);
  static const Color textSecondary = Color(0xFFA6AFC2);
  static const Color textTertiary = Color(0xFF6F788C);
  static const Color textDisabled = Color(0xFF4A5161);

  // Semantic feedback
  static const Color success = Color(0xFF4ADE80);
  static const Color successContainer = Color(0xFF102A1A);
  static const Color warning = Color(0xFFFBBF24);
  static const Color warningContainer = Color(0xFF2C220B);
  static const Color error = Color(0xFFF87171);
  static const Color errorContainer = Color(0xFF2F1416);
  static const Color info = Color(0xFF60A5FA);
  static const Color infoContainer = Color(0xFF112136);
}
