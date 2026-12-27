import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../domain/photo_edit.dart';

/// Draws a photo with its edits. PhotoEditor.kt does the same in full size when saving, so
/// a change to the order or the numbers here has to be made there too.
class EditedPhotoPainter extends CustomPainter {
  const EditedPhotoPainter({required this.photo, required this.edit, this.noise});

  final ui.Image photo;
  final PhotoEdit edit;

  /// Repeated over the photo as film grain. Left out for small previews.
  final ui.Image? noise;

  static const int noiseEdge = 256;
  static const int _noiseAlpha = 90;
  static const double _grainAcross = 1400;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = Offset.zero & size;
    final crop = edit.crop;
    final width = photo.width.toDouble(), height = photo.height.toDouble();
    final turned = edit.turnedSize(Size(width, height));

    canvas
      ..save()
      ..clipRect(frame)
      ..scale(size.width / (crop.width * turned.width), size.height / (crop.height * turned.height))
      ..translate(-crop.left * turned.width, -crop.top * turned.height)
      ..translate(turned.width / 2, turned.height / 2);
    if (edit.mirrored) canvas.scale(-1, 1);
    canvas
      ..rotate(edit.turns * math.pi / 2)
      ..translate(-width / 2, -height / 2)
      ..drawImage(
        photo,
        Offset.zero,
        Paint()
          ..filterQuality = FilterQuality.medium
          ..colorFilter = ColorFilter.matrix(edit.matrix),
      )
      ..restore();

    if (edit.vignette > 0) {
      const clear = Color(0x00000000);
      canvas.drawRect(
        frame,
        Paint()
          ..shader = ui.Gradient.radial(
            frame.center,
            frame.size.bottomRight(Offset.zero).distance / 2,
            [clear, clear, Color.fromARGB((edit.vignette * 200).round(), 0, 0, 0)],
            const [0, 0.45, 1],
          ),
      );
    }
    final grain = noise;
    if (grain != null && edit.grain > 0) {
      final scale = size.longestSide / _grainAcross;
      canvas.drawRect(
        frame,
        Paint()
          ..color = Colors.black.withValues(alpha: edit.grain)
          ..shader = ImageShader(
            grain,
            TileMode.repeated,
            TileMode.repeated,
            Matrix4.diagonal3Values(scale, scale, 1).storage,
            filterQuality: FilterQuality.low,
          ),
      );
    }
  }

  @override
  bool shouldRepaint(EditedPhotoPainter old) =>
      old.photo != photo || old.edit != edit || old.noise != noise;

  static Uint8List noisePixels() {
    final random = math.Random(7);
    final pixels = Uint8List(noiseEdge * noiseEdge * 4);
    for (var i = 0; i < pixels.length; i += 4) {
      final alpha = random.nextInt(_noiseAlpha);
      // Colour is stored already multiplied by its alpha.
      final gray = random.nextBool() ? alpha : 0;
      pixels
        ..[i] = gray
        ..[i + 1] = gray
        ..[i + 2] = gray
        ..[i + 3] = alpha;
    }
    return pixels;
  }
}

/// The crop frame, with the rest of the photo dimmed and lines on the thirds.
class CropFramePainter extends CustomPainter {
  const CropFramePainter({required this.crop, required this.color});

  final Rect crop;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTRB(
      crop.left * size.width,
      crop.top * size.height,
      crop.right * size.width,
      crop.bottom * size.height,
    );
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addRect(r),
      Paint()..color = const Color(0x99000000),
    );
    final thin = Paint()
      ..color = Colors.white54
      ..strokeWidth = 0.7;
    for (final part in const [1 / 3, 2 / 3]) {
      final x = r.left + r.width * part, y = r.top + r.height * part;
      canvas
        ..drawLine(Offset(x, r.top), Offset(x, r.bottom), thin)
        ..drawLine(Offset(r.left, y), Offset(r.right, y), thin);
    }
    canvas.drawRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = Colors.white
        ..strokeWidth = 1.2,
    );
    final corner = Paint()
      ..color = color
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    final arm = math.min(20.0, r.shortestSide / 3);
    for (final (point, dx, dy) in [
      (r.topLeft, 1, 1),
      (r.topRight, -1, 1),
      (r.bottomLeft, 1, -1),
      (r.bottomRight, -1, -1),
    ]) {
      canvas
        ..drawLine(point, point.translate(arm * dx, 0), corner)
        ..drawLine(point, point.translate(0, arm * dy), corner);
    }
  }

  @override
  bool shouldRepaint(CropFramePainter old) => old.crop != crop || old.color != color;
}
