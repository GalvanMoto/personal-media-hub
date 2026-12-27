import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../domain/photo_edit.dart';
import '../presentation/photo_painter.dart';

/// A photo made ready for editing: sharp enough for the screen, tiny for the filter
/// previews, and as plain numbers for the automatic tools.
class EditorPhoto {
  const EditorPhoto({
    required this.image,
    required this.small,
    required this.noise,
    required this.sample,
    required this.blocks,
    required this.tone,
  });

  final ui.Image image;
  final ui.Image small;
  final ui.Image noise;
  final PhotoSample sample;

  /// The photo in very few pixels, for hiding places.
  final ui.Image blocks;
  final ui.FragmentProgram tone;

  void dispose() {
    image.dispose();
    small.dispose();
    noise.dispose();
    blocks.dispose();
  }
}

/// Null when the photo cannot be read.
final editorPhotoLoaderProvider = Provider<Future<EditorPhoto?> Function(String uri)>((ref) {
  final platform = ref.watch(systemPlatformServiceProvider);
  return (uri) async {
    final path = await platform.getImagePreviewPath(contentUri: uri);
    if (path == null) return null;
    final codec = await ui.instantiateImageCodecFromBuffer(
      await ui.ImmutableBuffer.fromFilePath(path),
    );
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    return prepareEditorPhoto(image);
  };
});

Future<EditorPhoto> prepareEditorPhoto(ui.Image image) async {
  final small = await _shrink(image, 200);
  final tiny = await _shrink(image, 120);
  // In two steps, as one large step would skip most of the photo.
  final blocks = await _shrink(tiny, 40);
  final tone = await ui.FragmentProgram.fromAsset('shaders/photo_tone.frag');
  final data = await tiny.toByteData();
  final noise = Completer<ui.Image>();
  ui.decodeImageFromPixels(
    EditedPhotoPainter.noisePixels(),
    EditedPhotoPainter.noiseEdge,
    EditedPhotoPainter.noiseEdge,
    ui.PixelFormat.rgba8888,
    noise.complete,
  );
  final sample = PhotoSample(
    width: tiny.width,
    height: tiny.height,
    rgba: data!.buffer.asUint8List(),
  );
  tiny.dispose();
  return EditorPhoto(
    image: image,
    small: small,
    noise: await noise.future,
    sample: sample,
    blocks: blocks,
    tone: tone,
  );
}

Future<ui.Image> _shrink(ui.Image image, int longest) async {
  final scale = math.min(1.0, longest / math.max(image.width, image.height));
  final width = math.max(1, (image.width * scale).round());
  final height = math.max(1, (image.height * scale).round());
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawImageRect(
    image,
    ui.Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
    ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    ui.Paint()..filterQuality = ui.FilterQuality.medium,
  );
  final picture = recorder.endRecording();
  final result = await picture.toImage(width, height);
  picture.dispose();
  return result;
}
