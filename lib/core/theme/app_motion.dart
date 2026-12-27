import 'package:flutter/material.dart';

/// Shared timings and springs. Things you touch answer with a little bounce; whole
/// pages move without overshoot. Everything collapses to an instant change when
/// animations are off, either in Android's accessibility settings or in this app.
abstract final class AppMotion {
  static const Duration fast = Duration(milliseconds: 160);
  static const Duration medium = Duration(milliseconds: 300);
  static const Duration slow = Duration(milliseconds: 420);

  static const Curve standard = Curves.easeOutCubic;

  /// Leaves quickly, lands softly. For pages.
  static const Curve page = Cubic(0.22, 0.9, 0.24, 1);

  /// Slight overshoot. Only for position and scale: overshooting a colour or an
  /// opacity goes out of range.
  static const Curve elastic = Cubic(0.3, 1.25, 0.5, 1);

  /// Settles after one small bounce.
  static final SpringDescription settle =
      SpringDescription.withDampingRatio(mass: 1, stiffness: 340, ratio: 0.7);

  /// Keeps up with a finger without wobbling.
  static final SpringDescription follow =
      SpringDescription.withDampingRatio(mass: 1, stiffness: 900, ratio: 0.95);

  static Duration effective(BuildContext context, Duration duration) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
}

/// Lists stretch past their ends and spring back, as they do across ColorOS.
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) => const BouncingScrollPhysics();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) =>
      child;
}
