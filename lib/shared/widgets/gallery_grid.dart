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

/// Where every heading and tile of a gallery goes. Tiles keep the shape of their
/// picture: each row is scaled so that its pictures exactly fill the width.
///
/// All sections share one layout, so only what is on screen is ever built, however long
/// the gallery is. Rows are worked out once per size; pinching only scales the result.
class GalleryLayout extends SliverGridLayout {
  factory GalleryLayout({
    required List<GallerySection> sections,
    required List<double> aspects,
    required double width,
    required double rowHeight,
    required double headerExtent,
  }) {
    final rows = <_Row>[];
    final x = <double>[];
    final widths = <double>[];
    var top = 0.0;
    var item = 0;
    var headers = 0;

    for (final (index, section) in sections.indexed) {
      if (section.title != null) {
        rows.add(_Row(first: x.length, top: top, headers: headers, height: 0, title: index));
        headers++;
        x.add(0);
        widths.add(width);
      }
      final end = item + section.count;
      while (item < end) {
        // Takes pictures until the row is full, then keeps or leaves the last one,
        // whichever brings the row closer to the height that was asked for.
        var last = item;
        var total = 0.0;
        double heightOf(double shapes, int count) => (width - gap * (count - 1)) / shapes;
        while (last < end) {
          final aspect = shape(aspects[last]);
          final height = heightOf(total + aspect, last - item + 1);
          if (height < rowHeight) {
            final without = last == item ? double.infinity : heightOf(total, last - item);
            if (last == item || rowHeight / height <= without / rowHeight) {
              total += aspect;
              last++;
            }
            break;
          }
          total += aspect;
          last++;
        }
        final full = heightOf(total, last - item);
        // The last row of a section is only stretched when it is nearly full.
        final height = last == end && full > rowHeight * 1.3 ? rowHeight : full;
        rows.add(_Row(first: x.length, top: top, headers: headers, height: height));
        var left = 0.0;
        for (; item < last; item++) {
          final w = height * shape(aspects[item]);
          x.add(left);
          widths.add(w);
          left += w + gap;
        }
        top += height + gap;
      }
    }
    return GalleryLayout._(sections, rows, x, widths, top, headers, headerExtent, 1, 0);
  }

  const GalleryLayout._(
    this.sections,
    this._rows,
    this._x,
    this._widths,
    this._height,
    this._headers,
    this.headerExtent,
    this.zoom,
    this.focalX,
  );

  static const double gap = 2;

  /// Row heights of each level, from large pictures to small ones.
  static const List<double> rowHeights = [250, 180, 130, 88, 56];
  static int get levels => rowHeights.length;
  static double rowHeightAt(int level) => rowHeights[level.clamp(0, levels - 1)];

  /// Very long pictures are cropped a little, so that they stay recognisable.
  static double shape(double aspect) => aspect.isFinite ? aspect.clamp(0.45, 2.8) : 1;

  final List<GallerySection> sections;
  final List<_Row> _rows;
  final List<double> _x;
  final List<double> _widths;
  final double _height;
  final int _headers;
  final double headerExtent;

  /// Size while two fingers pinch, compared to the size at rest.
  final double zoom;
  final double focalX;

  int get childCount => _x.length;
  double get extent => _height * zoom + _headers * headerExtent;

  /// The same rows at another size.
  GalleryLayout zoomed(double zoom, double focalX) => GalleryLayout._(
        sections, _rows, _x, _widths, _height, _headers, headerExtent, zoom, focalX,
      );

  double _topOf(_Row row) => row.top * zoom + row.headers * headerExtent;

  /// The last row for which [before] holds. It holds for all rows up to some point.
  int _lastRow(bool Function(_Row row) before) {
    var low = 0;
    var high = _rows.length - 1;
    while (low < high) {
      final middle = (low + high + 1) ~/ 2;
      if (before(_rows[middle])) {
        low = middle;
      } else {
        high = middle - 1;
      }
    }
    return low;
  }

  int _rowOf(int index) => _lastRow((r) => r.first <= index);
  int _rowAt(double offset) => _lastRow((r) => _topOf(r) <= offset);
  int _lastIn(int row) => row + 1 < _rows.length ? _rows[row + 1].first - 1 : childCount - 1;

  /// The item a child shows, or null for a heading.
  int? itemAt(int index) {
    final row = _rows[_rowOf(index)];
    return row.title == null ? index - row.headers : null;
  }

  String? titleAt(int index) {
    final section = _rows[_rowOf(index)].title;
    return section == null ? null : sections[section].title;
  }

  /// Size of a tile at rest.
  Size tileSize(int index) => Size(_widths[index], _rows[_rowOf(index)].height);

  /// The child at a place in the gallery, or the nearest one in that row.
  int childAt(double offset, double x) {
    final row = _rowAt(offset);
    final last = _lastIn(row);
    var index = _rows[row].first;
    while (index < last && focalX * (1 - zoom) + _x[index + 1] * zoom <= x) {
      index++;
    }
    return index;
  }

  @override
  int getMinChildIndexForScrollOffset(double scrollOffset) =>
      childCount == 0 ? 0 : _rows[_rowAt(scrollOffset)].first;

  @override
  int getMaxChildIndexForScrollOffset(double scrollOffset) =>
      childCount == 0 ? 0 : _lastIn(_rowAt(scrollOffset));

  @override
  SliverGridGeometry getGeometryForChildIndex(int index) {
    final row = _rows[_rowOf(index)];
    if (row.title != null) {
      return SliverGridGeometry(
        scrollOffset: _topOf(row),
        crossAxisOffset: 0,
        mainAxisExtent: headerExtent,
        crossAxisExtent: _widths[index],
      );
    }
    return SliverGridGeometry(
      scrollOffset: _topOf(row),
      crossAxisOffset: focalX * (1 - zoom) + _x[index] * zoom,
      mainAxisExtent: row.height * zoom,
      crossAxisExtent: _widths[index] * zoom,
    );
  }

  @override
  double computeMaxScrollOffset(int childCount) => childCount == 0 ? 0 : extent;
}

/// A heading, or pictures next to each other.
class _Row {
  const _Row({
    required this.first,
    required this.top,
    required this.headers,
    required this.height,
    this.title,
  });

  /// Its first child.
  final int first;

  /// Height of all pictures above it, and how many headings are among them.
  final double top;
  final int headers;
  final double height;

  /// The section it is the heading of.
  final int? title;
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

/// Pictures from edge to edge, in their own shapes. Pinching a surrounding [GalleryPinch] makes them
/// larger or smaller, and what is under the fingers stays there.
class GallerySliver extends StatefulWidget {
  const GallerySliver({
    required this.sections,
    required this.aspects,
    required this.width,
    required this.gutter,
    required this.level,
    required this.onLevel,
    required this.zoom,
    required this.itemBuilder,
    super.key,
  });

  /// Keep the same lists while nothing changed: new ones are laid out again.
  final List<GallerySection> sections;

  /// Width divided by height of each picture.
  final List<double> aspects;
  final double width;

  /// Margin of the headings. The tiles have none.
  final double gutter;

  /// A step from large pictures to small ones.
  final int level;
  final ValueChanged<int> onLevel;
  final GalleryZoom zoom;
  final Widget Function(BuildContext context, int item, Size size) itemBuilder;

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
  double _startHeight = 0;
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
    final sameRows = identical(oldWidget.sections, widget.sections) &&
        identical(oldWidget.aspects, widget.aspects) &&
        oldWidget.width == widget.width &&
        (_pinching || widget.level == _level);
    if (oldWidget.zoom != widget.zoom) {
      if (oldWidget.zoom._grid == this) oldWidget.zoom._grid = null;
      widget.zoom._grid = this;
    }
    if (oldWidget.level != widget.level && !_pinching) _level = widget.level;
    _rebuildChildren(rows: sameRows ? _layout : null);
  }

  @override
  void dispose() {
    if (widget.zoom._grid == this) widget.zoom._grid = null;
    _settle.dispose();
    _fade.dispose();
    super.dispose();
  }

  /// The delegate is kept while pinching, so tiles are moved and not built again.
  void _rebuildChildren({GalleryLayout? rows}) {
    final layout = _layout = (rows ??
            GalleryLayout(
              sections: widget.sections,
              aspects: widget.aspects,
              width: widget.width,
              rowHeight: GalleryLayout.rowHeightAt(_level),
              headerExtent: _headerExtent,
            ))
        .zoomed(_zoom, _focal.dx);
    _children = SliverChildBuilderDelegate(
      (context, index) {
        final item = layout.itemAt(index);
        if (item != null) return widget.itemBuilder(context, item, layout.tileSize(index));
        return Padding(
          padding: EdgeInsets.fromLTRB(widget.gutter, 4, widget.gutter, 0),
          child: SectionHeader(title: layout.titleAt(index)!),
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
    _startHeight = GalleryLayout.rowHeightAt(_level) * _zoom;
    final position = _position;
    _before = sliver.constraints.precedingScrollExtent;
    _after = position.maxScrollExtent + position.viewportDimension - _before - _layout.extent;

    final at = position.pixels + _focal.dy - _before;
    _anchor = _layout.childAt(at.clamp(0, _layout.extent - 1), _focal.dx);
    final g = _layout.getGeometryForChildIndex(_anchor);
    _anchorPart = ((at - g.scrollOffset) / g.mainAxisExtent).clamp(0, 1);
    _anchorRest = at - g.scrollOffset - _anchorPart * g.mainAxisExtent;
  }

  void _update(double scale, Offset global) {
    if (!_pinching) return;
    _focal = _inViewport(global);
    final wanted = _startHeight * scale;
    double distance(int level) => math.log(wanted / GalleryLayout.rowHeightAt(level)).abs();

    var level = _level;
    for (var i = 0; i < GalleryLayout.levels; i++) {
      // A little reluctant, so that it does not flicker halfway between two sizes.
      if (distance(i) < distance(level) - 0.06) level = i;
    }
    var zoom = wanted / GalleryLayout.rowHeightAt(level);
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
        _layout = _layout.zoomed(zoom, _focal.dx);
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

/// Plain tiles while a gallery loads.
class GallerySkeleton extends StatelessWidget {
  const GallerySkeleton({required this.width, required this.level, super.key});

  final double width;
  final int level;

  static const List<double> _shapes = [0.75, 1.33, 0.75, 0.56, 1.33, 0.75, 1.78, 0.75];

  @override
  Widget build(BuildContext context) {
    final layout = GalleryLayout(
      sections: const [(title: null, count: 32)],
      aspects: [for (var i = 0; i < 32; i++) _shapes[i % _shapes.length]],
      width: width,
      rowHeight: GalleryLayout.rowHeightAt(level),
      headerExtent: 0,
    );
    return SliverGrid.builder(
      itemCount: layout.childCount,
      gridDelegate: _GalleryDelegate(layout),
      itemBuilder: (context, _) => ColoredBox(color: context.surfaces.surfaceHigh),
    );
  }
}
