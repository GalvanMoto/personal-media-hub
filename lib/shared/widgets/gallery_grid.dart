import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';

import '../../core/theme/app_motion.dart';
import '../../core/theme/app_theme.dart';
import 'section_header.dart';

/// Some items in a row under an optional heading.
typedef GallerySection = ({String? title, int count});

/// Where every heading and square tile of a gallery goes. All sections share one
/// layout, so only what is on screen is ever built, however long the gallery is.
class GalleryLayout extends SliverGridLayout {
  factory GalleryLayout({
    required List<GallerySection> sections,
    required double width,
    required int columns,
    required double headerExtent,
    double zoom = 1,
    double focalX = 0,
  }) {
    final tile = tileSize(width, columns) * zoom;
    final stride = tile + gap * zoom;
    final first = <int>[];
    final tops = <double>[];
    var index = 0;
    var top = 0.0;
    for (final s in sections) {
      first.add(index);
      tops.add(top);
      final header = s.title == null ? 0 : 1;
      index += header + s.count;
      top += header * headerExtent + (s.count / columns).ceil() * stride;
    }
    return GalleryLayout._(
      sections, width, columns, headerExtent, zoom, focalX, tile, stride, first, tops, index, top,
    );
  }

  const GalleryLayout._(
    this.sections,
    this.width,
    this.columns,
    this.headerExtent,
    this.zoom,
    this.focalX,
    this.tile,
    this.stride,
    this._first,
    this._tops,
    this.childCount,
    this.extent,
  );

  static const double gap = 2;

  /// Tile widths each level aims for, from large to small.
  static const List<double> _targets = [190, 130, 100, 66, 44];
  static int get levels => _targets.length;

  static int columnsAt(int level, double width) =>
      math.max(2, (width / _targets[level.clamp(0, levels - 1)]).round());

  static double tileSize(double width, int columns) => (width - gap * (columns - 1)) / columns;

  final List<GallerySection> sections;
  final double width;
  final int columns;
  final double headerExtent;

  /// Size while two fingers pinch, compared to the size at rest.
  final double zoom;
  final double focalX;
  final double tile;
  final double stride;
  final List<int> _first;
  final List<double> _tops;
  final int childCount;
  final double extent;

  int _headers(int section) => sections[section].title == null ? 0 : 1;

  int sectionOf(int index) => _last(_first, index);

  /// The item a child shows, or null for a heading.
  int? itemAt(int index) {
    final section = sectionOf(index);
    var headers = 0;
    for (var s = 0; s <= section; s++) {
      headers += _headers(s);
    }
    return index < _first[section] + _headers(section) ? null : index - headers;
  }

  /// Position of the last value that is not greater than [value].
  static int _last(List<num> values, num value) {
    var low = 0;
    var high = values.length - 1;
    while (low < high) {
      final middle = (low + high + 1) ~/ 2;
      if (values[middle] <= value) {
        low = middle;
      } else {
        high = middle - 1;
      }
    }
    return low;
  }

  @override
  int getMinChildIndexForScrollOffset(double scrollOffset) {
    if (childCount == 0) return 0;
    final s = _last(_tops, scrollOffset);
    final inside = scrollOffset - _tops[s] - _headers(s) * headerExtent;
    if (inside < 0) return _first[s];
    final rows = (sections[s].count / columns).ceil();
    final row = (inside / stride).floor().clamp(0, math.max<int>(0, rows - 1));
    return _first[s] + _headers(s) + row * columns;
  }

  @override
  int getMaxChildIndexForScrollOffset(double scrollOffset) {
    if (childCount == 0) return 0;
    final s = _last(_tops, scrollOffset);
    final inside = scrollOffset - _tops[s] - _headers(s) * headerExtent;
    if (inside <= 0) return _first[s];
    final row = math.max(0, (inside / stride).ceil() - 1);
    return math.min(
      _first[s] + _headers(s) + (row + 1) * columns - 1,
      _first[s] + _headers(s) + sections[s].count - 1,
    );
  }

  @override
  SliverGridGeometry getGeometryForChildIndex(int index) {
    final s = sectionOf(index);
    final position = index - _first[s] - _headers(s);
    if (position < 0) {
      return SliverGridGeometry(
        scrollOffset: _tops[s],
        crossAxisOffset: 0,
        mainAxisExtent: headerExtent,
        crossAxisExtent: width,
      );
    }
    return SliverGridGeometry(
      scrollOffset:
          _tops[s] + _headers(s) * headerExtent + (position ~/ columns) * stride,
      crossAxisOffset: focalX * (1 - zoom) + (position % columns) * stride,
      mainAxisExtent: tile,
      crossAxisExtent: tile,
    );
  }

  @override
  double computeMaxScrollOffset(int childCount) => childCount == 0 ? 0 : extent;
}

class _GalleryDelegate extends SliverGridDelegate {
  const _GalleryDelegate(this.layout);

  final GalleryLayout layout;

  @override
  SliverGridLayout getLayout(SliverConstraints constraints) => layout;

  @override
  bool shouldRelayout(_GalleryDelegate oldDelegate) => oldDelegate.layout != layout;
}

/// Connects the fingers on a page ([GalleryPinch]) with the gallery in it.
class GalleryZoom {
  _GallerySliverState? _grid;
}

/// Square tiles from edge to edge. Pinching a surrounding [GalleryPinch] makes them
/// larger or smaller, and what is under the fingers stays there.
class GallerySliver extends StatefulWidget {
  const GallerySliver({
    required this.sections,
    required this.width,
    required this.gutter,
    required this.level,
    required this.onLevel,
    required this.zoom,
    required this.itemBuilder,
    super.key,
  });

  final List<GallerySection> sections;
  final double width;

  /// Margin of the headings. The tiles have none.
  final double gutter;

  /// How many columns, as a step from large tiles to small ones.
  final int level;
  final ValueChanged<int> onLevel;
  final GalleryZoom zoom;
  final Widget Function(BuildContext context, int item, double tileSize) itemBuilder;

  @override
  State<GallerySliver> createState() => _GallerySliverState();
}

class _GallerySliverState extends State<GallerySliver> with TickerProviderStateMixin {
  late final AnimationController _settle;
  late final AnimationController _fade;

  late int _level = widget.level;
  double _headerExtent = 40;
  double _zoom = 1;
  Offset _focal = Offset.zero;
  bool _pinching = false;

  // Taken when the fingers touch down.
  double _startTile = 0;
  double _before = 0;
  double _after = 0;
  int _anchor = 0;
  double _anchorPart = 0;
  double _anchorRest = 0;

  late GalleryLayout _layout;
  late SliverChildBuilderDelegate _children;

  @override
  void initState() {
    super.initState();
    _settle = AnimationController.unbounded(vsync: this)
      ..addListener(() => _apply(_level, _settle.value));
    _fade = AnimationController(vsync: this, duration: AppMotion.medium, value: 1);
    widget.zoom._grid = this;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _headerExtent = math.max(40, MediaQuery.textScalerOf(context).scale(17) * 1.4 + 8) + 4;
    _rebuildChildren();
  }

  @override
  void didUpdateWidget(GallerySliver oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.zoom != widget.zoom) {
      if (oldWidget.zoom._grid == this) oldWidget.zoom._grid = null;
      widget.zoom._grid = this;
    }
    if (oldWidget.level != widget.level && !_pinching) _level = widget.level;
    _rebuildChildren();
  }

  @override
  void dispose() {
    if (widget.zoom._grid == this) widget.zoom._grid = null;
    _settle.dispose();
    _fade.dispose();
    super.dispose();
  }

  GalleryLayout _layoutAt(int level, double zoom) => GalleryLayout(
        sections: widget.sections,
        width: widget.width,
        columns: GalleryLayout.columnsAt(level, widget.width),
        headerExtent: _headerExtent,
        zoom: zoom,
        focalX: _focal.dx,
      );

  /// The delegate is kept while pinching, so tiles are moved and not built again.
  void _rebuildChildren() {
    final layout = _layout = _layoutAt(_level, _zoom);
    final size = GalleryLayout.tileSize(widget.width, layout.columns);
    _children = SliverChildBuilderDelegate(
      (context, index) {
        final item = layout.itemAt(index);
        if (item != null) return widget.itemBuilder(context, item, size);
        return Padding(
          padding: EdgeInsets.fromLTRB(widget.gutter, 4, widget.gutter, 0),
          child: SectionHeader(title: widget.sections[layout.sectionOf(index)].title!),
        );
      },
      childCount: layout.childCount,
      addAutomaticKeepAlives: false,
    );
  }

  ScrollPosition get _position => Scrollable.of(context).position;

  Offset _inViewport(Offset global) =>
      (Scrollable.of(context).context.findRenderObject()! as RenderBox).globalToLocal(global);

  void _start(Offset global) {
    final sliver = context.findRenderObject();
    if (sliver is! RenderSliver || _layout.childCount == 0) return;
    _finish();
    _pinching = true;
    _focal = _inViewport(global);
    _startTile = _layout.tile;
    final position = _position;
    _before = sliver.constraints.precedingScrollExtent;
    _after = position.maxScrollExtent + position.viewportDimension - _before - _layout.extent;

    final at = position.pixels + _focal.dy - _before;
    final row = _layout.getMinChildIndexForScrollOffset(at.clamp(0, _layout.extent - 1));
    final section = _layout.sectionOf(row);
    final last = section + 1 < widget.sections.length
        ? _layout._first[section + 1] - 1
        : _layout.childCount - 1;
    _anchor = _layout.itemAt(row) == null
        ? row
        : math.min(row + (_focal.dx / _layout.stride).floor().clamp(0, _layout.columns - 1), last);
    final g = _layout.getGeometryForChildIndex(_anchor);
    _anchorPart = ((at - g.scrollOffset) / g.mainAxisExtent).clamp(0, 1);
    _anchorRest = at - g.scrollOffset - _anchorPart * g.mainAxisExtent;
  }

  void _update(double scale, Offset global) {
    if (!_pinching) return;
    _focal = _inViewport(global);
    final wanted = _startTile * scale;
    double sizeAt(int level) =>
        GalleryLayout.tileSize(widget.width, GalleryLayout.columnsAt(level, widget.width));
    double distance(int level) => math.log(wanted / sizeAt(level)).abs();

    var level = _level;
    for (var i = 0; i < GalleryLayout.levels; i++) {
      // A little reluctant, so that it does not flicker halfway between two sizes.
      if (distance(i) < distance(level) - 0.06) level = i;
    }
    var zoom = wanted / sizeAt(level);
    final atEnd = zoom > 1 ? level == 0 : level == GalleryLayout.levels - 1;
    if (atEnd) zoom = (1 + (zoom - 1) * 0.35).clamp(0.75, 1.4);
    _apply(level, zoom);
  }

  void _end() {
    if (!_pinching) return;
    _pinching = false;
    if (MediaQuery.disableAnimationsOf(context)) {
      _apply(_level, 1);
    } else {
      _settle.animateWith(SpringSimulation(AppMotion.settle, _zoom, 1, 0));
    }
    if (_level != widget.level) widget.onLevel(_level);
  }

  /// Ends the movement at once, because the page is being touched again.
  void _finish() {
    if (_pinching || !_settle.isAnimating) return;
    _settle.stop();
    _apply(_level, 1);
  }

  void _apply(int level, double zoom) {
    if (!mounted) return;
    setState(() {
      _zoom = zoom;
      if (level != _level) {
        _level = level;
        _rebuildChildren();
        if (!MediaQuery.disableAnimationsOf(context)) _fade.forward(from: 0.35);
      } else {
        _layout = _layoutAt(level, zoom);
      }
    });
    final g = _layout.getGeometryForChildIndex(_anchor);
    final position = _position;
    final end = _before + _layout.extent + _after - position.viewportDimension;
    position.jumpTo(
      (g.scrollOffset + _anchorPart * g.mainAxisExtent + _anchorRest + _before - _focal.dy)
          .clamp(0, math.max(0, end)),
    );
  }

  @override
  Widget build(BuildContext context) => SliverFadeTransition(
        opacity: _fade,
        sliver: SliverGrid(gridDelegate: _GalleryDelegate(_layout), delegate: _children),
      );
}

/// Listens for two fingers anywhere on a page with a [GallerySliver].
class GalleryPinch extends StatelessWidget {
  const GalleryPinch({required this.zoom, required this.child, super.key});

  final GalleryZoom zoom;
  final Widget child;

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (_) => zoom._grid?._finish(),
        child: RawGestureDetector(
          gestures: {
            _PinchRecognizer: GestureRecognizerFactoryWithHandlers<_PinchRecognizer>(
              () => _PinchRecognizer(debugOwner: this),
              (r) => r
                ..canPinch = (() => zoom._grid != null)
                ..onStart = (d) {
                  if (d.pointerCount > 1) zoom._grid?._start(d.focalPoint);
                }
                ..onUpdate = (d) {
                  if (d.pointerCount > 1) zoom._grid?._update(d.scale, d.focalPoint);
                }
                ..onEnd = (_) => zoom._grid?._end(),
            ),
          },
          child: child,
        ),
      );
}

/// Takes over the moment a second finger lands. The usual recognizer waits for some
/// movement first, and scrolling or a tap on a photo would often win by then.
class _PinchRecognizer extends ScaleGestureRecognizer {
  _PinchRecognizer({super.debugOwner});

  bool Function() canPinch = () => true;

  @override
  void handleEvent(PointerEvent event) {
    super.handleEvent(event);
    if (event is PointerDownEvent && pointerCount == 2) resolve(GestureDisposition.accepted);
  }

  /// One finger scrolls and taps; it never pinches.
  @override
  void resolve(GestureDisposition disposition) {
    if (disposition == GestureDisposition.accepted && (pointerCount < 2 || !canPinch())) return;
    super.resolve(disposition);
  }
}

/// Plain tiles in the shape of the gallery that is loading.
class GallerySkeleton extends StatelessWidget {
  const GallerySkeleton({required this.width, required this.level, super.key});

  final double width;
  final int level;

  @override
  Widget build(BuildContext context) {
    final columns = GalleryLayout.columnsAt(level, width);
    return SliverGrid.builder(
      itemCount: columns * 5,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        mainAxisSpacing: GalleryLayout.gap,
        crossAxisSpacing: GalleryLayout.gap,
      ),
      itemBuilder: (context, _) => ColoredBox(color: context.surfaces.surfaceHigh),
    );
  }
}
