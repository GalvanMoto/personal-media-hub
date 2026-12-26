import 'package:flutter/widgets.dart';

/// Spacing, radii, touch targets and breakpoints.
abstract final class AppSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 48;

  static const double minTouchTarget = 48;
  static const double navBarHeight = 64;

  static const EdgeInsets cardPadding = EdgeInsets.all(md);

  // Radii step down with size, so a thumbnail inside a card inside the phone's
  // very round display corners always looks nested.
  static const double radiusXs = 6;
  static const double radiusSm = 10;
  static const double radiusMd = 14;
  static const double radiusLg = 22;
  static const double radiusSheet = 30;
  static const double radiusPill = 999;

  static const BorderRadius borderRadiusXs = BorderRadius.all(Radius.circular(radiusXs));
  static const BorderRadius borderRadiusSm = BorderRadius.all(Radius.circular(radiusSm));
  static const BorderRadius borderRadiusMd = BorderRadius.all(Radius.circular(radiusMd));
  static const BorderRadius borderRadiusLg = BorderRadius.all(Radius.circular(radiusLg));
  static const BorderRadius borderRadiusSheet = BorderRadius.all(Radius.circular(radiusSheet));
  static const BorderRadius borderRadiusPill = BorderRadius.all(Radius.circular(radiusPill));

  /// Navigation moves from the bottom to the side (landscape phones, tablets).
  static const double railBreakpoint = 720;

  /// Side navigation gains room for labels beside the icons.
  static const double sidebarBreakpoint = 1200;

  /// Content wide enough for two columns of cards.
  static const double twoColumnBreakpoint = 760;

  /// Comfortable width for rows of text.
  static const double readableWidth = 720;
}
