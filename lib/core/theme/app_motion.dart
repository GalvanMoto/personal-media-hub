import 'package:flutter/widgets.dart';

/// Shared animation timings tuned for smooth 60/120 Hz playback without waste.
/// Respects both OS reduced-motion accessibility and the in-app Animations toggle.
abstract final class AppMotion {
  static const Duration fast = Duration(milliseconds: 140);
  static const Duration medium = Duration(milliseconds: 220);
  static const Duration slow = Duration(milliseconds: 320);

  static const Curve standard = Curves.easeOutCubic;
  static const Curve emphasized = Curves.easeInOutCubicEmphasized;

  static Duration effective(
    BuildContext context,
    Duration duration, {
    bool animationsEnabled = true,
  }) {
    if (!animationsEnabled || MediaQuery.disableAnimationsOf(context)) {
      return Duration.zero;
    }
    return duration;
  }
}
