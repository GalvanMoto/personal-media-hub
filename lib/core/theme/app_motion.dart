import 'package:flutter/widgets.dart';

/// Shared timings. Controls answer a touch with a little elasticity; pages move
/// without overshoot. Durations collapse to zero when animations are off, either
/// in Android's accessibility settings or in this app.
abstract final class AppMotion {
  static const Duration fast = Duration(milliseconds: 160);
  static const Duration medium = Duration(milliseconds: 300);
  static const Duration slow = Duration(milliseconds: 420);

  static const Curve standard = Curves.easeOutCubic;

  /// Slight overshoot. Only for position and scale: overshooting a colour or an
  /// opacity goes out of range.
  static const Curve elastic = Cubic(0.3, 1.25, 0.5, 1);

  static Duration effective(BuildContext context, Duration duration) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
}
