import 'dart:math' as math;
import 'dart:ui' show Offset, Size;

import 'package:flutter/foundation.dart';

/// Colours that can be changed on their own. In the order the shader and PhotoTone.kt use.
enum ColorBand {
  red('Red', 0xFFE5484D),
  orange('Orange', 0xFFF2883A),
  yellow('Yellow', 0xFFF0CF3C),
  green('Green', 0xFF46B05A),
  aqua('Aqua', 0xFF35BDBD),
  blue('Blue', 0xFF3F78E0),
  purple('Purple', 0xFF8A55DB),
  pink('Pink', 0xFFE05AA8);

  const ColorBand(this.label, this.color);
  final String label;
  final int color;
}

/// Change to one colour, each from -1 to 1.
@immutable
class BandShift {
  const BandShift({this.hue = 0, this.saturation = 0, this.light = 0});

  final double hue;
  final double saturation;
  final double light;

  bool get isNone => hue == 0 && saturation == 0 && light == 0;
}

enum BlurShape { around, line }

/// A blurred background. Places are fractions of the photo as it was taken, so turning and
/// cropping leave it where it is; [size] is a fraction of the shortest side.
@immutable
class PhotoBlur {
  const PhotoBlur({
    required this.shape,
    required this.center,
    this.size = 0.4,
    this.strength = 0.6,
    this.upright = false,
  });

  final BlurShape shape;
  final Offset center;
  final double size;
  final double strength;

  /// The sharp line runs along the height of the photo as it was taken.
  final bool upright;

  PhotoBlur copyWith({Offset? center, double? size, double? strength}) => PhotoBlur(
        shape: shape,
        center: center ?? this.center,
        size: size ?? this.size,
        strength: strength ?? this.strength,
        upright: upright,
      );
}

enum Brush {
  pen('Pen'),
  marker('Marker'),

  /// Covers what is under it with large blocks.
  hide('Hide'),
  eraser('Eraser');

  const Brush(this.label);
  final String label;
}

/// A line drawn on the photo, in fractions of the photo as it was taken. [width] is a
/// fraction of the shortest side.
@immutable
class Stroke {
  const Stroke({
    required this.points,
    required this.brush,
    required this.color,
    required this.width,
  });

  final List<Offset> points;
  final Brush brush;
  final int color;
  final double width;

  Stroke to(Offset point) =>
      Stroke(points: [...points, point], brush: brush, color: color, width: width);

  /// Whether [at] touches the line in a photo of [photo] size. [reach] is a fraction of the
  /// shortest side.
  bool touches(Offset at, Size photo, double reach) {
    final far = (reach + width / 2) * photo.shortestSide;
    Offset place(Offset p) => Offset(p.dx * photo.width, p.dy * photo.height);
    final target = place(at);
    for (var i = 0; i < points.length; i++) {
      final a = place(points[math.max(0, i - 1)]), b = place(points[i]);
      final along = b - a;
      final length = along.distanceSquared;
      final t = length == 0
          ? 0.0
          : (((target - a).dx * along.dx + (target - a).dy * along.dy) / length).clamp(0.0, 1.0);
      if ((a + along * t - target).distance <= far) return true;
    }
    return false;
  }
}

enum TextLook {
  shadow('Shadow'),
  outline('Outline'),
  boxed('Label'),
  plain('Plain');

  const TextLook(this.label);
  final String label;
}

enum TextFont {
  sans('Sans', 'sans-serif'),
  serif('Serif', 'serif'),
  mono('Typewriter', 'monospace'),
  hand('Handwritten', 'cursive');

  const TextFont(this.label, this.family);
  final String label;
  final String family;
}

/// Words or an emoji on the photo. [place] is the middle, in fractions of the photo as it is
/// shown before cropping; [size] is the letter height as a fraction of the shortest side.
@immutable
class PhotoText {
  const PhotoText({
    required this.text,
    required this.place,
    this.size = 0.1,
    this.angle = 0,
    this.color = 0xFFFFFFFF,
    this.look = TextLook.shadow,
    this.font = TextFont.sans,
  });

  final String text;
  final Offset place;
  final double size;
  final double angle;
  final int color;
  final TextLook look;
  final TextFont font;

  PhotoText copyWith({
    String? text,
    Offset? place,
    double? size,
    double? angle,
    int? color,
    TextLook? look,
    TextFont? font,
  }) =>
      PhotoText(
        text: text ?? this.text,
        place: place ?? this.place,
        size: size ?? this.size,
        angle: angle ?? this.angle,
        color: color ?? this.color,
        look: look ?? this.look,
        font: font ?? this.font,
      );
}

enum LightLeak {
  sunset('Sunset'),
  flare('Flare'),
  edge('Burn'),
  rainbow('Rainbow');

  const LightLeak(this.label);
  final String label;
}

/// A border around the photo. Margins are fractions of the photo's shortest side.
enum PhotoFrame {
  none('No frame', 0, 0, 0, 0, 0),
  white('White', 0xFFFFFFFF, 0.05, 0.05, 0.05, 0.05),
  black('Black', 0xFF000000, 0.05, 0.05, 0.05, 0.05),
  instant('Instant', 0xFFF7F3EA, 0.06, 0.06, 0.06, 0.22),
  film('Film', 0xFF0E0C0B, 0.02, 0.12, 0.02, 0.12);

  const PhotoFrame(this.label, this.color, this.left, this.top, this.right, this.bottom);
  final String label;
  final int color;
  final double left;
  final double top;
  final double right;
  final double bottom;
}

/// The date as old cameras printed it.
String dateStamp(DateTime at) {
  String two(int v) => (v % 100).toString().padLeft(2, '0');
  return "'${two(at.year)} ${two(at.month)} ${two(at.day)}";
}
