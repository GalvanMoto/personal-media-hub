import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_motion.dart';

/// A page slides in over the one before it, which drifts aside and dims. During
/// Android's back gesture the page follows the finger.
class AppPageTransitionsBuilder extends PageTransitionsBuilder {
  const AppPageTransitionsBuilder();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 440);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 340);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) =>
      _SlidingPage(
        route: route,
        animation: animation,
        secondaryAnimation: secondaryAnimation,
        child: child,
      );
}

class _SlidingPage extends StatefulWidget {
  const _SlidingPage({
    required this.route,
    required this.animation,
    required this.secondaryAnimation,
    required this.child,
  });

  final PageRoute<dynamic> route;
  final Animation<double> animation;
  final Animation<double> secondaryAnimation;
  final Widget child;

  @override
  State<_SlidingPage> createState() => _SlidingPageState();
}

class _SlidingPageState extends State<_SlidingPage> with WidgetsBindingObserver {
  static const double _cornerRadius = 32;

  /// How far a full back swipe drags the page before it is let go.
  static const double _gestureTravel = 0.4;

  late CurvedAnimation _enter = _curve(widget.animation);
  late CurvedAnimation _covered = _curve(widget.secondaryAnimation);

  static CurvedAnimation _curve(Animation<double> parent) => CurvedAnimation(
        parent: parent,
        curve: AppMotion.page,
        reverseCurve: AppMotion.page.flipped,
      );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(_SlidingPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation) {
      _enter.dispose();
      _enter = _curve(widget.animation);
    }
    if (oldWidget.secondaryAnimation != widget.secondaryAnimation) {
      _covered.dispose();
      _covered = _curve(widget.secondaryAnimation);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _enter.dispose();
    _covered.dispose();
    super.dispose();
  }

  double _remaining(PredictiveBackEvent event) => 1 - event.progress * _gestureTravel;

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) {
    final route = widget.route;
    if (backEvent.isButtonEvent || !route.isCurrent || !route.popGestureEnabled) return false;
    route.handleStartBackGesture(progress: _remaining(backEvent));
    return true;
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) =>
      widget.route.handleUpdateBackGestureProgress(progress: _remaining(backEvent));

  @override
  void handleCommitBackGesture() => widget.route.handleCommitBackGesture();

  @override
  void handleCancelBackGesture() => widget.route.handleCancelBackGesture();

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final towardsStart = Directionality.of(context) == TextDirection.ltr ? 1.0 : -1.0;
    return AnimatedBuilder(
      animation: Listenable.merge([widget.animation, widget.secondaryAnimation]),
      child: widget.child,
      builder: (context, child) {
        // A finger is followed exactly; otherwise the curve shapes the movement.
        final following = widget.route.popGestureInProgress;
        final shown = still ? 1.0 : (following ? widget.animation.value : _enter.value);
        final covered =
            still ? 0.0 : (following ? widget.secondaryAnimation.value : _covered.value);
        final away = (1 - shown).clamp(0.0, 1.0);
        final radius = _cornerRadius * (away * 8).clamp(0.0, 1.0);
        return FractionalTranslation(
          translation: Offset((away - covered * 0.22) * towardsStart, 0),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            clipBehavior: radius == 0 ? Clip.none : Clip.antiAlias,
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.4 * covered.clamp(0.0, 1.0)),
              ),
              child: child,
            ),
          ),
        );
      },
    );
  }
}
