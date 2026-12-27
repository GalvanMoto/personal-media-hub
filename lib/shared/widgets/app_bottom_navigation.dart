import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';
import 'glass.dart';
import 'media_hub_logo.dart';

class AppNavItem {
  const AppNavItem({required this.label, required this.icon, required this.selectedIcon});

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// Floating glass pill of icons with a round search button beside it. Content runs
/// beneath. Screen readers still get the names.
class AppBottomNavigation extends StatelessWidget {
  const AppBottomNavigation({
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    required this.onSearch,
    this.haptics = false,
    super.key,
  });

  final List<AppNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final VoidCallback onSearch;

  /// Ticks as a finger slides from tab to tab.
  final bool haptics;

  /// Whether search sits in the navigation at this screen size. Pages show their own
  /// search button when it does not: a narrow phone needs the room for the tabs.
  static bool showsSearch(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return width >= 400 && width < AppSpacing.railBreakpoint;
  }

  @override
  Widget build(BuildContext context) {
    final background = context.surfaces.background;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [background.withValues(alpha: 0), background.withValues(alpha: 0.8)],
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.xs,
            AppSpacing.md,
            math.max(bottomInset, AppSpacing.sm) + AppSpacing.xxs,
          ),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: SizedBox(
                height: AppSpacing.navBarHeight,
                child: Row(
                  children: [
                    Expanded(
                      child: _TabStrip(
                        axis: Axis.horizontal,
                        items: items,
                        selectedIndex: selectedIndex,
                        onSelected: onSelected,
                        haptics: haptics,
                      ),
                    ),
                    if (showsSearch(context)) ...[
                      const SizedBox(width: AppSpacing.xs),
                      _SearchOrb(onPressed: onSearch),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SearchOrb extends StatelessWidget {
  const _SearchOrb({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => PressScale(
        scale: 0.88,
        child: SizedBox.square(
          dimension: AppSpacing.navBarHeight,
          child: GlassSurface(
            child: Tooltip(
              message: 'Search library',
              child: InkWell(
                onTap: onPressed,
                customBorder: const CircleBorder(),
                child: Center(
                  child: Icon(Icons.search_rounded, size: 25, color: context.surfaces.textPrimary),
                ),
              ),
            ),
          ),
        ),
      );
}

/// The same navigation down the side, for landscape phones and tablets. With enough
/// room it becomes a sidebar with labels beside the icons.
class AppSideNavigation extends StatelessWidget {
  const AppSideNavigation({
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    required this.extended,
    this.haptics = false,
    super.key,
  });

  final List<AppNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool extended;
  final bool haptics;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.sm, AppSpacing.sm, 0, AppSpacing.sm),
      child: Column(
        mainAxisAlignment: extended ? MainAxisAlignment.start : MainAxisAlignment.center,
        children: [
          if (extended)
            SizedBox(
              width: 220,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.sm, AppSpacing.sm, 0, AppSpacing.lg),
                child: Row(
                  children: [
                    const MediaHubLogo(size: 36),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        AppConstants.appName,
                        maxLines: 2,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Flexible(
            child: LayoutBuilder(
              builder: (context, constraints) {
                const inset = _TabStrip.inset * 2;
                final slot = math.min(
                  extended ? 54.0 : 56.0,
                  (constraints.maxHeight - inset) / items.length,
                );
                return SizedBox(
                  width: extended ? 220 : 64,
                  height: slot * items.length + inset,
                  child: _TabStrip(
                    axis: Axis.vertical,
                    items: items,
                    selectedIndex: selectedIndex,
                    onSelected: onSelected,
                    haptics: haptics,
                    inline: extended,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Tabs on glass. Tap one, or slide along them: the marker follows the finger,
/// stretches with speed and springs into place, and the page changes on release.
class _TabStrip extends StatefulWidget {
  const _TabStrip({
    required this.axis,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    required this.haptics,
    this.inline = false,
  });

  static const double inset = 6;

  final Axis axis;
  final List<AppNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool haptics;

  /// Labels beside the icons. Otherwise only the icons show.
  final bool inline;

  @override
  State<_TabStrip> createState() => _TabStripState();
}

class _TabStripState extends State<_TabStrip> with SingleTickerProviderStateMixin {
  /// Where the marker is, counted in tabs.
  late final AnimationController _marker =
      AnimationController.unbounded(vsync: this, value: widget.selectedIndex.toDouble());

  /// Chases the finger during a slide.
  FollowSimulation? _following;

  bool _pressed = false;

  /// The tab under a sliding finger.
  int? _hovered;

  /// How far the whole strip leans towards the finger, from -1 to 1.
  double _lean = 0;

  bool get _horizontal => widget.axis == Axis.horizontal;

  @override
  void didUpdateWidget(_TabStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex && _hovered == null) {
      _settleAt(widget.selectedIndex.toDouble());
    }
  }

  @override
  void dispose() {
    _marker.dispose();
    super.dispose();
  }

  void _settleAt(double target) {
    _following = null;
    if (MediaQuery.disableAnimationsOf(context)) {
      _marker.value = target;
      return;
    }
    unawaited(
      _marker.animateWith(
        SpringSimulation(AppMotion.settle, _marker.value, target, _marker.velocity),
      ),
    );
  }

  void _follow(double target) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _marker.value = target;
      return;
    }
    final running = _following;
    if (running != null) {
      running.target = target;
      return;
    }
    final simulation = _following = FollowSimulation(
      position: _marker.value,
      velocity: _marker.velocity,
      target: target,
    );
    unawaited(_marker.animateWith(simulation));
  }

  void _press(bool value) {
    if (mounted && _pressed != value) setState(() => _pressed = value);
  }

  void _slide(Offset local, double extent) {
    final along = _horizontal ? local.dx : local.dy;
    final slot = (extent - _TabStrip.inset * 2) / widget.items.length;
    final last = widget.items.length - 1;
    final at = (along - _TabStrip.inset) / slot - 0.5;
    final hovered = at.round().clamp(0, last);
    if (hovered != _hovered && _hovered != null && widget.haptics) {
      unawaited(HapticFeedback.selectionClick());
    }
    setState(() {
      _hovered = hovered;
      _lean = ((along / extent) * 2 - 1).clamp(-1.0, 1.0);
    });
    _follow(at.clamp(-0.12, last + 0.12));
  }

  void _release({required bool choose}) {
    final hovered = _hovered;
    if (hovered == null) return;
    final target = choose ? hovered : widget.selectedIndex;
    setState(() {
      _hovered = null;
      _lean = 0;
    });
    _settleAt(target.toDouble());
    if (target != widget.selectedIndex) widget.onSelected(target);
  }

  @override
  Widget build(BuildContext context) {
    final radius = _horizontal ? AppSpacing.borderRadiusPill : AppSpacing.borderRadiusSheet;
    return LayoutBuilder(
      builder: (context, constraints) {
        final extent = _horizontal ? constraints.maxWidth : constraints.maxHeight;
        void start(DragStartDetails d) => _slide(d.localPosition, extent);
        void update(DragUpdateDetails d) => _slide(d.localPosition, extent);
        void end(DragEndDetails _) => _release(choose: true);
        void cancel() => _release(choose: false);

        return Listener(
          onPointerDown: (_) => _press(true),
          onPointerUp: (_) => _press(false),
          onPointerCancel: (_) => _press(false),
          child: GestureDetector(
            excludeFromSemantics: true,
            onHorizontalDragStart: _horizontal ? start : null,
            onHorizontalDragUpdate: _horizontal ? update : null,
            onHorizontalDragEnd: _horizontal ? end : null,
            onHorizontalDragCancel: _horizontal ? cancel : null,
            onVerticalDragStart: _horizontal ? null : start,
            onVerticalDragUpdate: _horizontal ? null : update,
            onVerticalDragEnd: _horizontal ? null : end,
            onVerticalDragCancel: _horizontal ? null : cancel,
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: _lean),
              duration: AppMotion.effective(context, AppMotion.medium),
              curve: AppMotion.elastic,
              builder: (context, lean, child) => Transform.translate(
                offset: _horizontal ? Offset(lean * 6, 0) : Offset(0, lean * 6),
                child: child,
              ),
              child: AnimatedScale(
                scale: _pressed ? 0.965 : 1,
                duration: AppMotion.effective(context, AppMotion.medium),
                curve: _pressed ? AppMotion.standard : AppMotion.elastic,
                child: GlassSurface(
                  borderRadius: radius,
                  child: AnimatedBuilder(
                    animation: _marker,
                    builder: (context, _) => _tabs(context, extent),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _tabs(BuildContext context, double extent) {
    const inset = _TabStrip.inset;
    final slot = (extent - inset * 2) / widget.items.length;
    final position = _marker.value;
    // Longer and a little thinner the faster it travels, like a drop of water.
    final stretch = slot * math.min(0.34, _marker.velocity.abs() * 0.028);
    final from = math.max(2.0, inset + slot * position - stretch / 2);
    final to = math.min(extent - 2, inset + slot * (position + 1) + stretch / 2);
    final across = inset + stretch * 0.12;

    final buttons = [
      for (var i = 0; i < widget.items.length; i++)
        SizedBox(
          width: _horizontal ? slot : null,
          height: _horizontal ? null : slot,
          child: _NavButton(
            item: widget.items[i],
            selected: i == widget.selectedIndex,
            highlight: (1 - (position - i).abs()).clamp(0.0, 1.0),
            inline: widget.inline,
            onTap: () => widget.onSelected(i),
          ),
        ),
    ];
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned(
          left: _horizontal ? from : across,
          top: _horizontal ? across : from,
          right: _horizontal ? extent - to : across,
          bottom: _horizontal ? across : extent - to,
          child: const _Marker(),
        ),
        Padding(
          padding: const EdgeInsets.all(inset),
          child: Flex(
            direction: widget.axis,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: buttons,
          ),
        ),
      ],
    );
  }
}

/// A brighter piece of glass, tinted with the accent.
class _Marker extends StatelessWidget {
  const _Marker();

  static const BorderRadius _radius = BorderRadius.all(Radius.circular(26));

  @override
  Widget build(BuildContext context) {
    final accent = context.surfaces.accent;
    return CustomPaint(
      foregroundPainter:
          ContourPainter(borderRadius: _radius, brightness: Theme.of(context).brightness),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: _radius,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [accent.withValues(alpha: 0.28), accent.withValues(alpha: 0.14)],
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.item,
    required this.selected,
    required this.highlight,
    required this.onTap,
    required this.inline,
  });

  final AppNavItem item;
  final bool selected;

  /// How much of the marker is on this tab, from 0 to 1.
  final double highlight;
  final bool inline;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final color = Color.lerp(surfaces.textSecondary, surfaces.accent, highlight)!;
    final textTheme = Theme.of(context).textTheme;
    // The outline fills in as the marker arrives.
    final size = inline ? 23.0 : 27.0;
    final icon = Transform.scale(
      scale: 1 + 0.08 * highlight,
      child: Stack(
        children: [
          Icon(item.icon, size: size, color: color.withValues(alpha: 1 - highlight)),
          Icon(item.selectedIcon, size: size, color: color.withValues(alpha: highlight)),
        ],
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      label: inline ? null : item.label,
      child: InkWell(
        onTap: onTap,
        borderRadius: const BorderRadius.all(Radius.circular(26)),
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: inline
            ? Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: Row(
                  children: [
                    icon,
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15),
                        style: textTheme.titleMedium!.copyWith(
                          color: color,
                          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            : Tooltip(
                message: item.label,
                // The label above already says it, and holding must not stop a slide.
                excludeFromSemantics: true,
                triggerMode: TooltipTriggerMode.manual,
                child: Center(child: icon),
              ),
      ),
    );
  }
}
