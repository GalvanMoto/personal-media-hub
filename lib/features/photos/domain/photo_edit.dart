import 'dart:math' as math;
import 'dart:ui' show Offset, Rect, Size;

import 'package:flutter/foundation.dart';

import 'photo_extras.dart';

export 'photo_extras.dart';

/// Colour changes as rows of red, green, blue, alpha and offset (0 to 255). Flutter shows
/// them and Android saves them from the same 20 numbers, so the copy looks like the preview.
typedef ColorMatrix = List<double>;

const ColorMatrix identityMatrix = [
  1, 0, 0, 0, 0, //
  0, 1, 0, 0, 0,
  0, 0, 1, 0, 0,
  0, 0, 0, 1, 0,
];

/// [first], followed by [second].
ColorMatrix chain(ColorMatrix first, ColorMatrix second) => [
      for (var row = 0; row < 4; row++)
        for (var col = 0; col < 5; col++)
          [for (var k = 0; k < 4; k++) second[row * 5 + k] * first[k * 5 + col]]
                  .fold<double>(0, (a, b) => a + b) +
              (col == 4 ? second[row * 5 + 4] : 0),
    ];

ColorMatrix blend(ColorMatrix from, ColorMatrix to, double amount) =>
    [for (var i = 0; i < 20; i++) from[i] + (to[i] - from[i]) * amount];

ColorMatrix _gain(double r, double g, double b, [double or = 0, double og = 0, double ob = 0]) =>
    [r, 0, 0, 0, or, 0, g, 0, 0, og, 0, 0, b, 0, ob, 0, 0, 0, 1, 0];

ColorMatrix _saturation(double s) {
  const r = 0.2126, g = 0.7152, b = 0.0722;
  final t = 1 - s;
  return [
    r * t + s, g * t, b * t, 0, 0, //
    r * t, g * t + s, b * t, 0, 0,
    r * t, g * t, b * t + s, 0, 0,
    0, 0, 0, 1, 0,
  ];
}

ColorMatrix _contrast(double c) => _gain(c, c, c, 128 * (1 - c), 128 * (1 - c), 128 * (1 - c));

/// A look built from saturation, contrast, light, and colours added to the bright parts
/// ([gain]) and the dark parts ([lift]).
ColorMatrix _look({
  double saturation = 1,
  double contrast = 1,
  double light = 0,
  (double, double, double) gain = (1, 1, 1),
  (double, double, double) lift = (0, 0, 0),
}) {
  final (gr, gg, gb) = gain;
  final (lr, lg, lb) = lift;
  final base = chain(_saturation(saturation), _contrast(contrast));
  // Lifted darks leave white where it was, so faded looks do not wash out.
  return chain(
    base,
    _gain(
      gr * (1 - lr / 255),
      gg * (1 - lg / 255),
      gb * (1 - lb / 255),
      lr + light,
      lg + light,
      lb + light,
    ),
  );
}

enum FilterGroup {
  vintage('Vintage'),
  film('Film'),
  color('Color'),
  mood('Mood'),
  mono('Black & white');

  const FilterGroup(this.label);
  final String label;
}

@immutable
class PhotoFilter {
  const PhotoFilter(
    this.id,
    this.name,
    this.group,
    this.matrix, {
    this.vignette = 0,
    this.grain = 0,
  });

  final String id;
  final String name;
  final FilterGroup group;
  final ColorMatrix matrix;

  /// Darkened corners and film grain that belong to the look, 0 to 1.
  final double vignette;
  final double grain;
}

/// Every filter, in the order it is shown.
final List<PhotoFilter> photoFilters = List.unmodifiable([
  PhotoFilter(
    'album', 'Album', FilterGroup.vintage,
    _look(saturation: 0.72, contrast: 0.92, gain: (1.06, 0.99, 0.84), lift: (34, 24, 22)),
    vignette: 0.35, grain: 0.3,
  ),
  PhotoFilter(
    'sepia', 'Sepia', FilterGroup.vintage,
    _look(saturation: 0, contrast: 1.02, gain: (1.08, 0.92, 0.72), lift: (18, 10, 2)),
    vignette: 0.35, grain: 0.2,
  ),
  PhotoFilter(
    'seventies', 'Seventies', FilterGroup.vintage,
    _look(saturation: 0.88, contrast: 0.95, gain: (1.12, 0.98, 0.74), lift: (30, 16, 18)),
    vignette: 0.25, grain: 0.35,
  ),
  PhotoFilter(
    'eighties', 'Eighties', FilterGroup.vintage,
    _look(saturation: 1.12, contrast: 0.94, gain: (1.05, 0.95, 1.02), lift: (28, 10, 40)),
    vignette: 0.15, grain: 0.25,
  ),
  PhotoFilter(
    'instant', 'Instant', FilterGroup.vintage,
    _look(saturation: 0.85, contrast: 0.9, light: 6, gain: (1.02, 1.01, 0.92), lift: (20, 28, 34)),
    vignette: 0.3, grain: 0.15,
  ),
  PhotoFilter(
    'postcard', 'Postcard', FilterGroup.vintage,
    _look(saturation: 1.2, contrast: 0.9, gain: (1.06, 1, 0.82), lift: (22, 26, 30)),
    grain: 0.2,
  ),
  PhotoFilter(
    'dusty', 'Dusty', FilterGroup.vintage,
    _look(saturation: 0.5, contrast: 0.86, gain: (1.02, 0.97, 0.88), lift: (46, 40, 36)),
    vignette: 0.2, grain: 0.5,
  ),
  PhotoFilter(
    'rust', 'Rust', FilterGroup.vintage,
    _look(saturation: 0.7, contrast: 1.1, gain: (1.14, 0.9, 0.7), lift: (22, 8, 6)),
    vignette: 0.5, grain: 0.3,
  ),
  PhotoFilter(
    'sunbleached', 'Sun-bleached', FilterGroup.vintage,
    _look(saturation: 0.62, contrast: 0.82, light: 12, gain: (1.05, 1.01, 0.9), lift: (40, 34, 24)),
    grain: 0.15,
  ),
  PhotoFilter(
    'warmfilm', 'Warm film', FilterGroup.film,
    _look(saturation: 1.05, contrast: 1.04, gain: (1.06, 1, 0.9), lift: (10, 6, 8)),
    grain: 0.15,
  ),
  PhotoFilter(
    'coolfilm', 'Cool film', FilterGroup.film,
    _look(saturation: 0.95, contrast: 1.04, gain: (0.95, 1.01, 1.04), lift: (4, 10, 18)),
    grain: 0.15,
  ),
  PhotoFilter(
    'slide', 'Slide', FilterGroup.film,
    _look(saturation: 1.35, contrast: 1.18, gain: (1.02, 1, 1)),
    vignette: 0.15,
  ),
  PhotoFilter(
    'matte', 'Matte', FilterGroup.film,
    _look(saturation: 0.86, contrast: 0.92, lift: (32, 32, 34)),
  ),
  PhotoFilter(
    'portrait', 'Portrait', FilterGroup.film,
    _look(saturation: 0.94, contrast: 0.95, light: 6, gain: (1.04, 1, 0.96), lift: (10, 6, 6)),
  ),
  PhotoFilter(
    'cinema', 'Cinema', FilterGroup.film,
    _look(saturation: 0.9, contrast: 1.12, gain: (1.05, 0.99, 0.88), lift: (0, 12, 22)),
    vignette: 0.3, grain: 0.15,
  ),
  PhotoFilter(
    'crossed', 'Cross', FilterGroup.film,
    _look(saturation: 1.2, contrast: 1.12, gain: (1.04, 1.08, 0.8), lift: (0, 6, 44)),
    vignette: 0.3,
  ),
  PhotoFilter(
    'vivid', 'Vivid', FilterGroup.color,
    _look(saturation: 1.4, contrast: 1.08),
  ),
  PhotoFilter(
    'fresh', 'Fresh', FilterGroup.color,
    _look(saturation: 1.15, contrast: 1.02, light: 8, gain: (0.98, 1.03, 1.02)),
  ),
  PhotoFilter(
    'food', 'Food', FilterGroup.color,
    _look(saturation: 1.28, contrast: 1.06, light: 6, gain: (1.07, 1.01, 0.92)),
  ),
  PhotoFilter(
    'forest', 'Forest', FilterGroup.color,
    _look(saturation: 1.1, contrast: 1.05, gain: (0.94, 1.05, 0.9), lift: (0, 8, 4)),
  ),
  PhotoFilter(
    'ocean', 'Ocean', FilterGroup.color,
    _look(saturation: 1.15, contrast: 1.04, gain: (0.9, 1.02, 1.1), lift: (0, 6, 14)),
  ),
  PhotoFilter(
    'peach', 'Peach', FilterGroup.color,
    _look(saturation: 1.02, contrast: 0.96, light: 6, gain: (1.08, 0.98, 0.92), lift: (16, 8, 8)),
  ),
  PhotoFilter(
    'golden', 'Golden hour', FilterGroup.mood,
    _look(saturation: 1.12, contrast: 1.02, gain: (1.14, 1.01, 0.78), lift: (10, 4, 0)),
    vignette: 0.15,
  ),
  PhotoFilter(
    'bluehour', 'Blue hour', FilterGroup.mood,
    _look(saturation: 0.85, contrast: 1.04, light: -6, gain: (0.86, 0.95, 1.14), lift: (4, 8, 24)),
    vignette: 0.25,
  ),
  PhotoFilter(
    'teal', 'Teal & orange', FilterGroup.mood,
    _look(saturation: 1.12, contrast: 1.1, gain: (1.1, 0.99, 0.84), lift: (0, 18, 30)),
    vignette: 0.15,
  ),
  PhotoFilter(
    'rose', 'Rose', FilterGroup.mood,
    _look(saturation: 0.96, contrast: 0.96, light: 4, gain: (1.08, 0.95, 1), lift: (18, 4, 14)),
  ),
  PhotoFilter(
    'lavender', 'Lavender', FilterGroup.mood,
    _look(saturation: 0.9, contrast: 0.95, light: 4, gain: (1, 0.95, 1.08), lift: (16, 8, 30)),
  ),
  PhotoFilter(
    'moody', 'Moody', FilterGroup.mood,
    _look(saturation: 0.68, contrast: 1.16, light: -14, gain: (0.98, 1, 0.98), lift: (8, 12, 14)),
    vignette: 0.5,
  ),
  PhotoFilter(
    'dream', 'Dream', FilterGroup.mood,
    _look(saturation: 0.9, contrast: 0.82, light: 14, gain: (1.03, 0.99, 1.04), lift: (26, 22, 32)),
  ),
  PhotoFilter(
    'mono', 'Mono', FilterGroup.mono,
    _look(saturation: 0, contrast: 1.06),
  ),
  PhotoFilter(
    'noir', 'Noir', FilterGroup.mono,
    _look(saturation: 0, contrast: 1.45, light: -8),
    vignette: 0.5, grain: 0.25,
  ),
  PhotoFilter(
    'silver', 'Silver', FilterGroup.mono,
    _look(saturation: 0, contrast: 1.02, light: 4, gain: (0.98, 1, 1.04), lift: (10, 12, 18)),
    grain: 0.15,
  ),
  PhotoFilter(
    'softgray', 'Soft gray', FilterGroup.mono,
    _look(saturation: 0, contrast: 0.84, light: 6, lift: (26, 26, 26)),
  ),
  PhotoFilter(
    'newsprint', 'Newsprint', FilterGroup.mono,
    _look(saturation: 0, contrast: 1.3, gain: (1, 0.98, 0.92), lift: (22, 20, 16)),
    grain: 0.8,
  ),
  PhotoFilter(
    'blueprint', 'Blueprint', FilterGroup.mono,
    _look(saturation: 0, contrast: 1.08, gain: (0.86, 0.98, 1.08), lift: (4, 28, 70)),
  ),
]);

/// One thing that can be adjusted by hand, from -1 to 1 or, if [oneSided], 0 to 1.
enum Adjustment {
  light('Light'),
  contrast('Contrast'),
  highlights('Highlights'),
  shadows('Shadows'),
  color('Color'),
  vibrance('Vibrance'),
  warmth('Warmth'),
  tint('Tint'),
  sharpness('Sharpness'),
  fade('Fade', oneSided: true),
  corners('Corners', oneSided: true),
  grain('Grain', oneSided: true);

  const Adjustment(this.label, {this.oneSided = false});
  final String label;
  final bool oneSided;
}

const Rect fullFrame = Rect.fromLTWH(0, 0, 1, 1);

/// Everything done to a photo. The photo itself is never changed; this is drawn over it
/// and saved as a new one.
@immutable
class PhotoEdit {
  const PhotoEdit({
    this.filter,
    this.strength = 1,
    this.auto,
    this.adjustments = const <Adjustment, double>{},
    this.crop = fullFrame,
    this.turns = 0,
    this.mirrored = false,
    this.straighten = 0,
    this.mix = const <ColorBand, BandShift>{},
    this.blur,
    this.strokes = const <Stroke>[],
    this.texts = const <PhotoText>[],
    this.leak,
    this.leakStrength = 0.7,
    this.dust = false,
    this.stamp,
    this.frame = PhotoFrame.none,
  });

  final PhotoFilter? filter;
  final double strength;

  /// Correction worked out from the photo's own light and colour.
  final ColorMatrix? auto;
  final Map<Adjustment, double> adjustments;

  /// Part that is kept, as fractions of the turned and mirrored photo.
  final Rect crop;

  /// Quarter turns clockwise, 0 to 3, done before mirroring.
  final int turns;
  final bool mirrored;

  /// Degrees clockwise as seen on screen. The photo grows just enough to fill its frame.
  final double straighten;
  final Map<ColorBand, BandShift> mix;
  final PhotoBlur? blur;
  final List<Stroke> strokes;
  final List<PhotoText> texts;
  final LightLeak? leak;
  final double leakStrength;
  final bool dust;

  /// Date printed in the corner.
  final String? stamp;
  final PhotoFrame frame;

  /// What the shader and PhotoTone.kt work with: highlights, shadows, vibrance, sharpness,
  /// then hue, saturation and light of every colour. Empty when there is nothing to do.
  List<double> get tone {
    final result = [
      valueOf(Adjustment.highlights),
      valueOf(Adjustment.shadows),
      valueOf(Adjustment.vibrance),
      valueOf(Adjustment.sharpness),
      for (final band in ColorBand.values) ...[
        mix[band]?.hue ?? 0,
        mix[band]?.saturation ?? 0,
        mix[band]?.light ?? 0,
      ],
    ];
    return result.every((v) => v == 0) ? const [] : result;
  }

  /// Something is drawn on top of the photo.
  bool get hasOverlay =>
      strokes.any((s) => s.brush != Brush.hide) ||
      texts.isNotEmpty ||
      leak != null ||
      dust ||
      stamp != null ||
      frame == PhotoFrame.film;

  double valueOf(Adjustment a) => adjustments[a] ?? 0;

  bool get isUnchanged =>
      filter == null &&
      auto == null &&
      adjustments.values.every((v) => v == 0) &&
      crop == fullFrame &&
      turns == 0 &&
      !mirrored &&
      straighten == 0 &&
      mix.values.every((m) => m.isNone) &&
      blur == null &&
      strokes.isEmpty &&
      texts.isEmpty &&
      leak == null &&
      !dust &&
      stamp == null &&
      frame == PhotoFrame.none;

  double get vignette =>
      (valueOf(Adjustment.corners) + (filter?.vignette ?? 0) * strength).clamp(0.0, 1.0);

  double get grain =>
      (valueOf(Adjustment.grain) + (filter?.grain ?? 0) * strength).clamp(0.0, 1.0);

  ColorMatrix get matrix {
    var result = auto ?? identityMatrix;
    final light = valueOf(Adjustment.light);
    final contrast = valueOf(Adjustment.contrast);
    final color = valueOf(Adjustment.color);
    final warmth = valueOf(Adjustment.warmth);
    final tint = valueOf(Adjustment.tint);
    final fade = valueOf(Adjustment.fade);
    if (light != 0) {
      final gain = 1 + 0.4 * light;
      result = chain(result, _gain(gain, gain, gain, 16 * light, 16 * light, 16 * light));
    }
    if (contrast != 0) result = chain(result, _contrast(1 + 0.5 * contrast));
    if (color != 0) result = chain(result, _saturation(1 + color));
    if (warmth != 0 || tint != 0) {
      result = chain(
        result,
        _gain(1 + 0.16 * warmth + 0.05 * tint, 1 - 0.12 * tint, 1 - 0.16 * warmth + 0.05 * tint),
      );
    }
    final look = filter;
    if (look != null) result = chain(result, blend(identityMatrix, look.matrix, strength));
    if (fade != 0) {
      final keep = 1 - 0.24 * fade;
      result = chain(result, _gain(keep, keep, keep, 52 * fade, 52 * fade, 52 * fade));
    }
    return result;
  }

  /// Size of the photo once turned, once cropped too, and with its frame.
  Size turnedSize(Size photo) => turns.isOdd ? photo.flipped : photo;
  Size croppedSize(Size photo) {
    final turned = turnedSize(photo);
    return Size(turned.width * crop.width, turned.height * crop.height);
  }

  Size resultSize(Size photo) {
    final cropped = croppedSize(photo);
    final side = cropped.shortestSide;
    return Size(
      cropped.width + (frame.left + frame.right) * side,
      cropped.height + (frame.top + frame.bottom) * side,
    );
  }

  /// How much a photo of [aspect] has to grow to fill its frame when straightened.
  double coverScale(double aspect) {
    final angle = straighten.abs() * math.pi / 180;
    return math.cos(angle) + math.max(aspect, 1 / aspect) * math.sin(angle);
  }

  PhotoEdit withFilter(PhotoFilter? value) => _copy(filter: () => value, strength: 1);
  PhotoEdit withStrength(double value) => _copy(strength: value);
  PhotoEdit withAuto(ColorMatrix? value) => _copy(auto: () => value);
  PhotoEdit withCrop(Rect value) => _copy(crop: value);
  PhotoEdit withAdjustment(Adjustment a, double value) =>
      _copy(adjustments: Map.unmodifiable({...adjustments, a: value}));

  PhotoEdit withStraighten(double value) => _copy(straighten: value);
  PhotoEdit withBand(ColorBand band, BandShift value) =>
      _copy(mix: Map.unmodifiable({...mix, band: value}));
  PhotoEdit withBlur(PhotoBlur? value) => _copy(blur: () => value);
  PhotoEdit withStrokes(List<Stroke> value) => _copy(strokes: List.unmodifiable(value));
  PhotoEdit withTexts(List<PhotoText> value) => _copy(texts: List.unmodifiable(value));
  PhotoEdit withLeak(LightLeak? value) => _copy(leak: () => value);
  PhotoEdit withLeakStrength(double value) => _copy(leakStrength: value);
  PhotoEdit withDust(bool value) => _copy(dust: value);
  PhotoEdit withStamp(String? value) => _copy(stamp: () => value);
  PhotoEdit withFrame(PhotoFrame value) => _copy(frame: value);

  /// Only where the photo is: what holding the preview compares with.
  PhotoEdit get positionOnly => PhotoEdit(
        crop: crop,
        turns: turns,
        mirrored: mirrored,
        straighten: straighten,
        frame: frame,
      );

  /// A quarter turn clockwise as seen on screen. What was cropped stays cropped.
  PhotoEdit turned() => _copy(
        turns: (turns + (mirrored ? 3 : 1)) % 4,
        crop: Rect.fromLTWH(1 - crop.bottom, crop.left, crop.height, crop.width),
        texts: [
          for (final t in texts)
            t.copyWith(
              place: Offset(1 - t.place.dy, t.place.dx),
              angle: t.angle + math.pi / 2,
            ),
        ],
      );

  PhotoEdit flipped() => _copy(
        mirrored: !mirrored,
        crop: Rect.fromLTWH(1 - crop.right, crop.top, crop.width, crop.height),
        straighten: -straighten,
        // Words move with the photo but stay readable.
        texts: [
          for (final t in texts)
            t.copyWith(place: Offset(1 - t.place.dx, t.place.dy), angle: -t.angle),
        ],
      );

  PhotoEdit _copy({
    PhotoFilter? Function()? filter,
    double? strength,
    ColorMatrix? Function()? auto,
    Map<Adjustment, double>? adjustments,
    Rect? crop,
    int? turns,
    bool? mirrored,
    double? straighten,
    Map<ColorBand, BandShift>? mix,
    PhotoBlur? Function()? blur,
    List<Stroke>? strokes,
    List<PhotoText>? texts,
    LightLeak? Function()? leak,
    double? leakStrength,
    bool? dust,
    String? Function()? stamp,
    PhotoFrame? frame,
  }) =>
      PhotoEdit(
        filter: filter == null ? this.filter : filter(),
        strength: strength ?? this.strength,
        auto: auto == null ? this.auto : auto(),
        adjustments: adjustments ?? this.adjustments,
        crop: crop ?? this.crop,
        turns: turns ?? this.turns,
        mirrored: mirrored ?? this.mirrored,
        straighten: straighten ?? this.straighten,
        mix: mix ?? this.mix,
        blur: blur == null ? this.blur : blur(),
        strokes: strokes ?? this.strokes,
        texts: texts ?? this.texts,
        leak: leak == null ? this.leak : leak(),
        leakStrength: leakStrength ?? this.leakStrength,
        dust: dust ?? this.dust,
        stamp: stamp == null ? this.stamp : stamp(),
        frame: frame ?? this.frame,
      );
}

/// A place in the photo, as fractions, moved to where it is after turning, mirroring and
/// straightening. [aspect] is the turned photo's width by height.
Rect placeAfterTurning(Rect r, PhotoEdit edit, {double aspect = 1}) {
  var result = r;
  for (var i = 0; i < edit.turns; i++) {
    result = Rect.fromLTWH(1 - result.bottom, result.left, result.height, result.width);
  }
  if (edit.mirrored) {
    result = Rect.fromLTWH(1 - result.right, result.top, result.width, result.height);
  }
  if (edit.straighten == 0) return result;
  final angle = edit.straighten * math.pi / 180, scale = edit.coverScale(aspect);
  Offset moved(Offset p) {
    final x = (p.dx - 0.5) * aspect * scale, y = (p.dy - 0.5) * scale;
    return Offset(
      (x * math.cos(angle) - y * math.sin(angle)) / aspect + 0.5,
      x * math.sin(angle) + y * math.cos(angle) + 0.5,
    );
  }

  final corners = [result.topLeft, result.topRight, result.bottomLeft, result.bottomRight]
      .map(moved)
      .toList();
  double edge(double Function(Offset) of, double Function(double, double) pick) =>
      corners.map(of).reduce(pick);
  return Rect.fromLTRB(
    edge((c) => c.dx, math.min),
    edge((c) => c.dy, math.min),
    edge((c) => c.dx, math.max),
    edge((c) => c.dy, math.max),
  );
}

/// The photo made small: red, green, blue and alpha of each point.
@immutable
class PhotoSample {
  const PhotoSample({required this.width, required this.height, required this.rgba});

  final int width;
  final int height;
  final Uint8List rgba;
}

/// Evens out light and colour: the darkest and brightest points are spread over the whole
/// range, a colour cast is reduced, dull colours are lifted. Null when nothing is needed.
ColorMatrix? autoEnhance(PhotoSample photo) {
  final histogram = List<int>.filled(256, 0);
  final sums = [0.0, 0.0, 0.0];
  var colorfulness = 0.0;
  final count = photo.width * photo.height;
  if (count == 0) return null;
  for (var i = 0; i < count * 4; i += 4) {
    final r = photo.rgba[i], g = photo.rgba[i + 1], b = photo.rgba[i + 2];
    histogram[(0.2126 * r + 0.7152 * g + 0.0722 * b).round().clamp(0, 255)]++;
    sums[0] += r;
    sums[1] += g;
    sums[2] += b;
    colorfulness += math.max(r, math.max(g, b)) - math.min(r, math.min(g, b));
  }
  int pointAt(double part) {
    var seen = 0;
    for (var v = 0; v < 256; v++) {
      seen += histogram[v];
      if (seen >= count * part) return v;
    }
    return 255;
  }

  final low = pointAt(0.01), high = pointAt(0.99), middle = pointAt(0.5);
  if (high - low < 8) return null; // A plain colour has nothing to even out.
  final spread = (244 / (high - low)).clamp(1.0, 1.45);
  // Night and snow keep their mood: the shift is limited.
  final offset = (6 - low * spread).clamp(-40.0, 12.0);
  final newMiddle = middle * spread + offset;
  final light = ((118 - newMiddle) * 0.25).clamp(-10.0, 18.0);

  final gray = (sums[0] + sums[1] + sums[2]) / 3;
  double cast(double sum) => sum <= 0 ? 1 : (1 + (gray / sum - 1) * 0.35).clamp(0.94, 1.06);
  final dull = (1.18 - colorfulness / count / 255).clamp(1.0, 1.15);

  final result = chain(
    chain(
      _gain(cast(sums[0]), cast(sums[1]), cast(sums[2])),
      _gain(spread, spread, spread, offset + light, offset + light, offset + light),
    ),
    _saturation(dull),
  );
  final changes = [for (var i = 0; i < 20; i++) (result[i] - identityMatrix[i]).abs()];
  final small = changes.indexed.every((c) => c.$2 < (c.$1 % 5 == 4 ? 1.5 : 0.015));
  return small ? null : result;
}

@immutable
class CropIdea {
  const CropIdea(this.name, this.crop);
  final String name;
  final Rect crop;
}

/// Suggests crops that keep what stands out, with it on a third of the picture or in the
/// middle. Faces count most and are never cut. [photo] and [faces] are as the photo is
/// shown, already turned. [shape] is the real photo's width by height; the small one is
/// rounded to whole points, which would make every crop slightly off.
List<CropIdea> suggestCrops(
  PhotoSample photo, {
  List<Rect> faces = const [],
  double? shape,
}) {
  final w = photo.width, h = photo.height;
  if (w < 8 || h < 8) return const [];
  final weights = _standsOut(photo, faces);

  // Sums over any rectangle in four look-ups.
  final sums = Float64List((w + 1) * (h + 1));
  for (var y = 0; y < h; y++) {
    var row = 0.0;
    for (var x = 0; x < w; x++) {
      row += weights[y * w + x];
      sums[(y + 1) * (w + 1) + x + 1] = sums[y * (w + 1) + x + 1] + row;
    }
  }
  double inside(int l, int t, int r, int b) =>
      sums[b * (w + 1) + r] - sums[t * (w + 1) + r] - sums[b * (w + 1) + l] + sums[t * (w + 1) + l];
  final total = inside(0, 0, w, h);
  if (total <= 0) return const [];

  final focus = _focus(weights, w, h, faces);
  final aspect = shape ?? w / h;

  Rect? best(double ratio, List<double> scales) {
    // The largest crop of this shape that fits.
    final fullW = ratio > aspect ? 1.0 : ratio / aspect;
    final fullH = ratio > aspect ? aspect / ratio : 1.0;
    Rect? winner;
    var top = double.negativeInfinity;
    for (final scale in scales) {
      final cw = fullW * scale, ch = fullH * scale;
      for (var i = 0; i <= 12; i++) {
        for (var j = 0; j <= 12; j++) {
          final r = Rect.fromLTWH((1 - cw) * i / 12, (1 - ch) * j / 12, cw, ch);
          if (faces.any((f) => _cuts(r, f))) continue;
          final kept = inside(
                (r.left * w).round(),
                (r.top * h).round(),
                (r.right * w).round().clamp(0, w),
                (r.bottom * h).round().clamp(0, h),
              ) /
              total;
          final at = Offset(
            (focus.dx - r.left) / r.width,
            (focus.dy - r.top) / r.height,
          );
          final score = kept - 0.45 * cw * ch + 0.22 * _placement(at);
          if (score > top) {
            top = score;
            winner = r;
          }
        }
      }
    }
    return winner;
  }

  final ideas = <CropIdea>[
    for (final (name, ratio, scales) in [
      ('Best', aspect, const [0.9, 0.8, 0.7, 0.6]),
      ('Close-up', aspect, const [0.74]),
      ('Post 4:5', 4 / 5, const [1.0, 0.9, 0.8]),
      ('Square', 1.0, const [1.0, 0.9, 0.8]),
      ('Wide 16:9', 16 / 9, const [1.0, 0.9, 0.8]),
      ('Story 9:16', 9 / 16, const [1.0, 0.9, 0.8]),
    ])
      if (best(ratio, scales) case final Rect crop) CropIdea(name, crop),
  ];
  return ideas;
}

/// Part of the face would be lost.
bool _cuts(Rect crop, Rect face) {
  final f = face.intersect(fullFrame);
  return f.left < crop.left - 0.001 ||
      f.top < crop.top - 0.001 ||
      f.right > crop.right + 0.001 ||
      f.bottom > crop.bottom + 0.001;
}

/// 1 on a crossing of the thirds, a little less in the exact middle, 0 far from both.
double _placement(Offset at) {
  double near(Offset p, double value) =>
      value * math.max(0, 1 - (at - p).distance / 0.3);
  return [
    for (final x in const [1 / 3, 2 / 3])
      for (final y in const [1 / 3, 2 / 3]) near(Offset(x, y), 1),
    near(const Offset(0.5, 0.5), 0.85),
    near(const Offset(0.5, 1 / 3), 0.9),
  ].reduce(math.max);
}

/// How much each point stands out: sharp edges, and colours unlike the rest of the photo.
Float64List _standsOut(PhotoSample photo, List<Rect> faces) {
  final w = photo.width, h = photo.height, p = photo.rgba;
  final mean = [0.0, 0.0, 0.0];
  for (var i = 0; i < w * h; i++) {
    for (var c = 0; c < 3; c++) {
      mean[c] += p[i * 4 + c] / (w * h);
    }
  }
  double lightAt(int x, int y) {
    final i = (y.clamp(0, h - 1) * w + x.clamp(0, w - 1)) * 4;
    return 0.2126 * p[i] + 0.7152 * p[i + 1] + 0.0722 * p[i + 2];
  }

  final result = Float64List(w * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = y * w + x;
      final edge = (lightAt(x + 1, y) - lightAt(x - 1, y)).abs() +
          (lightAt(x, y + 1) - lightAt(x, y - 1)).abs();
      var different = 0.0;
      for (var c = 0; c < 3; c++) {
        different += (p[i * 4 + c] - mean[c]).abs();
      }
      final dx = (x + 0.5) / w - 0.5, dy = (y + 0.5) / h - 0.5;
      final central = 1 - 0.6 * math.min(1, math.sqrt(dx * dx + dy * dy) / 0.7);
      final value = (edge / 510 * 0.6 + different / 765 * 0.4) * central;
      result[i] = value * value; // Quiet areas such as sky add next to nothing.
    }
  }
  if (faces.isNotEmpty) {
    final share = result.fold<double>(0, (a, b) => a + b) + 1e-6;
    for (final face in faces) {
      final l = (face.left * w).floor().clamp(0, w - 1), r = (face.right * w).ceil().clamp(1, w);
      final t = (face.top * h).floor().clamp(0, h - 1), b = (face.bottom * h).ceil().clamp(1, h);
      final points = math.max(1, (r - l) * (b - t));
      for (var y = t; y < b; y++) {
        for (var x = l; x < r; x++) {
          result[y * w + x] += share / points;
        }
      }
    }
  }
  return result;
}

Offset _focus(Float64List weights, int w, int h, List<Rect> faces) {
  if (faces.isNotEmpty) {
    return faces.map((f) => f.center).reduce((a, b) => a + b) / faces.length.toDouble();
  }
  var x = 0.0, y = 0.0, sum = 0.0;
  for (var i = 0; i < weights.length; i++) {
    x += weights[i] * (i % w + 0.5);
    y += weights[i] * (i ~/ w + 0.5);
    sum += weights[i];
  }
  return sum <= 0 ? const Offset(0.5, 0.5) : Offset(x / sum / w, y / sum / h);
}

/// The small photo as it is shown after [edit] turned, mirrored and straightened it.
PhotoSample turnSample(PhotoSample photo, PhotoEdit edit) {
  final w = photo.width, h = photo.height;
  final sideways = edit.turns.isOdd;
  final nw = sideways ? h : w, nh = sideways ? w : h;
  final result = Uint8List(nw * nh * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      var (tx, ty) = switch (edit.turns) {
        1 => (h - 1 - y, x),
        2 => (w - 1 - x, h - 1 - y),
        3 => (y, w - 1 - x),
        _ => (x, y),
      };
      if (edit.mirrored) tx = nw - 1 - tx;
      final from = (y * w + x) * 4;
      result.setRange((ty * nw + tx) * 4, (ty * nw + tx) * 4 + 4, photo.rgba, from);
    }
  }
  final turned = PhotoSample(width: nw, height: nh, rgba: result);
  return edit.straighten == 0 ? turned : _straightenSample(turned, edit);
}

PhotoSample _straightenSample(PhotoSample photo, PhotoEdit edit) {
  final w = photo.width, h = photo.height;
  final angle = -edit.straighten * math.pi / 180, scale = edit.coverScale(w / h);
  final result = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final dx = (x + 0.5 - w / 2) / scale, dy = (y + 0.5 - h / 2) / scale;
      final fx = (dx * math.cos(angle) - dy * math.sin(angle) + w / 2).floor().clamp(0, w - 1);
      final fy = (dx * math.sin(angle) + dy * math.cos(angle) + h / 2).floor().clamp(0, h - 1);
      final to = (y * w + x) * 4;
      result.setRange(to, to + 4, photo.rgba, (fy * w + fx) * 4);
    }
  }
  return PhotoSample(width: w, height: h, rgba: result);
}

/// The largest frame of [ratio], width by height in fractions, around the same middle.
Rect cropOfRatio(Rect current, double ratio) {
  final width = math.min(1.0, ratio), height = width / ratio;
  final left = (current.center.dx - width / 2).clamp(0.0, 1 - width);
  final top = (current.center.dy - height / 2).clamp(0.0, math.max<double>(0, 1 - height));
  return Rect.fromLTWH(left, top, width, height);
}

/// Smallest side of a crop, as a fraction of the photo.
const double smallestCrop = 0.1;

/// Moves a side or corner of the crop. [side] is -1, 0 or 1 across and down; both 0 moves
/// the whole frame. With a [ratio], in fractions, only corners resize and keep the shape.
Rect dragCrop(Rect start, Offset by, (int, int) side, {double? ratio}) {
  final (sx, sy) = side;
  if (sx == 0 && sy == 0) {
    return start.shift(
      Offset(
        by.dx.clamp(-start.left, 1 - start.right),
        by.dy.clamp(-start.top, 1 - start.bottom),
      ),
    );
  }
  if (ratio != null) {
    if (sx == 0 || sy == 0) return start;
    final roomX = sx > 0 ? 1 - start.left : start.right;
    final roomY = sy > 0 ? 1 - start.top : start.bottom;
    final most = math.min(roomX, roomY * ratio);
    final least = math.min(most, math.max(smallestCrop, smallestCrop * ratio));
    final wanted = start.width + (sx * by.dx + sy * by.dy * ratio) / 2;
    final width = wanted.clamp(least, most), height = width / ratio;
    return Rect.fromLTWH(
      sx > 0 ? start.left : start.right - width,
      sy > 0 ? start.top : start.bottom - height,
      width,
      height,
    );
  }
  return Rect.fromLTRB(
    sx < 0 ? (start.left + by.dx).clamp(0.0, start.right - smallestCrop) : start.left,
    sy < 0 ? (start.top + by.dy).clamp(0.0, start.bottom - smallestCrop) : start.top,
    sx > 0 ? (start.right + by.dx).clamp(start.left + smallestCrop, 1.0) : start.right,
    sy > 0 ? (start.bottom + by.dy).clamp(start.top + smallestCrop, 1.0) : start.bottom,
  );
}
