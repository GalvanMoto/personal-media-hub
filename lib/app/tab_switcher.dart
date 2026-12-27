import 'package:flutter/material.dart';

import '../core/theme/app_motion.dart';

/// Keeps every tab alive and fades between them. The old tab is nearly gone before the
/// new one drifts in from the side its button is on, so two pages never read at once.
class TabSwitcher extends StatefulWidget {
  const TabSwitcher({required this.index, required this.children, super.key});

  final int index;
  final List<Widget> children;

  @override
  State<TabSwitcher> createState() => _TabSwitcherState();
}

class _TabSwitcherState extends State<TabSwitcher> with SingleTickerProviderStateMixin {
  static const double _drift = 28;

  late final AnimationController _controller =
      AnimationController(vsync: this, duration: AppMotion.medium, value: 1);
  late final CurvedAnimation _arrive =
      CurvedAnimation(parent: _controller, curve: const Interval(0.22, 1, curve: Curves.easeOutCubic));
  late final CurvedAnimation _leave =
      CurvedAnimation(parent: _controller, curve: const Interval(0, 0.3));
  late int _previous = widget.index;

  @override
  void didUpdateWidget(TabSwitcher oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index == widget.index) return;
    _previous = oldWidget.index;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _arrive.dispose();
    _leave.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final running = _controller.isAnimating;
          final side = widget.index >= _previous ? 1.0 : -1.0;
          return Stack(
            fit: StackFit.expand,
            children: [
              for (var i = 0; i < widget.children.length; i++)
                _tab(
                  i,
                  active: i == widget.index,
                  leaving: running && i == _previous && i != widget.index,
                  side: side,
                ),
            ],
          );
        },
      );

  // The same widgets in every state, so a tab never loses its place.
  Widget _tab(int i, {required bool active, required bool leaving, required double side}) {
    final arrived = _arrive.value;
    return Offstage(
      offstage: !active && !leaving,
      child: TickerMode(
        enabled: active,
        child: IgnorePointer(
          ignoring: !active,
          child: Opacity(
            opacity: (active ? arrived : 1 - _leave.value).clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(active ? side * _drift * (1 - arrived) : 0, 0),
              child: widget.children[i],
            ),
          ),
        ),
      ),
    );
  }
}
