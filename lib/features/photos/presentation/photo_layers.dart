import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../domain/photo_edit.dart';

/// Where the photo itself is inside a picture of [size], next to its frame.
Rect photoRect(Size size, PhotoEdit edit, Size photo) {
  final cropped = edit.croppedSize(photo);
  final side = cropped.shortestSide;
  final scale = size.width / edit.resultSize(photo).width;
  final scaleY = size.height / edit.resultSize(photo).height;
  return Rect.fromLTWH(
    edit.frame.left * side * scale,
    edit.frame.top * side * scaleY,
    cropped.width * scale,
    cropped.height * scaleY,
  );
}

/// Moves pixels of the photo as it was taken to where they are shown. PhotoEditor.kt uses
/// the same steps in the same order.
Matrix4 photoToScreen(PhotoEdit edit, Size photo, Rect shown) {
  final turned = edit.turnedSize(photo);
  final cover = edit.coverScale(turned.width / turned.height);
  Matrix4 scale(double x, double y) => Matrix4.diagonal3Values(x, y, 1);
  Matrix4 move(double x, double y) => Matrix4.translationValues(x, y, 0);
  return move(shown.left, shown.top)
    ..multiply(
      scale(
        shown.width / (edit.crop.width * turned.width),
        shown.height / (edit.crop.height * turned.height),
      ),
    )
    ..multiply(
      move(
        turned.width * (0.5 - edit.crop.left),
        turned.height * (0.5 - edit.crop.top),
      ),
    )
    ..multiply(Matrix4.rotationZ(edit.straighten * math.pi / 180))
    ..multiply(scale(edit.mirrored ? -cover : cover, cover))
    ..multiply(Matrix4.rotationZ(edit.turns * math.pi / 2))
    ..multiply(move(-photo.width / 2, -photo.height / 2));
}

/// The place on the photo as it was taken, in fractions, under a point on screen.
Offset pointOnPhoto(Offset at, PhotoEdit edit, Size photo, Rect shown) {
  final p = MatrixUtils.transformPoint(
    Matrix4.inverted(photoToScreen(edit, photo, shown)),
    at,
  );
  return Offset(p.dx / photo.width, p.dy / photo.height);
}

/// The place in fractions of the turned photo, which words are placed by, and back.
Offset pointInFrame(Offset at, PhotoEdit edit, Rect shown) => Offset(
      edit.crop.left + (at.dx - shown.left) / shown.width * edit.crop.width,
      edit.crop.top + (at.dy - shown.top) / shown.height * edit.crop.height,
    );
Offset pointFromFrame(Offset place, PhotoEdit edit, Rect shown) => Offset(
      shown.left + (place.dx - edit.crop.left) / edit.crop.width * shown.width,
      shown.top + (place.dy - edit.crop.top) / edit.crop.height * shown.height,
    );

/// Shortest side of the whole, uncropped photo in screen points.
double _unit(PhotoEdit edit, Rect shown) =>
    math.min(shown.width / edit.crop.width, shown.height / edit.crop.height);

bool changesPhoto(PhotoEdit edit) =>
    edit.blur != null || edit.strokes.any((s) => s.brush == Brush.hide);

/// The blurred background and hidden places, see-through elsewhere, over a photo at the
/// canvas origin. [blocks] is the photo in very few pixels.
void paintOntoPhoto(Canvas canvas, ui.Image photo, ui.Image blocks, PhotoEdit edit) {
  final size = Size(photo.width.toDouble(), photo.height.toDouble());
  final frame = Offset.zero & size;
  canvas
    ..save()
    ..clipRect(frame);
  final blur = edit.blur;
  if (blur != null && blur.strength > 0) {
    final sigma = blur.strength * size.longestSide * 0.012;
    final center = Offset(blur.center.dx * size.width, blur.center.dy * size.height);
    final reach = blur.size * size.shortestSide * 1.4;
    const solid = Color(0xFF000000), clear = Color(0x00000000);
    final ui.Shader mask;
    if (blur.shape == BlurShape.around) {
      mask = ui.Gradient.radial(center, reach, const [clear, clear, solid], const [0, 0.55, 1]);
    } else {
      final across = blur.upright ? Offset(reach, 0) : Offset(0, reach);
      mask = ui.Gradient.linear(
        center - across,
        center + across,
        const [solid, clear, clear, solid],
        const [0, 0.25, 0.75, 1],
      );
    }
    canvas
      ..saveLayer(frame, Paint())
      ..drawImage(
        photo,
        Offset.zero,
        Paint()
          ..imageFilter =
              ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma, tileMode: TileMode.clamp),
      )
      ..drawRect(
        frame,
        Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = mask,
      )
      ..restore();
  }
  final hidden = edit.strokes.where((s) => s.brush == Brush.hide).toList();
  if (hidden.isNotEmpty) {
    canvas.saveLayer(frame, Paint());
    for (final stroke in hidden) {
      _paintStroke(canvas, stroke, size, const Color(0xFF000000));
    }
    canvas
      ..drawImageRect(
        blocks,
        Offset.zero & Size(blocks.width.toDouble(), blocks.height.toDouble()),
        frame,
        Paint()
          ..blendMode = BlendMode.srcIn
          ..filterQuality = FilterQuality.none,
      )
      ..restore();
  }
  canvas.restore();
}

void _paintStroke(Canvas canvas, Stroke stroke, Size photo, Color color) {
  final points = [
    for (final p in stroke.points) Offset(p.dx * photo.width, p.dy * photo.height),
  ];
  if (points.isEmpty) return;
  final paint = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..strokeWidth = stroke.width * photo.shortestSide;
  if (points.length == 1) {
    canvas.drawCircle(points.first, paint.strokeWidth / 2, Paint()..color = color);
    return;
  }
  final path = Path()..moveTo(points.first.dx, points.first.dy);
  for (var i = 1; i < points.length - 1; i++) {
    final middle = (points[i] + points[i + 1]) / 2;
    path.quadraticBezierTo(points[i].dx, points[i].dy, middle.dx, middle.dy);
  }
  path.lineTo(points.last.dx, points.last.dy);
  canvas.drawPath(path, paint);
}

/// Everything on top of the photo. The preview and the saved copy both come from here.
void paintOverPhoto(Canvas canvas, Size size, PhotoEdit edit, Size photo) {
  final shown = photoRect(size, edit, photo);
  canvas
    ..save()
    ..clipRect(shown);
  final leak = edit.leak;
  if (leak != null) _paintLeak(canvas, shown, leak, edit.leakStrength);
  if (edit.dust) _paintDust(canvas, shown);
  final lines = edit.strokes.where((s) => s.brush != Brush.hide);
  if (lines.isNotEmpty) {
    canvas
      ..save()
      ..transform(photoToScreen(edit, photo, shown).storage);
    for (final stroke in lines) {
      _paintStroke(
        canvas,
        stroke,
        photo,
        Color(stroke.color).withValues(alpha: stroke.brush == Brush.marker ? 0.45 : 1),
      );
    }
    canvas.restore();
  }
  final stamp = edit.stamp;
  if (stamp != null) {
    final letters = shown.shortestSide * 0.045;
    final painter = TextPainter(
      text: TextSpan(
        text: stamp,
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: letters,
          fontWeight: FontWeight.w700,
          color: const Color(0xFFFFA040),
          shadows: [Shadow(color: const Color(0xCCFF4A00), blurRadius: letters * 0.35)],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter
      ..paint(
        canvas,
        shown.bottomRight -
            Offset(painter.width + shown.shortestSide * 0.05,
                painter.height + shown.shortestSide * 0.04),
      )
      ..dispose();
  }
  canvas.restore();
  if (edit.frame == PhotoFrame.film) _paintFilmHoles(canvas, size, shown);
  for (final text in edit.texts) {
    _paintText(canvas, text, edit, shown);
  }
}

void _paintLeak(Canvas canvas, Rect r, LightLeak leak, double strength) {
  Color c(int rgb, double alpha) => Color(rgb).withValues(alpha: alpha * strength);
  Offset at(double x, double y) => Offset(r.left + x * r.width, r.top + y * r.height);
  void radial(Offset center, double radius, List<Color> colors, List<double> stops) =>
      canvas.drawRect(
        r,
        Paint()..shader = ui.Gradient.radial(center, radius * r.longestSide, colors, stops),
      );
  void linear(Offset from, Offset to, List<Color> colors, List<double> stops) => canvas.drawRect(
        r,
        Paint()..shader = ui.Gradient.linear(from, to, colors, stops),
      );
  switch (leak) {
    case LightLeak.sunset:
      radial(
        at(-0.05, 0.35), 0.75,
        [c(0xFFFFE2A0, 0.95), c(0xFFFF8A3C, 0.7), c(0xFFFF3D2E, 0.28), c(0xFFFF3D2E, 0)],
        const [0, 0.3, 0.65, 1],
      );
    case LightLeak.flare:
      radial(
        at(0.92, 0.04), 0.7,
        [c(0xFFFFFFFF, 1), c(0xFFFFF0B8, 0.75), c(0xFFFFB060, 0.3), c(0xFFFF8040, 0)],
        const [0, 0.16, 0.5, 1],
      );
      for (final (x, y, size, color) in const [
        (0.62, 0.34, 0.035, 0xFFFFD080),
        (0.45, 0.52, 0.06, 0xFFFF9A70),
        (0.24, 0.76, 0.09, 0xFF9AD0FF),
      ]) {
        canvas.drawCircle(at(x, y), size * r.longestSide, Paint()..color = c(color, 0.18));
      }
    case LightLeak.edge:
      linear(
        at(1, 0.4), at(0.45, 0.6),
        [c(0xFFFFD27A, 0.95), c(0xFFFF5A28, 0.75), c(0xFFD81E3C, 0.3), c(0xFFD81E3C, 0)],
        const [0, 0.22, 0.6, 1],
      );
      linear(
        at(0, 1), at(0.12, 0.7),
        [c(0xFFFF7A30, 0.6), c(0xFFFF7A30, 0)],
        const [0, 1],
      );
    case LightLeak.rainbow:
      linear(
        at(0.1, 0), at(0.9, 1),
        [
          c(0xFFFF4060, 0),
          c(0xFFFF4060, 0.4),
          c(0xFFFFC040, 0.42),
          c(0xFF50E080, 0.36),
          c(0xFF40A0FF, 0.4),
          c(0xFFA050FF, 0.38),
          c(0xFFA050FF, 0),
        ],
        const [0.3, 0.4, 0.46, 0.52, 0.58, 0.64, 0.74],
      );
  }
}

/// Specks and scratches, always in the same places.
void _paintDust(Canvas canvas, Rect r) {
  final random = math.Random(11);
  final unit = r.longestSide / 1000;
  Offset spot() =>
      Offset(r.left + random.nextDouble() * r.width, r.top + random.nextDouble() * r.height);
  Color white(double least, double more) =>
      Colors.white.withValues(alpha: least + more * random.nextDouble());
  for (var i = 0; i < 90; i++) {
    canvas.drawCircle(
      spot(),
      unit * (0.6 + 1.8 * math.pow(random.nextDouble(), 3)),
      Paint()..color = white(0.25, 0.5),
    );
  }
  Paint thin(double width, Color color) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = unit * width
    ..color = color;
  for (var i = 0; i < 9; i++) {
    final from = spot();
    Offset near(double by) => Offset(
          (random.nextDouble() - 0.5) * by * unit,
          (random.nextDouble() - 0.5) * by * unit,
        );
    final bend = from + near(60), to = bend + near(50);
    canvas.drawPath(
      Path()
        ..moveTo(from.dx, from.dy)
        ..quadraticBezierTo(bend.dx, bend.dy, to.dx, to.dy),
      thin(1, white(0.3, 0.35)),
    );
  }
  for (var i = 0; i < 3; i++) {
    final x = r.left + random.nextDouble() * r.width;
    canvas.drawLine(Offset(x, r.top), Offset(x + 3 * unit, r.bottom), thin(0.7, white(0.12, 0.2)));
  }
}

void _paintFilmHoles(Canvas canvas, Size size, Rect shown) {
  final band = shown.top;
  final height = band * 0.42, width = height * 0.72;
  final count = math.max(4, (size.width / (width * 2.1)).round());
  final paint = Paint()..color = const Color(0xFFEDE6DA);
  for (var i = 0; i < count; i++) {
    final x = size.width * (i + 0.5) / count;
    for (final y in [band / 2, size.height - band / 2]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(x, y), width: width, height: height),
          Radius.circular(width * 0.22),
        ),
        paint,
      );
    }
  }
}

TextPainter _layOut(PhotoText text, double letters, {Paint? outline}) {
  final light = Color(text.color).computeLuminance() > 0.45;
  final color = text.look == TextLook.boxed
      ? (light ? const Color(0xFF141414) : Colors.white)
      : Color(text.color);
  return TextPainter(
    text: TextSpan(
      text: text.text,
      style: TextStyle(
        fontFamily: text.font.family,
        fontSize: letters,
        height: 1.2,
        fontWeight: FontWeight.w700,
        color: outline == null ? color : null,
        foreground: outline,
        shadows: text.look == TextLook.shadow
            ? [
                Shadow(
                  color: const Color(0x99000000),
                  blurRadius: letters * 0.12,
                  offset: Offset(0, letters * 0.04),
                ),
              ]
            : null,
      ),
    ),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
  )..layout();
}

void _paintText(Canvas canvas, PhotoText text, PhotoEdit edit, Rect shown) {
  final letters = text.size * _unit(edit, shown);
  final painter = _layOut(text, letters);
  final middle = pointFromFrame(text.place, edit, shown);
  final corner = Offset(-painter.width / 2, -painter.height / 2);
  canvas
    ..save()
    ..translate(middle.dx, middle.dy)
    ..rotate(text.angle);
  if (text.look == TextLook.boxed) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        (corner & painter.size).inflate(letters * 0.18),
        Radius.circular(letters * 0.25),
      ),
      Paint()..color = Color(text.color),
    );
  } else if (text.look == TextLook.outline) {
    final light = Color(text.color).computeLuminance() > 0.45;
    _layOut(
      text,
      letters,
      outline: Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = letters * 0.14
        ..color = light ? const Color(0xFF101010) : Colors.white,
    )
      ..paint(canvas, corner)
      ..dispose();
  }
  painter
    ..paint(canvas, corner)
    ..dispose();
  canvas.restore();
}

/// Corners of the box around [text] on screen, a little larger than the words.
List<Offset> textCorners(PhotoText text, PhotoEdit edit, Rect shown) {
  final letters = text.size * _unit(edit, shown);
  final painter = _layOut(text, letters);
  final box = Rect.fromCenter(
    center: Offset.zero,
    width: painter.width + letters * 0.5,
    height: painter.height + letters * 0.4,
  );
  painter.dispose();
  final middle = pointFromFrame(text.place, edit, shown);
  final c = math.cos(text.angle), s = math.sin(text.angle);
  return [
    for (final p in [box.topLeft, box.topRight, box.bottomRight, box.bottomLeft])
      middle + Offset(p.dx * c - p.dy * s, p.dx * s + p.dy * c),
  ];
}

/// The topmost text under a finger, or null.
int? textAt(Offset at, PhotoEdit edit, Rect shown) {
  for (var i = edit.texts.length - 1; i >= 0; i--) {
    final text = edit.texts[i];
    final box = textCorners(text, edit, shown);
    final from = at - pointFromFrame(text.place, edit, shown);
    final c = math.cos(-text.angle), s = math.sin(-text.angle);
    final x = from.dx * c - from.dy * s, y = from.dx * s + from.dy * c;
    // At least as large as a fingertip.
    final w = math.max(24, (box[1] - box[0]).distance / 2);
    final h = math.max(24, (box[3] - box[0]).distance / 2);
    if (x.abs() <= w && y.abs() <= h) return i;
  }
  return null;
}

/// The photo with its blurred background and hidden places.
ui.Image bakePhoto(ui.Image photo, ui.Image blocks, PhotoEdit edit) {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..drawImage(photo, Offset.zero, Paint());
  paintOntoPhoto(canvas, photo, blocks, edit);
  final picture = recorder.endRecording();
  final result = picture.toImageSync(photo.width, photo.height);
  picture.dispose();
  return result;
}

/// PNG pictures PhotoEditor.kt puts under and over the full-size photo. Null when not needed.
typedef SaveLayers = ({Uint8List? onto, Uint8List? over});

Future<SaveLayers> drawSaveLayers({
  required ui.Image photo,
  required ui.Image blocks,
  required PhotoEdit edit,
  required int longestSide,
}) async {
  Future<Uint8List> png(int width, int height, void Function(Canvas) paint) async {
    final recorder = ui.PictureRecorder();
    paint(Canvas(recorder));
    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    picture.dispose();
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } finally {
      image.dispose();
    }
  }

  final size = Size(photo.width.toDouble(), photo.height.toDouble());
  final result = edit.resultSize(size);
  // The photo in full size, less what is cropped away. Larger than 4096 may not be drawable.
  final scale = math.min(
    math.max(longestSide / size.longestSide, 1),
    4096 / result.longestSide,
  );
  final over = result * scale.toDouble();
  return (
    onto: changesPhoto(edit)
        ? await png(photo.width, photo.height, (c) => paintOntoPhoto(c, photo, blocks, edit))
        : null,
    over: edit.hasOverlay
        ? await png(
            math.max(1, over.width.round()),
            math.max(1, over.height.round()),
            (c) => paintOverPhoto(
              c,
              Size(over.width.round().toDouble(), over.height.round().toDouble()),
              edit,
              size,
            ),
          )
        : null,
  );
}
