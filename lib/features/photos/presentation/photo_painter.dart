import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../domain/photo_edit.dart';
import 'photo_layers.dart';

/// Draws a photo with its edits. PhotoEditor.kt does the same in full size when saving, so
/// a change to the order or the numbers here has to be made there too.
class EditedPhotoPainter extends CustomPainter {
  const EditedPhotoPainter({required this.photo, required this.edit, this.noise, this.tone});

  final ui.Image photo;
  final PhotoEdit edit;

  /// Repeated over the photo as film grain. Left out for small previews.
  final ui.Image? noise;

  /// Shader for highlights, shadows, sharpness and single colours. Left out like [noise].
  final ui.FragmentProgram? tone;

  static const int noiseEdge = 256;
  static const int _noiseAlpha = 90;
  static const double _grainAcross = 1400;

  @override
  void paint(Canvas canvas, Size size) {
    final width = photo.width.toDouble(), height = photo.height.toDouble();
    final original = Size(width, height);
    final frame = photoRect(size, edit, original);
    if (edit.frame != PhotoFrame.none) {
      canvas.drawRect(Offset.zero & size, Paint()..color = Color(edit.frame.color));
    }

    final paint = Paint()
      ..filterQuality = FilterQuality.medium
      ..colorFilter = ColorFilter.matrix(edit.matrix);
    canvas
      ..save()
      ..clipRect(frame)
      ..transform(photoToScreen(edit, original, frame).storage);
    final values = edit.tone;
    final program = tone;
    if (program == null || values.isEmpty) {
      canvas.drawImage(photo, Offset.zero, paint);
    } else {
      final shader = program.fragmentShader()
        ..setFloat(0, width)
        ..setFloat(1, height);
      for (var i = 0; i < 4; i++) {
        shader.setFloat(2 + i, values[i]);
      }
      for (var i = 0; i < 24; i++) {
        // Three numbers for each colour, in groups of four.
        shader.setFloat(6 + i ~/ 3 * 4 + i % 3, values[4 + i]);
      }
      shader.setImageSampler(0, photo);
      canvas.drawRect(Offset.zero & original, paint..shader = shader);
    }
    canvas.restore();

    if (edit.vignette > 0) {
      const clear = Color(0x00000000);
      canvas.drawRect(
        frame,
        Paint()
          ..shader = ui.Gradient.radial(
            frame.center,
            (frame.bottomRight - frame.topLeft).distance / 2,
            [clear, clear, Color.fromARGB((edit.vignette * 200).round(), 0, 0, 0)],
            const [0, 0.45, 1],
          ),
      );
    }
    final grain = noise;
    if (grain != null && edit.grain > 0) {
      final scale = frame.longestSide / _grainAcross;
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
    if (edit.hasOverlay) paintOverPhoto(canvas, size, edit, original);
  }

  @override
  bool shouldRepaint(EditedPhotoPainter old) =>
      old.photo != photo || old.edit != edit || old.noise != noise || old.tone != tone;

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

/// A box around the chosen words, or where the photo stays sharp.
class GuidePainter extends CustomPainter {
  const GuidePainter({required this.edit, required this.photo, required this.color, this.text});

  final PhotoEdit edit;
  final Size photo;
  final Color color;
  final PhotoText? text;

  @override
  void paint(Canvas canvas, Size size) {
    final shown = photoRect(size, edit, photo);
    final chosen = text, blur = edit.blur;
    final path = Path();
    if (chosen != null) {
      path.addPolygon(textCorners(chosen, edit, shown), true);
    } else if (blur != null) {
      final center = Offset(blur.center.dx * photo.width, blur.center.dy * photo.height);
      final reach = blur.size * photo.shortestSide;
      final Path onPhoto;
      if (blur.shape == BlurShape.around) {
        onPhoto = Path()..addOval(Rect.fromCircle(center: center, radius: reach));
      } else {
        final far = photo.longestSide * 2, near = reach * 0.8;
        onPhoto = Path()
          ..addRect(
            Rect.fromCenter(
              center: center,
              width: blur.upright ? near * 2 : far,
              height: blur.upright ? far : near * 2,
            ),
          );
      }
      path.addPath(
        onPhoto,
        Offset.zero,
        matrix4: photoToScreen(edit, photo, shown).storage,
      );
      canvas.clipRect(shown);
    }
    canvas
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = const Color(0x66000000),
      )
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = color,
      );
  }

  @override
  bool shouldRepaint(GuidePainter old) =>
      old.edit != edit || old.text != text || old.color != color;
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
