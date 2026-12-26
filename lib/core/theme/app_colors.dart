import 'package:flutter/material.dart';

/// Original visual palette for Personal Media Hub.
///
/// Offers three cohesive themes:
/// - **AMOLED Black** (default): true `#000000` canvas, razor-thin borders, zero glow bloat.
/// - **Dark Charcoal**: deep slate layered surfaces for low-contrast ambient viewing.
/// - **Light**: crisp daylight alabaster canvas with deep indigo accent contrast.
abstract final class AppColors {
  // Deep charcoal dark theme surfaces
  static const Color darkBackground = Color(0xFF0B0D12);
  static const Color darkSurface = Color(0xFF12151D);
  static const Color darkSurfaceElevated = Color(0xFF181C26);
  static const Color darkSurfaceHigh = Color(0xFF212633);
  static const Color darkBorder = Color(0xFF2A3040);
  static const Color darkBorderSubtle = Color(0xFF1D222E);

  // True AMOLED black surfaces (zero-power pixels on OLED panels)
  static const Color amoledBackground = Color(0xFF000000);
  static const Color amoledSurface = Color(0xFF08090C);
  static const Color amoledSurfaceElevated = Color(0xFF101218);
  static const Color amoledSurfaceHigh = Color(0xFF171B24);
  static const Color amoledBorder = Color(0xFF222733);
  static const Color amoledBorderSubtle = Color(0xFF141821);

  // Clean light theme surfaces
  static const Color lightBackground = Color(0xFFF5F6FA);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceElevated = Color(0xFFFFFFFF);
  static const Color lightSurfaceHigh = Color(0xFFECEFF6);
  static const Color lightBorder = Color(0xFFD7DCE8);
  static const Color lightBorderSubtle = Color(0xFFE6EAF2);

  // Dark / AMOLED accents (restrained cool periwinkle + crisp mint-teal)
  static const Color primary = Color(0xFF7B9CFF);
  static const Color primaryMuted = Color(0xFF5672CC);
  static const Color primaryContainer = Color(0xFF19233D);
  static const Color secondary = Color(0xFF45DFBF);
  static const Color secondaryContainer = Color(0xFF0F2B27);

  // Light accents (strong WCAG AA contrast on white/off-white)
  static const Color lightPrimary = Color(0xFF3355D4);
  static const Color lightPrimaryMuted = Color(0xFF2742AA);
  static const Color lightPrimaryContainer = Color(0xFFE4EAFF);
  static const Color lightSecondary = Color(0xFF0B8A72);
  static const Color lightSecondaryContainer = Color(0xFFD7F3EC);

  // Dark / AMOLED ink hierarchy
  static const Color textPrimary = Color(0xFFF2F4FA);
  static const Color textSecondary = Color(0xFFA4AEC2);
  static const Color textTertiary = Color(0xFF6F7A91);
  static const Color textDisabled = Color(0xFF4B5364);

  // Light ink hierarchy
  static const Color lightTextPrimary = Color(0xFF10141E);
  static const Color lightTextSecondary = Color(0xFF4A5368);
  static const Color lightTextTertiary = Color(0xFF6F788C);
  static const Color lightTextDisabled = Color(0xFFA1A9B8);

  // Semantic feedback (dark / AMOLED)
  static const Color success = Color(0xFF4ADE80);
  static const Color successContainer = Color(0xFF0F291A);
  static const Color warning = Color(0xFFFBBF24);
  static const Color warningContainer = Color(0xFF2B210B);
  static const Color error = Color(0xFFF87171);
  static const Color errorContainer = Color(0xFF2E1416);
  static const Color info = Color(0xFF60A5FA);
  static const Color infoContainer = Color(0xFF102136);

  // Semantic feedback (light)
  static const Color lightSuccess = Color(0xFF15803D);
  static const Color lightSuccessContainer = Color(0xFFDCFCE7);
  static const Color lightWarning = Color(0xFFB45309);
  static const Color lightWarningContainer = Color(0xFFFEF3C7);
  static const Color lightError = Color(0xFFB91C1C);
  static const Color lightErrorContainer = Color(0xFFFEE2E2);
  static const Color lightInfo = Color(0xFF1D4ED8);
  static const Color lightInfoContainer = Color(0xFFDBEAFE);
}
