import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:personal_media_hub/features/photos/domain/photo_edit.dart';

PhotoSample sample(int w, int h, (int, int, int) Function(int x, int y) at) {
  final rgba = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final (r, g, b) = at(x, y);
      rgba.setAll((y * w + x) * 4, [r, g, b, 255]);
    }
  }
  return PhotoSample(width: w, height: h, rgba: rgba);
}

List<double> apply(ColorMatrix m, double r, double g, double b) => [
      for (var row = 0; row < 3; row++)
        (m[row * 5] * r + m[row * 5 + 1] * g + m[row * 5 + 2] * b + m[row * 5 + 4]).clamp(0, 255),
    ];

void main() {
  test('chaining is the same as one after the other', () {
    final a = photoFilters[0].matrix, b = photoFilters[5].matrix;
    final once = apply(chain(a, b), 90, 120, 100);
    final middle = apply(a, 90, 120, 100);
    final twice = apply(b, middle[0], middle[1], middle[2]);
    for (var i = 0; i < 3; i++) {
      expect(once[i], closeTo(twice[i], 0.001));
    }
  });

  test('filters are many, distinct and keep a picture readable', () {
    expect(photoFilters.length, greaterThanOrEqualTo(30));
    expect(photoFilters.map((f) => f.id).toSet().length, photoFilters.length);
    expect(photoFilters.map((f) => f.name).toSet().length, photoFilters.length);
    expect(photoFilters.map((f) => f.matrix.join(',')).toSet().length, photoFilters.length);
    double light(List<double> c) => 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2];
    for (final f in photoFilters) {
      final dark = light(apply(f.matrix, 0, 0, 0)), bright = light(apply(f.matrix, 255, 255, 255));
      expect(bright - dark, greaterThan(140), reason: f.name);
      expect(bright, greaterThan(200), reason: f.name);
    }
    for (final f in photoFilters.where((f) => f.group == FilterGroup.mono)) {
      final red = apply(f.matrix, 200, 60, 60), sameLight = apply(f.matrix, 89.8, 89.8, 89.8);
      expect(light(red), closeTo(light(sameLight), 1), reason: f.name);
    }
  });

  test('no strength is no filter', () {
    final edit = const PhotoEdit().withFilter(photoFilters.first).withStrength(0);
    expect(edit.matrix, identityMatrix);
    expect(edit.grain, 0);
    expect(edit.vignette, 0);
  });

  test('four turns or two flips bring everything back', () {
    final start = const PhotoEdit().withCrop(const Rect.fromLTRB(0.1, 0.2, 0.5, 0.9));
    var edit = start;
    for (var i = 0; i < 4; i++) {
      edit = edit.turned();
    }
    expect(edit.turns, 0);
    expect(edit.crop.left, closeTo(0.1, 1e-9));
    expect(edit.crop.bottom, closeTo(0.9, 1e-9));
    expect(edit.flipped().flipped().crop.left, closeTo(0.1, 1e-9));
    expect(edit.turned().resultSize(const Size(400, 300)).width, closeTo(300 * 0.7, 1e-6));
  });

  test('the crop stays on the same part however it is turned and mirrored', () {
    const part = Rect.fromLTRB(0.1, 0.2, 0.5, 0.9);
    for (final steps in ['t', 'f', 'tf', 'ft', 'ttf', 'ftt', 'tft', 'fttt']) {
      var edit = const PhotoEdit().withCrop(part);
      for (final s in steps.split('')) {
        edit = s == 't' ? edit.turned() : edit.flipped();
      }
      final place = placeAfterTurning(part, edit);
      expect(edit.crop.left, closeTo(place.left, 1e-9), reason: steps);
      expect(edit.crop.top, closeTo(place.top, 1e-9), reason: steps);
      expect(edit.crop.right, closeTo(place.right, 1e-9), reason: steps);
      expect(edit.crop.bottom, closeTo(place.bottom, 1e-9), reason: steps);
    }
  });

  test('auto spreads a flat photo and leaves a good or plain one alone', () {
    final flat = sample(64, 64, (x, y) => (90 + x, 90 + x, 90 + x));
    final fixed = autoEnhance(flat)!;
    expect(
      apply(fixed, 153, 153, 153)[0] - apply(fixed, 90, 90, 90)[0],
      greaterThan(63 * 1.3),
    );
    expect(autoEnhance(sample(16, 16, (_, _) => (120, 120, 120))), isNull);
    final yellow = sample(64, 64, (x, y) => (4 * x, 4 * x, 3 * x));
    final balanced = apply(autoEnhance(yellow)!, 128, 128, 96);
    expect(balanced[2] / balanced[0], greaterThan(96 / 128));
  });

  test('suggested crops keep what stands out and fit inside', () {
    final photo = sample(
      120,
      80,
      (x, y) => x > 84 && x < 100 && y > 20 && y < 40
          ? ((x + y).isEven ? (255, 40, 30) : (120, 0, 0))
          : (150, 170, 190),
    );
    final ideas = suggestCrops(photo);
    expect(ideas.map((i) => i.name), containsAll(['Best', 'Close-up', 'Square', 'Story 9:16']));
    for (final idea in ideas) {
      expect(idea.crop.contains(const Offset(92 / 120, 30 / 80)), isTrue, reason: idea.name);
      expect(idea.crop.left, greaterThanOrEqualTo(-1e-9));
      expect(idea.crop.right, lessThanOrEqualTo(1 + 1e-9));
      expect(idea.crop.bottom, lessThanOrEqualTo(1 + 1e-9));
    }
    final square = ideas.firstWhere((i) => i.name == 'Square').crop;
    expect(square.width * 120 / (square.height * 80), closeTo(1, 1e-6));
  });

  test('crops have the exact shape of the real photo, not of the small one', () {
    // 4096 by 2304 becomes 120 by 68, which is not quite the same shape.
    final photo = sample(120, 68, (x, y) => (x * 2, y * 3, (x * y) % 255));
    final post = suggestCrops(photo, shape: 4096 / 2304).firstWhere((i) => i.name == 'Post 4:5');
    expect(post.crop.width * 4096 / (post.crop.height * 2304), closeTo(0.8, 1e-6));
  });

  test('a face is never cut, and a crop that would cut it is not suggested', () {
    final plain = sample(120, 80, (x, y) => (100 + x ~/ 2, 120, 140));
    const face = Rect.fromLTRB(0.05, 0.1, 0.25, 0.45);
    for (final idea in suggestCrops(plain, faces: [face])) {
      expect(idea.crop.left, lessThanOrEqualTo(face.left + 0.002), reason: idea.name);
      expect(idea.crop.right, greaterThanOrEqualTo(face.right - 0.002), reason: idea.name);
    }
    final group = suggestCrops(plain, faces: [face, const Rect.fromLTRB(0.75, 0.1, 0.95, 0.45)]);
    expect(group.map((i) => i.name), isNot(contains('Story 9:16')));
  });
}
