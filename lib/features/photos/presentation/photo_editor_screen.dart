import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/di/providers.dart';
import '../../../core/platform/generated/system_api.g.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/action_sheets.dart';
import '../../../shared/widgets/app_loading.dart';
import '../application/editor_photo.dart';
import '../domain/photo_edit.dart';
import 'photo_layers.dart';
import 'photo_painter.dart';

enum _Tool {
  filters('Filters', Icons.auto_awesome_mosaic_outlined),
  adjust('Adjust', Icons.tune_rounded),
  crop('Crop', Icons.crop_rounded),
  colors('Colors', Icons.color_lens_outlined),
  effects('Effects', Icons.flare_rounded),
  blur('Blur', Icons.blur_on_rounded),
  text('Text', Icons.title_rounded),
  draw('Draw', Icons.brush_outlined);

  const _Tool(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// Shapes offered for the crop, width by height. Null is free, 0 the photo's own.
const List<(String, double?)> _shapes = [
  ('Free', null),
  ('Original', 0),
  ('1:1', 1),
  ('4:5', 4 / 5),
  ('3:2', 3 / 2),
  ('16:9', 16 / 9),
  ('9:16', 9 / 16),
];

const Map<Adjustment, IconData> _icons = {
  Adjustment.light: Icons.light_mode_outlined,
  Adjustment.contrast: Icons.contrast_rounded,
  Adjustment.highlights: Icons.wb_sunny_outlined,
  Adjustment.shadows: Icons.nights_stay_outlined,
  Adjustment.color: Icons.palette_outlined,
  Adjustment.vibrance: Icons.water_drop_outlined,
  Adjustment.warmth: Icons.thermostat_rounded,
  Adjustment.tint: Icons.colorize_outlined,
  Adjustment.sharpness: Icons.details_rounded,
  Adjustment.fade: Icons.gradient_rounded,
  Adjustment.corners: Icons.vignette_outlined,
  Adjustment.grain: Icons.grain_rounded,
};

/// Colours for words and drawing.
const List<(String, int)> _inks = [
  ('White', 0xFFFFFFFF),
  ('Black', 0xFF111111),
  ('Red', 0xFFE5383B),
  ('Orange', 0xFFFF8C32),
  ('Yellow', 0xFFFFD23F),
  ('Green', 0xFF3DBE6C),
  ('Blue', 0xFF3A86FF),
  ('Purple', 0xFF9B5DE5),
  ('Pink', 0xFFFF6FA8),
];

const List<String> _emoji = [
  '❤️', '😂', '😍', '🔥', '✨', '😎', '🎉', '👍', '🌸', '⭐', '🌈', '☀️', '🌙', '📍', '🎂', '🐶', //
];

const Map<Brush, IconData> _brushIcons = {
  Brush.pen: Icons.edit_outlined,
  Brush.marker: Icons.border_color_outlined,
  Brush.hide: Icons.grid_on_rounded,
  Brush.eraser: Icons.cleaning_services_outlined,
};

/// Edits a photo and saves it as a new one. Always dark, so colours are judged against
/// black whatever the app's theme.
class PhotoEditorScreen extends StatelessWidget {
  const PhotoEditorScreen({required this.file, super.key});

  final MediaFileRow file;

  @override
  Widget build(BuildContext context) => _Editor(file: file);
}

class _Editor extends ConsumerStatefulWidget {
  const _Editor({required this.file});

  final MediaFileRow file;

  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> {
  EditorPhoto? _photo;
  bool _unreadable = false;
  List<Rect> _faces = const [];

  PhotoEdit _edit = const PhotoEdit();
  final List<PhotoEdit> _history = <PhotoEdit>[];
  final List<PhotoEdit> _undone = <PhotoEdit>[];
  _Tool _tool = _Tool.filters;
  FilterGroup? _group;
  Adjustment _adjustment = Adjustment.light;
  double? _shape;
  ColorBand _band = ColorBand.red;
  Brush _brush = Brush.pen;
  int _ink = _inks[2].$2;
  double _brushWidth = 0.02;

  /// The chosen words, as a place in the list.
  int? _chosen;

  /// The photo with its blur and hidden places, made again only when those change.
  ui.Image? _baked;
  PhotoBlur? _bakedBlur;
  List<Stroke> _bakedHidden = const [];

  // While words or the blur are moved with one or two fingers.
  PhotoText? _textStart;
  PhotoBlur? _blurStart;
  Offset _gestureFrom = Offset.zero;
  bool _comparing = false;
  bool _saving = false;

  /// Smart crops for how the photo is turned now.
  List<CropIdea>? _ideas;

  // While a corner or side of the crop is dragged.
  Rect _dragStart = fullFrame;
  Offset _dragFrom = Offset.zero;
  (int, int) _dragSide = (0, 0);

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    unawaited(_loadFaces());
  }

  @override
  void dispose() {
    _baked?.dispose();
    _photo?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    EditorPhoto? photo;
    try {
      photo = await ref.read(editorPhotoLoaderProvider)(widget.file.contentUri);
    } on Exception {
      // Shown as unreadable below.
    }
    if (!mounted) {
      photo?.dispose();
      return;
    }
    setState(() {
      _photo = photo;
      _unreadable = photo == null;
    });
  }

  Future<void> _loadFaces() async {
    try {
      final found =
          await ref.read(systemPlatformServiceProvider).findFaces(widget.file.contentUri);
      if (!mounted || found.isEmpty) return;
      setState(() {
        _faces = [for (final f in found) Rect.fromLTWH(f.left, f.top, f.width, f.height)];
        _ideas = null;
      });
    } on PlatformException {
      // Smart crops then go by what stands out.
    }
  }

  void _remember() {
    _undone.clear();
    if (_history.isEmpty || _history.last != _edit) _history.add(_edit);
  }

  /// One change that can be undone. Sliders remember once, when they are touched.
  void _change(PhotoEdit next) {
    _remember();
    setState(() => _show(next));
  }

  void _show(PhotoEdit next) {
    if (next.turns != _edit.turns ||
        next.mirrored != _edit.mirrored ||
        next.straighten != _edit.straighten) {
      _ideas = null;
    }
    _edit = next;
    final chosen = _chosen;
    if (chosen != null && chosen >= next.texts.length) _chosen = null;
  }

  void _undo() => setState(() {
        _undone.add(_edit);
        _show(_history.removeLast());
        _shape = null;
      });

  void _redo() => setState(() {
        _history.add(_edit);
        _show(_undone.removeLast());
        _shape = null;
      });

  /// [photo] with its blur and hidden places.
  ui.Image _photoNow(EditorPhoto photo) {
    if (!changesPhoto(_edit)) return photo.image;
    final hidden = [
      for (final s in _edit.strokes)
        if (s.brush == Brush.hide) s,
    ];
    final last = _baked;
    if (last != null && identical(_bakedBlur, _edit.blur) && listEquals(_bakedHidden, hidden)) {
      return last;
    }
    _bakedBlur = _edit.blur;
    _bakedHidden = hidden;
    // The frame on screen may still be using the last one.
    if (last != null) WidgetsBinding.instance.addPostFrameCallback((_) => last.dispose());
    return _baked = bakePhoto(photo.image, photo.blocks, _edit);
  }

  void _toggleAuto() {
    if (_edit.auto != null) {
      _change(_edit.withAuto(null));
      return;
    }
    final fix = autoEnhance(_photo!.sample);
    if (fix == null) {
      showMessage(context, 'This photo already looks balanced.');
    } else {
      _change(_edit.withAuto(fix));
    }
  }

  Future<void> _close() async {
    if (_saving) return;
    if (!_edit.isUnchanged) {
      final leave = await confirmAction(
        context,
        title: 'Discard changes?',
        message: 'The edited photo has not been saved.',
        actionLabel: 'Discard',
      );
      if (!leave || !mounted) return;
    }
    Navigator.of(context).pop();
  }

  /// Address of the new photo, or null when it could not be saved.
  Future<String?> _saveCopy() async {
    setState(() => _saving = true);
    final edit = _edit;
    final sync = ref.read(mediaSyncProvider.notifier);
    final photo = _photo!;
    try {
      final layers = changesPhoto(edit) || edit.hasOverlay
          ? await drawSaveLayers(
              photo: photo.image,
              blocks: photo.blocks,
              edit: edit,
              longestSide: math.max(widget.file.widthPx ?? 0, widget.file.heightPx ?? 0),
            )
          : (onto: null, over: null);
      final uri = await ref.read(systemPlatformServiceProvider).savePhotoCopy(
            contentUri: widget.file.contentUri,
            edit: PhotoEditDto(
              matrix: edit.matrix,
              cropLeft: edit.crop.left,
              cropTop: edit.crop.top,
              cropWidth: edit.crop.width,
              cropHeight: edit.crop.height,
              turns: edit.turns,
              mirrored: edit.mirrored,
              vignette: edit.vignette,
              grain: edit.grain,
              straighten: edit.straighten,
              tone: edit.tone,
              frame: [edit.frame.left, edit.frame.top, edit.frame.right, edit.frame.bottom],
              frameColor: edit.frame.color,
              ontoPhoto: layers.onto,
              overPhoto: layers.over,
            ),
          );
      unawaited(sync.startIncrementalScan());
      return uri;
    } on Exception {
      if (mounted) {
        showMessage(context, "Couldn't save the photo. Check that there is free space.");
      }
      return null;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _save() async {
    if (await _saveCopy() == null || !mounted) return;
    showMessage(context, 'Saved as a new photo. The original is unchanged.');
    Navigator.of(context).pop();
  }

  Future<void> _openPhoneEditor() async {
    var uri = widget.file.contentUri;
    var type = widget.file.mimeType;
    if (!_edit.isUnchanged) {
      final save = await confirmAction(
        context,
        title: 'Save this edit first?',
        message: "Your changes are saved as a new photo, which then opens in your phone's editor.",
        actionLabel: 'Save and open',
        isDestructive: false,
      );
      if (!save || !mounted) return;
      final saved = await _saveCopy();
      if (saved == null || !mounted) return;
      uri = saved;
      type = 'image/jpeg';
      setState(() {
        _edit = const PhotoEdit();
        _history.clear();
        _undone.clear();
        _chosen = null;
        _ideas = null;
      });
    }
    final opened = await ref
        .read(systemPlatformServiceProvider)
        .openPhoneEditor(contentUri: uri, mimeType: type);
    if (!opened && mounted) showMessage(context, 'This phone has no photo editor to open.');
  }

  @override
  Widget build(BuildContext context) {
    final photo = _photo;
    return PopScope<void>(
      canPop: _edit.isUnchanged && !_saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_close());
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: Colors.transparent,
        ),
        child: Scaffold(
          backgroundColor: Colors.black,
          body: SafeArea(
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: Colors.white),
              child: Stack(
                children: [
                  LayoutBuilder(
                  builder: (context, box) {
                    final wide = box.maxWidth > box.maxHeight;
                    final preview = Expanded(
                      child: photo != null
                          ? _preview(photo)
                          : _unreadable
                              ? const Center(child: Text("This photo can't be edited."))
                              : const AppLoadingIndicator(),
                    );
                    final tools = photo == null ? const SizedBox.shrink() : _tools(photo);
                    return Column(
                      children: [
                        _topBar(photo != null),
                        if (wide)
                          Expanded(
                            child: Row(
                              children: [
                                preview,
                                SizedBox(
                                  width: math.min(380, box.maxWidth * 0.5),
                                  child: SingleChildScrollView(child: tools),
                                ),
                              ],
                            ),
                          )
                        else ...[
                          preview,
                          tools,
                        ],
                      ],
                    );
                  },
                ),
                  // Nothing can be changed while the copy is made.
                  if (_saving)
                    const Positioned.fill(
                      child: ExcludeSemantics(
                        child: Listener(behavior: HitTestBehavior.opaque),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _topBar(bool ready) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Close',
              color: Colors.white,
              icon: const Icon(Icons.close_rounded),
              onPressed: () => unawaited(_close()),
            ),
            IconButton(
              tooltip: 'Undo',
              color: Colors.white,
              disabledColor: Colors.white30,
              icon: const Icon(Icons.undo_rounded),
              onPressed: _history.isEmpty ? null : _undo,
            ),
            IconButton(
              tooltip: 'Redo',
              color: Colors.white,
              disabledColor: Colors.white30,
              icon: const Icon(Icons.redo_rounded),
              onPressed: _undone.isEmpty ? null : _redo,
            ),
            Expanded(
              // Shrinks on narrow phones with large text.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: _Pill(
                  label: 'Auto',
                  icon: Icons.auto_fix_high_rounded,
                  selected: _edit.auto != null,
                  onTap: ready ? _toggleAuto : null,
                ),
              ),
            ),
            IconButton(
              tooltip: "AI tools in your phone's editor",
              color: Colors.white,
              icon: const Icon(Icons.auto_awesome_rounded),
              onPressed: () => unawaited(_openPhoneEditor()),
            ),
            if (_saving)
              const Padding(
                padding: EdgeInsets.all(AppSpacing.sm),
                child: SizedBox.square(
                  dimension: 24,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                ),
              )
            else
              IconButton(
                tooltip: 'Save a copy',
                color: context.surfaces.accent,
                disabledColor: Colors.white30,
                icon: const Icon(Icons.check_rounded),
                onPressed: ready && !_edit.isUnchanged ? () => unawaited(_save()) : null,
              ),
          ],
        ),
      );

  Widget _preview(EditorPhoto photo) {
    final size = Size(photo.image.width.toDouble(), photo.image.height.toDouble());
    final cropping = _tool == _Tool.crop;
    final shown = cropping
        ? _edit.withCrop(fullFrame).withFrame(PhotoFrame.none)
        : _comparing
            ? _edit.positionOnly
            : _edit;
    final result = shown.resultSize(size);
    final chosen = _chosen;
    final guide = switch (_tool) {
      _Tool.crop => CropFramePainter(crop: _edit.crop, color: context.surfaces.accent),
      _Tool.text when chosen != null => GuidePainter(
          edit: _edit,
          photo: size,
          color: context.surfaces.accent,
          text: _edit.texts[chosen],
        ),
      _Tool.blur when _edit.blur != null =>
        GuidePainter(edit: _edit, photo: size, color: context.surfaces.accent),
      _ => null,
    };
    final picture = CustomPaint(
      size: Size.infinite,
      foregroundPainter: guide,
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: EditedPhotoPainter(
            photo: _comparing ? photo.image : _photoNow(photo),
            edit: shown,
            noise: photo.noise,
            tone: photo.tone,
          ),
        ),
      ),
    );
    return Padding(
      padding: EdgeInsets.all(cropping ? AppSpacing.lg : AppSpacing.xs),
      child: Center(
        child: AspectRatio(
          aspectRatio: result.width / result.height,
          child: LayoutBuilder(
            builder: (context, box) {
              final area = box.biggest;
              final rect = photoRect(area, shown, size);
              return Semantics(
                label: switch (_tool) {
                  _Tool.crop => 'Crop frame',
                  _Tool.text => 'Photo. Drag words to move them',
                  _Tool.draw => 'Photo. Draw with a finger',
                  _Tool.blur when _edit.blur != null => 'Photo. Drag to move the sharp part',
                  _ => 'Edited photo. Hold to see the original',
                },
                child: switch (_tool) {
                  _Tool.crop => GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onPanStart: (d) => _startCrop(d.localPosition, area),
                      onPanUpdate: (d) => _dragCrop(d.localPosition, area),
                      child: picture,
                    ),
                  _Tool.draw => GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onPanDown: (d) => _gestureFrom = d.localPosition,
                      onPanStart: (d) => _startStroke(_gestureFrom, size, rect),
                      onPanUpdate: (d) => _moveStroke(d.localPosition, size, rect),
                      onTapUp: (d) => _startStroke(d.localPosition, size, rect),
                      child: picture,
                    ),
                  _Tool.text => GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapUp: (d) => _tapText(textAt(d.localPosition, _edit, rect)),
                      onScaleStart: (d) => _startText(d.localFocalPoint, rect),
                      onScaleUpdate: (d) => _moveText(d, rect),
                      child: picture,
                    ),
                  _Tool.blur when _edit.blur != null => GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onScaleStart: (d) {
                        _remember();
                        _blurStart = _edit.blur;
                        _gestureFrom = pointOnPhoto(d.localFocalPoint, _edit, size, rect);
                      },
                      onScaleUpdate: (d) => _moveBlur(d, size, rect),
                      child: picture,
                    ),
                  _ => GestureDetector(
                      onLongPressStart: (_) => setState(() => _comparing = true),
                      onLongPressEnd: (_) => setState(() => _comparing = false),
                      onLongPressCancel: () {
                        if (_comparing) setState(() => _comparing = false);
                      },
                      child: picture,
                    ),
                },
              );
            },
          ),
        ),
      ),
    );
  }

  void _startStroke(Offset at, Size photo, Rect rect) {
    final point = pointOnPhoto(at, _edit, photo, rect);
    if (_brush == Brush.eraser) {
      _erase(point, photo);
      return;
    }
    // As wide on screen whatever is cropped.
    final width = _brushWidth * math.min(_edit.crop.width, _edit.crop.height);
    _change(
      _edit.withStrokes([
        ..._edit.strokes,
        Stroke(
          points: [point],
          brush: _brush,
          color: _ink,
          width: switch (_brush) {
            Brush.marker => width * 2.5,
            Brush.hide => width * 4,
            _ => width,
          },
        ),
      ]),
    );
  }

  void _moveStroke(Offset at, Size photo, Rect rect) {
    final point = pointOnPhoto(at, _edit, photo, rect);
    if (_brush == Brush.eraser) {
      _erase(point, photo);
    } else if (_edit.strokes.isNotEmpty) {
      final strokes = [..._edit.strokes];
      strokes.add(strokes.removeLast().to(point));
      setState(() => _edit = _edit.withStrokes(strokes));
    }
  }

  /// Takes away every line the finger touches.
  void _erase(Offset point, Size photo) {
    final left = [
      for (final s in _edit.strokes)
        if (!s.touches(point, photo, 0.02)) s,
    ];
    if (left.length != _edit.strokes.length) _change(_edit.withStrokes(left));
  }

  void _moveBlur(ScaleUpdateDetails d, Size photo, Rect rect) {
    final start = _blurStart;
    if (start == null) return;
    final moved = pointOnPhoto(d.localFocalPoint, _edit, photo, rect) - _gestureFrom;
    final to = start.center + moved;
    setState(
      () => _edit = _edit.withBlur(
        start.copyWith(
          center: Offset(to.dx.clamp(0.0, 1.0), to.dy.clamp(0.0, 1.0)),
          size: (start.size * d.scale).clamp(0.08, 1.0),
        ),
      ),
    );
  }

  void _startText(Offset at, Rect rect) {
    final hit = textAt(at, _edit, rect) ?? _chosen;
    setState(() => _chosen = hit);
    _textStart = hit == null ? null : _edit.texts[hit];
    _gestureFrom = pointInFrame(at, _edit, rect);
    if (hit != null) _remember();
  }

  void _moveText(ScaleUpdateDetails d, Rect rect) {
    final start = _textStart;
    if (start == null || _chosen == null) return;
    final to = start.place + pointInFrame(d.localFocalPoint, _edit, rect) - _gestureFrom;
    var angle = start.angle + d.rotation;
    // Snaps to straight.
    final quarter = (angle / (math.pi / 2)).round() * math.pi / 2;
    if ((angle - quarter).abs() < 0.06) angle = quarter;
    _replaceText(
      start.copyWith(
        // A little outside is allowed, so words can go on a frame.
        place: Offset(to.dx.clamp(-0.15, 1.15), to.dy.clamp(-0.15, 1.3)),
        size: (start.size * d.scale).clamp(0.02, 0.8),
        angle: angle,
      ),
    );
  }

  void _replaceText(PhotoText text) {
    final texts = [..._edit.texts]..[_chosen!] = text;
    setState(() => _edit = _edit.withTexts(texts));
  }

  void _changeText(PhotoText text) {
    _remember();
    _replaceText(text);
  }

  void _tapText(int? hit) {
    if (hit != null && hit == _chosen) {
      unawaited(_editText());
    } else {
      setState(() => _chosen = hit);
    }
  }

  void _addText(PhotoText text) {
    _change(_edit.withTexts([..._edit.texts, text]));
    setState(() => _chosen = _edit.texts.length - 1);
  }

  Future<void> _newText() async {
    final words = await promptForName(
      context,
      title: 'Add text',
      label: 'Text',
      actionLabel: 'Add',
    );
    if (words == null || !mounted) return;
    _addText(PhotoText(text: words, place: _edit.crop.center));
  }

  Future<void> _editText() async {
    final text = _edit.texts[_chosen!];
    final words = await promptForName(
      context,
      title: 'Change text',
      label: 'Text',
      actionLabel: 'Change',
      initial: text.text,
    );
    if (words == null || !mounted || _chosen == null) return;
    _changeText(text.copyWith(text: words));
  }

  double _aspect() {
    final image = _photo!.image;
    final turned = _edit.turnedSize(Size(image.width.toDouble(), image.height.toDouble()));
    return turned.width / turned.height;
  }

  /// The chosen shape as a ratio of fractions, which the crop is measured in.
  double? get _ratio {
    final shape = _shape;
    if (shape == null) return null;
    return shape == 0 ? 1 : shape / _aspect();
  }

  void _startCrop(Offset at, Size size) {
    final c = _edit.crop;
    final frame = Rect.fromLTRB(
      c.left * size.width,
      c.top * size.height,
      c.right * size.width,
      c.bottom * size.height,
    );
    // Reaches less far inside a small frame, so its middle can still be grabbed.
    final reach = math.min(32.0, frame.shortestSide / 3);
    int side(double p, double low, double high) => (p - low).abs() < reach
        ? -1
        : (p - high).abs() < reach
            ? 1
            : 0;
    _remember();
    _dragStart = c;
    _dragFrom = at;
    _dragSide = (side(at.dx, frame.left, frame.right), side(at.dy, frame.top, frame.bottom));
  }

  void _dragCrop(Offset at, Size size) {
    final moved = at - _dragFrom;
    setState(() {
      _edit = _edit.withCrop(
        dragCrop(
          _dragStart,
          Offset(moved.dx / size.width, moved.dy / size.height),
          _dragSide,
          ratio: _ratio,
        ),
      );
    });
  }

  Widget _tools(EditorPhoto photo) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          switch (_tool) {
            _Tool.filters => _filters(photo),
            _Tool.adjust => _adjust(),
            _Tool.crop => _crop(photo),
            _Tool.colors => _colors(),
            _Tool.effects => _effects(),
            _Tool.blur => _blur(),
            _Tool.text => _text(),
            _Tool.draw => _draw(),
          },
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
            // All tools are in sight on a phone. Scrolls sideways only with very large text.
            child: LayoutBuilder(
              builder: (context, box) {
                final each = math.max(
                  MediaQuery.textScalerOf(context).scale(44),
                  box.maxWidth / _Tool.values.length,
                );
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final tool in _Tool.values)
                        _Choice(
                          label: tool.label,
                          selected: tool == _tool,
                          width: each,
                          onTap: () => setState(() => _tool = tool),
                          child: Icon(tool.icon, size: 22),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      );

  Widget _strip({required double height, required List<Widget> children, Key? key}) => SizedBox(
        height: height,
        child: ListView(
          key: key,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          children: children,
        ),
      );

  /// Rows grow with the phone's text size.
  double _labelled(double picture) => picture + 10 + MediaQuery.textScalerOf(context).scale(18);

  Widget _slider({
    required double value,
    required double min,
    required ValueChanged<double> onChanged,
    required String label,
    double max = 1,
    double shownAs = 100,
    String unit = '',
  }) =>
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        child: Row(
          children: [
            Expanded(
              child: Slider(
                value: value,
                min: min,
                max: max,
                semanticFormatterCallback: (v) => '$label ${(v * shownAs).round()}$unit',
                onChangeStart: (_) => _remember(),
                onChanged: onChanged,
              ),
            ),
            SizedBox(
              width: 44,
              child: Text(
                '${(value * shownAs).round()}$unit',
                textAlign: TextAlign.end,
                style: Theme.of(context).textTheme.labelMedium!.copyWith(color: Colors.white70),
              ),
            ),
          ],
        ),
      );

  Widget _filters(EditorPhoto photo) {
    final filters = photoFilters.where((f) => _group == null || f.group == _group);
    final look = PhotoEdit(auto: _edit.auto, adjustments: _edit.adjustments);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 48,
          child: _edit.filter == null
              ? null
              : _slider(
                  label: 'Filter strength',
                  value: _edit.strength,
                  min: 0,
                  onChanged: (v) => setState(() => _edit = _edit.withStrength(v)),
                ),
        ),
        _strip(
          height: 44,
          children: [
            for (final group in [null, ...FilterGroup.values])
              _Pill(
                label: group?.label ?? 'All',
                selected: _group == group,
                onTap: () => setState(() => _group = group),
              ),
          ],
        ),
        _strip(
          key: ValueKey<FilterGroup?>(_group),
          height: _labelled(64),
          children: [
            for (final filter in [null, ...filters])
              _Choice(
                label: filter?.name ?? 'None',
                selected: _edit.filter?.id == filter?.id,
                width: 72,
                onTap: () => _change(_edit.withFilter(filter)),
                child: _thumb(photo, look.withFilter(filter), _edit.filter?.id == filter?.id),
              ),
          ],
        ),
      ],
    );
  }

  /// A small picture of what [edit] would look like. Square unless it is a crop.
  Widget _thumb(EditorPhoto photo, PhotoEdit edit, bool selected, {double? aspect}) {
    final small = photo.small;
    var shown = edit;
    if (aspect == null) {
      final ratio = small.height / small.width;
      shown = edit.withCrop(cropOfRatio(fullFrame, ratio));
    }
    final width = aspect == null ? 60.0 : (60 * aspect).clamp(30.0, 100.0);
    return Container(
      width: width,
      height: 60,
      foregroundDecoration: selected
          ? BoxDecoration(border: Border.all(color: context.surfaces.accent, width: 2.5))
          : null,
      alignment: Alignment.center,
      child: AspectRatio(
        aspectRatio: aspect ?? 1,
        child: CustomPaint(painter: EditedPhotoPainter(photo: small, edit: shown)),
      ),
    );
  }

  Widget _adjust() {
    final value = _edit.valueOf(_adjustment);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _slider(
          label: _adjustment.label,
          value: value,
          min: _adjustment.oneSided ? 0 : -1,
          onChanged: (v) => setState(
            // Snaps to nothing near the middle.
            () => _edit = _edit.withAdjustment(_adjustment, v.abs() < 0.03 ? 0 : v),
          ),
        ),
        _strip(
          height: _labelled(40),
          children: [
            for (final a in Adjustment.values)
              _Choice(
                label: a.label,
                selected: a == _adjustment,
                changed: _edit.valueOf(a) != 0,
                width: 76,
                onTap: () => setState(() => _adjustment = a),
                child: SizedBox(height: 32, child: Icon(_icons[a], size: 24)),
              ),
          ],
        ),
      ],
    );
  }

  Widget _crop(EditorPhoto photo) {
    final aspect = _aspect();
    final ideas = _ideas ??= suggestCrops(
      turnSample(photo.sample, _edit),
      shape: aspect,
      faces: [for (final f in _faces) placeAfterTurning(f, _edit, aspect: aspect)],
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _slider(
          label: 'Straighten',
          value: _edit.straighten,
          min: -30,
          max: 30,
          shownAs: 1,
          unit: '°',
          onChanged: (v) => setState(
            () => _show(_edit.withStraighten(v.abs() < 0.4 ? 0 : v)),
          ),
        ),
        if (ideas.isNotEmpty)
          _strip(
            height: _labelled(64),
            children: [
              for (final idea in ideas)
                _Choice(
                  label: idea.name,
                  hint: 'Smart crop',
                  selected: _edit.crop == idea.crop,
                  onTap: () {
                    _change(_edit.withCrop(idea.crop));
                    setState(() => _shape = null);
                  },
                  child: _thumb(
                    photo,
                    _edit.withCrop(idea.crop),
                    _edit.crop == idea.crop,
                    aspect: aspect * idea.crop.width / idea.crop.height,
                  ),
                ),
            ],
          ),
        _strip(
          height: 52,
          children: [
            IconButton(
              tooltip: 'Turn',
              color: Colors.white,
              icon: const Icon(Icons.rotate_90_degrees_cw_outlined),
              onPressed: () {
                _change(_edit.turned());
                setState(() => _shape = null);
              },
            ),
            IconButton(
              tooltip: 'Mirror',
              color: Colors.white,
              icon: const Icon(Icons.flip_rounded),
              onPressed: () => _change(_edit.flipped()),
            ),
            for (final (label, shape) in _shapes)
              _Pill(
                label: label,
                selected: _shape == shape,
                onTap: () {
                  setState(() => _shape = shape);
                  final ratio = _ratio;
                  if (ratio != null) _change(_edit.withCrop(cropOfRatio(_edit.crop, ratio)));
                },
              ),
          ],
        ),
      ],
    );
  }

  Widget _colors() {
    final now = _edit.mix[_band] ?? const BandShift();
    Widget one(String name, double value, BandShift Function(double) next) => Row(
          children: [
            Padding(
              padding: const EdgeInsets.only(left: AppSpacing.md),
              child: SizedBox(
                width: MediaQuery.textScalerOf(context).scale(64),
                child: Text(name, style: Theme.of(context).textTheme.labelMedium),
              ),
            ),
            Expanded(
              child: _slider(
                label: '${_band.label} $name',
                value: value,
                min: -1,
                onChanged: (v) => setState(
                  () => _edit = _edit.withBand(_band, next(v.abs() < 0.03 ? 0 : v)),
                ),
              ),
            ),
          ],
        );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DefaultTextStyle.merge(
          style: const TextStyle(color: Colors.white),
          child: Column(
            children: [
              one(
                'Hue',
                now.hue,
                (v) => BandShift(hue: v, saturation: now.saturation, light: now.light),
              ),
              one(
                'Strength',
                now.saturation,
                (v) => BandShift(hue: now.hue, saturation: v, light: now.light),
              ),
              one(
                'Light',
                now.light,
                (v) => BandShift(hue: now.hue, saturation: now.saturation, light: v),
              ),
            ],
          ),
        ),
        _strip(
          height: 48,
          children: [
            for (final band in ColorBand.values)
              _Dot(
                label: band.label,
                color: Color(band.color),
                selected: band == _band,
                changed: !(_edit.mix[band] ?? const BandShift()).isNone,
                onTap: () => setState(() => _band = band),
              ),
          ],
        ),
      ],
    );
  }

  Widget _effects() {
    final date = dateStamp(DateTime.fromMillisecondsSinceEpoch(widget.file.dateModifiedMs));
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 48,
          child: _edit.leak == null
              ? null
              : _slider(
                  label: 'Light leak strength',
                  value: _edit.leakStrength,
                  min: 0,
                  onChanged: (v) => setState(() => _edit = _edit.withLeakStrength(v)),
                ),
        ),
        _strip(
          height: 44,
          children: [
            for (final leak in LightLeak.values)
              _Pill(
                label: leak.label,
                icon: Icons.flare_rounded,
                selected: _edit.leak == leak,
                onTap: () => _change(_edit.withLeak(_edit.leak == leak ? null : leak)),
              ),
          ],
        ),
        _strip(
          height: 44,
          children: [
            _Pill(
              label: 'Dust',
              icon: Icons.grain_rounded,
              selected: _edit.dust,
              onTap: () => _change(_edit.withDust(!_edit.dust)),
            ),
            _Pill(
              label: 'Date',
              icon: Icons.calendar_today_outlined,
              selected: _edit.stamp != null,
              onTap: () => _change(_edit.withStamp(_edit.stamp == null ? date : null)),
            ),
            for (final frame in PhotoFrame.values)
              _Pill(
                label: frame.label,
                selected: _edit.frame == frame,
                onTap: () => _change(_edit.withFrame(frame)),
              ),
          ],
        ),
      ],
    );
  }

  void _startBlur(BlurShape? shape) {
    if (shape == null) {
      _change(_edit.withBlur(null));
      return;
    }
    // Starts on a face if there is one.
    final face = _faces.isEmpty ? null : _faces.first;
    _change(
      _edit.withBlur(
        PhotoBlur(
          shape: shape,
          center: _edit.blur?.center ?? face?.center ?? const Offset(0.5, 0.5),
          size: shape == BlurShape.around ? 0.4 : 0.25,
          strength: _edit.blur?.strength ?? 0.6,
          upright: _edit.turns.isOdd,
        ),
      ),
    );
  }

  Widget _blur() {
    final blur = _edit.blur;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 48,
          child: blur == null
              ? Center(
                  child: Text(
                    'Keep one part sharp and soften the rest',
                    style:
                        Theme.of(context).textTheme.labelMedium!.copyWith(color: Colors.white70),
                  ),
                )
              : _slider(
                  label: 'Blur strength',
                  value: blur.strength,
                  min: 0,
                  onChanged: (v) =>
                      setState(() => _edit = _edit.withBlur(_edit.blur!.copyWith(strength: v))),
                ),
        ),
        _strip(
          height: 44,
          children: [
            for (final (label, shape) in const [
              ('No blur', null),
              ('Around', BlurShape.around),
              ('Line', BlurShape.line),
            ])
              _Pill(
                label: label,
                selected: blur?.shape == shape,
                onTap: () => _startBlur(shape),
              ),
          ],
        ),
      ],
    );
  }

  Widget _inkStrip(int selected, ValueChanged<int> onTap) => _strip(
        height: 48,
        children: [
          for (final (name, color) in _inks)
            _Dot(
              label: name,
              color: Color(color),
              selected: color == selected,
              onTap: () => onTap(color),
            ),
        ],
      );

  Widget _text() {
    final chosen = _chosen;
    final text = chosen == null ? null : _edit.texts[chosen];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (text != null) ...[
          _inkStrip(text.color, (c) => _changeText(text.copyWith(color: c))),
          _strip(
            height: 44,
            children: [
              for (final look in TextLook.values)
                _Pill(
                  label: look.label,
                  selected: look == text.look,
                  onTap: () => _changeText(text.copyWith(look: look)),
                ),
              const SizedBox(width: AppSpacing.sm),
              for (final font in TextFont.values)
                _Pill(
                  label: font.label,
                  selected: font == text.font,
                  onTap: () => _changeText(text.copyWith(font: font)),
                ),
            ],
          ),
        ],
        _strip(
          height: 52,
          children: [
            _Pill(
              label: 'Add text',
              icon: Icons.add_rounded,
              selected: false,
              onTap: () => unawaited(_newText()),
            ),
            if (text != null) ...[
              IconButton(
                tooltip: 'Change text',
                color: Colors.white,
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => unawaited(_editText()),
              ),
              IconButton(
                tooltip: 'Remove text',
                color: Colors.white,
                icon: const Icon(Icons.delete_outline_rounded),
                onPressed: () {
                  _change(_edit.withTexts([..._edit.texts]..removeAt(chosen!)));
                  setState(() => _chosen = null);
                },
              ),
            ],
            for (final emoji in _emoji)
              InkWell(
                onTap: () => _addText(
                  PhotoText(
                    text: emoji,
                    place: _edit.crop.center,
                    size: 0.18,
                    look: TextLook.plain,
                  ),
                ),
                child: SizedBox(
                  width: 44,
                  child: Center(
                    child: Text(
                      emoji,
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(fontSize: 26),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _draw() => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 48,
            child: _brush == Brush.eraser
                ? null
                : Row(
                    children: [
                      const SizedBox(width: AppSpacing.md),
                      const Icon(Icons.line_weight_rounded, size: 20, color: Colors.white70),
                      Expanded(
                        child: Slider(
                          value: _brushWidth,
                          min: 0.005,
                          max: 0.05,
                          semanticFormatterCallback: (v) => 'Line width ${(v * 1000).round()}',
                          onChanged: (v) => setState(() => _brushWidth = v),
                        ),
                      ),
                    ],
                  ),
          ),
          if (_brush == Brush.pen || _brush == Brush.marker)
            _inkStrip(_ink, (c) => setState(() => _ink = c)),
          _strip(
            height: 44,
            children: [
              for (final brush in Brush.values)
                _Pill(
                  label: brush.label,
                  icon: _brushIcons[brush],
                  selected: brush == _brush,
                  onTap: () => setState(() => _brush = brush),
                ),
            ],
          ),
        ],
      );
}

/// A colour to choose.
class _Dot extends StatelessWidget {
  const _Dot({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
    this.changed = false,
  });

  final String label;
  final Color color;
  final bool selected;
  final bool changed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkResponse(
          onTap: onTap,
          radius: 24,
          child: SizedBox(
            width: 46,
            child: Center(
              child: Container(
                width: selected ? 34 : 26,
                height: selected ? 34 : 26,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? Colors.white : Colors.white38,
                    width: selected ? 3 : 1,
                  ),
                ),
                child: changed
                    ? const Icon(Icons.circle, size: 8, color: Color(0xDD000000))
                    : null,
              ),
            ),
          ),
        ),
      );
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.selected, required this.onTap, this.icon});

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final color = selected ? surfaces.onAccent : Colors.white;
    return Semantics(
      button: true,
      selected: selected,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 5),
        child: Material(
          color: selected ? surfaces.accent : const Color(0xFF262626),
          borderRadius: AppSpacing.borderRadiusPill,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 18, color: color),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    label,
                    style: Theme.of(context).textTheme.labelMedium!.copyWith(color: color),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A picture or icon with its name below.
class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.child,
    this.width,
    this.hint,
    this.changed = false,
  });

  final String label;
  final String? hint;
  final bool selected;

  /// Marks an adjustment that has been moved.
  final bool changed;
  final double? width;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final accent = context.surfaces.accent;
    final color = selected || changed ? accent : Colors.white;
    return Semantics(
      button: true,
      selected: selected,
      hint: hint,
      child: InkWell(
        onTap: onTap,
        child: Container(
          width: width,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: IconTheme.merge(
            data: IconThemeData(color: color),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                child,
                const SizedBox(height: 3),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelSmall!.copyWith(color: color),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
