import 'package:flutter/material.dart';

/// Base palette. Surfaces are neutral (no blue tint) so the accent, which can come
/// from the phone's wallpaper, is the only colour that sets the mood.
abstract final class AppColors {
  // Dark grey
  static const Color darkBackground = Color(0xFF141414);
  static const Color darkSurface = Color(0xFF1A1A1A);
  static const Color darkSurfaceElevated = Color(0xFF242424);
  static const Color darkSurfaceHigh = Color(0xFF323232);
  static const Color darkBorder = Color(0xFF474747);
  static const Color darkBorderSubtle = Color(0xFF333333);

  // True black, with cards lifted clearly off the canvas
  static const Color amoledBackground = Color(0xFF000000);
  static const Color amoledSurface = Color(0xFF101010);
  static const Color amoledSurfaceElevated = Color(0xFF1B1B1B);
  static const Color amoledSurfaceHigh = Color(0xFF2A2A2A);
  static const Color amoledBorder = Color(0xFF404040);
  static const Color amoledBorderSubtle = Color(0xFF2B2B2B);

  // Light: grey canvas, white cards
  static const Color lightBackground = Color(0xFFF2F2F2);
  static const Color lightSurface = Color(0xFFFAFAFA);
  static const Color lightSurfaceElevated = Color(0xFFFFFFFF);
  static const Color lightSurfaceHigh = Color(0xFFE8E8E8);
  static const Color lightBorder = Color(0xFFCFCFCF);
  static const Color lightBorderSubtle = Color(0xFFE6E6E6);

  // Ink on dark
  static const Color textPrimary = Color(0xFFF2F2F2);
  static const Color textSecondary = Color(0xFFB0B0B0);
  static const Color textTertiary = Color(0xFF8C8C8C);
  static const Color textDisabled = Color(0xFF5C5C5C);

  // Ink on light
  static const Color lightTextPrimary = Color(0xFF141414);
  static const Color lightTextSecondary = Color(0xFF555555);
  static const Color lightTextTertiary = Color(0xFF6B6B6B);
  static const Color lightTextDisabled = Color(0xFFA6A6A6);

  // Media hues and feedback on dark. Video uses info, music secondary,
  // photos success, folders warning.
  static const Color secondary = Color(0xFFA993FF);
  static const Color secondaryContainer = Color(0xFF2A2442);
  static const Color success = Color(0xFF4CCB84);
  static const Color successContainer = Color(0xFF17301F);
  static const Color warning = Color(0xFFFFB84D);
  static const Color warningContainer = Color(0xFF362810);
  static const Color error = Color(0xFFFF7A6E);
  static const Color errorContainer = Color(0xFF3B1916);
  static const Color info = Color(0xFF6AA6FF);
  static const Color infoContainer = Color(0xFF172943);

  // Media hues and feedback on light
  static const Color lightSecondary = Color(0xFF6A4BD8);
  static const Color lightSecondaryContainer = Color(0xFFECE6FF);
  static const Color lightSuccess = Color(0xFF14804A);
  static const Color lightSuccessContainer = Color(0xFFDCF5E6);
  static const Color lightWarning = Color(0xFFA85B00);
  static const Color lightWarningContainer = Color(0xFFFFEFD6);
  static const Color lightError = Color(0xFFC62B20);
  static const Color lightErrorContainer = Color(0xFFFFE3E0);
  static const Color lightInfo = Color(0xFF1F62D6);
  static const Color lightInfoContainer = Color(0xFFDFEAFF);
}
