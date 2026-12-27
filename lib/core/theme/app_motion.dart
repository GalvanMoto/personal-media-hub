import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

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

  static Duration effective(BuildContext context, Duration duration) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
}

/// A spring whose end can be moved while it runs. Starting a new simulation for every
/// touch update would never get going, because each one begins at time zero.
class FollowSimulation extends Simulation {
  FollowSimulation({required double position, required double velocity, required this.target})
      : _position = position,
        _velocity = velocity;

  static const double _stiffness = 900;
  static const double _damping = 57;
  static const double _step = 1 / 240;

  double target;
  double _position;
  double _velocity;
  double _time = 0;

  void _advance(double time) {
    while (_time < time) {
      final dt = math.min(_step, time - _time);
      _velocity += ((target - _position) * _stiffness - _velocity * _damping) * dt;
      _position += _velocity * dt;
      _time += dt;
    }
  }

  @override
  double x(double time) {
    _advance(time);
    return _position;
  }

  @override
  double dx(double time) {
    _advance(time);
    return _velocity;
  }

  /// Runs until it is replaced, which happens when the finger lifts.
  @override
  bool isDone(double time) => false;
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
