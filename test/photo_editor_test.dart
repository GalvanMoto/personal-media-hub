import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:personal_media_hub/core/database/app_database.dart';
import 'package:personal_media_hub/core/platform/generated/system_api.g.dart';
import 'package:personal_media_hub/core/router/app_routes.dart';
import 'package:personal_media_hub/features/photos/application/editor_photo.dart';
import 'package:personal_media_hub/features/photos/domain/photo_edit.dart';
import 'package:personal_media_hub/features/photos/presentation/photo_editor_screen.dart';
import 'package:personal_media_hub/features/photos/presentation/photo_layers.dart';
import 'package:personal_media_hub/features/photos/presentation/photo_painter.dart';
import 'package:personal_media_hub/shared/widgets/media_feed.dart';

import 'support/test_app.dart';

/// 400 by 300: dull, red on the left and blue on the right.
Future<ui.Image> drawPhoto() async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder)
    ..drawRect(const Rect.fromLTWH(0, 0, 400, 300), Paint()..color = const Color(0xFF606468))
    ..drawRect(const Rect.fromLTWH(0, 0, 100, 300), Paint()..color = const Color(0xFFA05050))
    ..drawRect(const Rect.fromLTWH(300, 0, 100, 300), Paint()..color = const Color(0xFF5050A0));
  return recorder.endRecording().toImage(400, 300);
}

void main() {
  late AppDatabase db;
  late TestPlatform platform;

  setUp(() {
    db = memoryDatabase();
    platform = TestPlatform(permissions: mediaPermissions(PermissionStatusDto.granted));
  });
  tearDown(() => closeDatabase(db));

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(411, 904),
    double textScale = 1,
  }) async {
    await db.mediaLibraryDao.upsertMediaBatch(sampleLibrary());
    final photo = await tester.runAsync(() async => prepareEditorPhoto(await drawPhoto()));
    await pumpApp(
      tester,
      db: db,
      platform: platform,
      size: size,
      textScale: textScale,
      editorPhoto: photo,
    );
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go(AppRoutes.photos);
    await tester.pumpAndSettle();
    await tester.tap(
      find
          .byWidgetPredicate((w) => w is MediaThumb && w.contentUri == 'content://media/image/1')
          .hitTestable(),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();
    expect(find.byType(PhotoEditorScreen), findsOneWidget);
  }

  Future<void> tapOn(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('a vintage filter is saved as a new photo', (tester) async {
    await open(tester);
    await tapOn(tester, find.text('Vintage'));
    expect(find.text('Vivid'), findsNothing);
    await tapOn(tester, find.text('Sepia'));
    await tester.tap(find.byTooltip('Save a copy'));
    await tester.pumpAndSettle();

    final (uri, edit) = platform.savedPhotos.single;
    expect(uri, 'content://media/image/1');
    final sepia = photoFilters.firstWhere((f) => f.id == 'sepia').matrix;
    for (var i = 0; i < 20; i++) {
      expect(edit.matrix[i], closeTo(sepia[i], 1e-9));
    }
    expect(edit.vignette, greaterThan(0));
    expect((edit.cropWidth, edit.turns, edit.mirrored), (1, 0, false));
    expect(find.byType(PhotoEditorScreen), findsNothing);
    expect(find.text('Saved as a new photo. The original is unchanged.'), findsOneWidget);
  });

  testWidgets('a failed save keeps the edit and says so', (tester) async {
    platform.savingFails = true;
    await open(tester);
    await tapOn(tester, find.text('Album'));
    await tester.tap(find.byTooltip('Save a copy'));
    await tester.pumpAndSettle();
    expect(find.byType(PhotoEditorScreen), findsOneWidget);
    expect(find.textContaining("Couldn't save the photo"), findsOneWidget);
  });

  testWidgets('auto, sliders and turning can be undone one by one', (tester) async {
    await open(tester);
    final undo = find.widgetWithIcon(IconButton, Icons.undo_rounded);
    expect(tester.widget<IconButton>(undo).onPressed, isNull);
    await tester.tap(find.text('Auto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Adjust'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Slider), const Offset(90, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Crop'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Turn'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      expect(tester.widget<IconButton>(undo).onPressed, isNotNull);
      await tester.tap(undo);
      await tester.pumpAndSettle();
    }
    expect(tester.widget<IconButton>(undo).onPressed, isNull);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(PhotoEditorScreen), findsNothing);
  });

  testWidgets('a smart crop keeps the face and is saved', (tester) async {
    platform.faces = [FaceBoxDto(left: 0.7, top: 0.2, width: 0.2, height: 0.3)];
    await open(tester);
    await tester.tap(find.text('Crop'));
    await tester.pumpAndSettle();
    await tapOn(tester, find.text('Square'));
    await tester.tap(find.byTooltip('Save a copy'));
    await tester.pumpAndSettle();
    final square = platform.savedPhotos.single.$2;
    expect(square.cropLeft, lessThanOrEqualTo(0.7));
    expect(square.cropLeft + square.cropWidth, greaterThanOrEqualTo(0.9 - 1e-6));
    expect(square.cropWidth * 400, closeTo(square.cropHeight * 300, 0.01));
  });

  testWidgets('leaving with changes asks first', (tester) async {
    await open(tester);
    await tapOn(tester, find.text('Album'));
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(PhotoEditorScreen), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.byType(PhotoEditorScreen), findsNothing);
    expect(platform.savedPhotos, isEmpty);
  });

  testWidgets("the phone's editor gets the original, or a saved copy of an edit", (tester) async {
    await open(tester);
    final phone = find.byTooltip("AI tools in your phone's editor");
    await tester.tap(phone);
    await tester.pumpAndSettle();
    expect(platform.openedInPhoneEditor, ['content://media/image/1']);
    await tapOn(tester, find.text('Album'));
    await tester.tap(phone);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save and open'));
    await tester.pumpAndSettle();
    expect(platform.savedPhotos, hasLength(1));
    expect(platform.openedInPhoneEditor.last, 'content://media/image/1-copy');
  });

  for (final (name, size) in [
    ('small phone', const Size(360, 640)),
    ('phone', const Size(411, 904)),
    ('phone on its side', const Size(904, 411)),
    ('tablet', const Size(1280, 800)),
  ]) {
    for (final scale in [0.9, 1.3]) {
      testWidgets('the editor fits on a $name at ${scale}x text', (tester) async {
        await open(tester, size: size, textScale: scale);
        for (final tool in [
          'Adjust', 'Crop', 'Colors', 'Effects', 'Blur', 'Text', 'Draw', 'Filters', //
        ]) {
          await tapOn(tester, find.text(tool));
          expect(tester.takeException(), isNull);
        }
      });
    }
  }

  /// Saving draws real pictures, which needs real time.
  Future<PhotoEditDto> save(WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.tap(find.byTooltip('Save a copy'));
      for (var i = 0; i < 200 && platform.savedPhotos.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pumpAndSettle();
    return platform.savedPhotos.single.$2;
  }

  Finder preview() => find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is EditedPhotoPainter && w.size == Size.infinite,
      );
  PhotoEdit shown(WidgetTester tester) =>
      (tester.widget<CustomPaint>(preview()).painter! as EditedPhotoPainter).edit;

  testWidgets('every tool is in sight on a phone', (tester) async {
    await open(tester);
    for (final tool in ['Filters', 'Adjust', 'Crop', 'Colors', 'Effects', 'Blur', 'Text', 'Draw']) {
      final place = tester.getRect(find.text(tool));
      expect(place.left >= 0 && place.right <= 411, isTrue, reason: '$tool at $place');
    }
  });

  testWidgets('one colour, straightening and a frame are saved', (tester) async {
    await open(tester);
    await tapOn(tester, find.text('Colors'));
    await tapOn(tester, find.bySemanticsLabel('Blue'));
    await tester.drag(find.byType(Slider).at(1), const Offset(-300, 0));
    await tapOn(tester, find.text('Crop'));
    await tester.drag(find.byType(Slider), const Offset(60, 0));
    await tapOn(tester, find.text('Effects'));
    await tester.drag(find.text('Dust'), const Offset(-250, 0));
    await tester.pumpAndSettle();
    await tapOn(tester, find.text('Instant'));
    final edit = await save(tester);
    expect(edit.tone, hasLength(28));
    expect(edit.tone[4 + ColorBand.blue.index * 3 + 1], -1);
    expect(edit.tone.where((v) => v != 0), hasLength(1));
    expect(edit.straighten, greaterThan(3));
    expect(edit.frame, [0.06, 0.06, 0.06, 0.22]);
    // A plain frame needs no picture of its own.
    expect((edit.ontoPhoto, edit.overPhoto), (null, null));
  });

  testWidgets('words can be added, moved, changed and removed', (tester) async {
    await open(tester);
    await tapOn(tester, find.text('Text'));
    await tapOn(tester, find.text('Add text'));
    await tester.enterText(find.byType(TextField), 'Hello');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(shown(tester).texts.single.place, const Offset(0.5, 0.5));
    await tester.drag(preview(), const Offset(80, 60));
    await tester.pumpAndSettle();
    final moved = shown(tester).texts.single;
    expect(moved.place.dx, greaterThan(0.55));
    expect(moved.place.dy, greaterThan(0.55));
    await tapOn(tester, find.text('Label'));
    await tapOn(tester, find.bySemanticsLabel('Yellow'));
    expect(shown(tester).texts.single.look, TextLook.boxed);
    await tapOn(tester, find.byTooltip('Remove text'));
    expect(shown(tester).texts, isEmpty);
    await tester.tap(find.byTooltip('Undo'));
    await tester.pumpAndSettle();
    expect(shown(tester).texts.single.text, 'Hello');
    final edit = await save(tester);
    expect(edit.ontoPhoto, isNull);
    expect(edit.overPhoto!.sublist(1, 4), 'PNG'.codeUnits);
  });

  testWidgets('drawing, hiding, erasing, undo and redo', (tester) async {
    await open(tester);
    await tapOn(tester, find.text('Draw'));
    await tester.drag(preview(), const Offset(60, 0));
    await tester.pumpAndSettle();
    await tapOn(tester, find.text('Hide'));
    await tester.dragFrom(
      tester.getTopLeft(preview()) + const Offset(40, 40),
      const Offset(0, 60),
    );
    await tester.pumpAndSettle();
    expect([for (final s in shown(tester).strokes) s.brush], [Brush.pen, Brush.hide]);
    expect(shown(tester).strokes.first.points.length, greaterThan(1));
    await tester.tap(find.byTooltip('Undo'));
    await tester.pumpAndSettle();
    expect(shown(tester).strokes, hasLength(1));
    await tester.tap(find.byTooltip('Redo'));
    await tester.pumpAndSettle();
    expect(shown(tester).strokes, hasLength(2));
    await tapOn(tester, find.text('Eraser'));
    await tester.tap(preview());
    await tester.pumpAndSettle();
    expect(shown(tester).strokes.single.brush, Brush.hide);
    final edit = await save(tester);
    expect(edit.ontoPhoto, isNotNull);
    expect(edit.overPhoto, isNull);
  });

  testWidgets('the blur starts on a face and can be moved', (tester) async {
    platform.faces = [FaceBoxDto(left: 0.7, top: 0.2, width: 0.2, height: 0.2)];
    await open(tester);
    await tapOn(tester, find.text('Blur'));
    await tapOn(tester, find.text('Around'));
    expect(shown(tester).blur!.center.dx, closeTo(0.8, 1e-9));
    await tester.drag(preview(), const Offset(-100, 0));
    await tester.pumpAndSettle();
    expect(shown(tester).blur!.center.dx, lessThan(0.7));
    await tapOn(tester, find.text('No blur'));
    expect(shown(tester).isUnchanged, isTrue);
  });

  Future<List<int>> pixel(ui.Image image, double x, double y) async {
    final data = (await image.toByteData())!;
    final i = ((y * image.height).floor() * image.width + (x * image.width).floor()) * 4;
    return [for (var c = 0; c < 4; c++) data.getUint8(i + c)];
  }

  Future<ui.Image> paint(EditorPhoto photo, PhotoEdit edit) {
    final size = edit.resultSize(Size(photo.image.width * 1.0, photo.image.height * 1.0));
    final recorder = ui.PictureRecorder();
    EditedPhotoPainter(
      photo: changesPhoto(edit) ? bakePhoto(photo.image, photo.blocks, edit) : photo.image,
      edit: edit,
      tone: photo.tone,
    ).paint(Canvas(recorder), size);
    return recorder.endRecording().toImage(size.width.round(), size.height.round());
  }

  testWidgets('the preview changes colours exactly as PhotoTone.kt', (tester) async {
    await tester.runAsync(() async {
      final cases = File('test/fixtures/tone_cases.csv')
          .readAsLinesSync()
          .where((l) => l.isNotEmpty && !l.startsWith('#'))
          .toList();
      final program = await ui.FragmentProgram.fromAsset('shaders/photo_tone.frag');
      for (final line in cases) {
        final [tone, before, after] = [
          for (final part in line.split('|')) part.split(' ').map(double.parse).toList(),
        ];
        final source = ui.PictureRecorder();
        Canvas(source).drawPaint(
          Paint()
            ..color =
                Color.fromARGB(255, before[0].toInt(), before[1].toInt(), before[2].toInt()),
        );
        final photo = await source.endRecording().toImage(8, 8);
        final edit = PhotoEdit(
          adjustments: {
            Adjustment.highlights: tone[0],
            Adjustment.shadows: tone[1],
            Adjustment.vibrance: tone[2],
          },
          mix: {
            for (final b in ColorBand.values)
              b: BandShift(
                hue: tone[4 + b.index * 3],
                saturation: tone[5 + b.index * 3],
                light: tone[6 + b.index * 3],
              ),
          },
        );
        final recorder = ui.PictureRecorder();
        EditedPhotoPainter(photo: photo, edit: edit, tone: program)
            .paint(Canvas(recorder), const Size(8, 8));
        final got = await pixel(await recorder.endRecording().toImage(8, 8), 0.5, 0.5);
        for (var i = 0; i < 3; i++) {
          expect(got[i], closeTo(after[i], 2), reason: line);
        }
      }
    });
  });

  testWidgets('hidden places, lines and words stay where they were put when turned',
      (tester) async {
    await tester.runAsync(() async {
      final photo = await prepareEditorPhoto(await drawPhoto());
      const line = Stroke(
        points: [Offset(0.1, 0.2), Offset(0.2, 0.2)],
        brush: Brush.pen,
        color: 0xFF00FF00,
        width: 0.1,
      );
      final edit = const PhotoEdit().withStrokes([line]);
      Future<void> greenAt(PhotoEdit e, double x, double y) async {
        final [r, g, b, _] = await pixel(await paint(photo, e), x, y);
        expect(g, greaterThan(math.max(r, b) + 100), reason: '$x, $y');
      }

      await greenAt(edit, 0.15, 0.2);
      await greenAt(edit.flipped(), 0.85, 0.2);
      await greenAt(edit.turned(), 0.8, 0.15);
      await greenAt(edit.withCrop(const Rect.fromLTWH(0, 0, 0.5, 0.5)), 0.3, 0.4);

      final word = const PhotoEdit()
          .withTexts([const PhotoText(text: 'A', place: Offset(0.2, 0.3))]);
      expect(word.turned().texts.single.place, offsetMoreOrLessEquals(const Offset(0.7, 0.2)));
      expect(word.flipped().texts.single.place, offsetMoreOrLessEquals(const Offset(0.8, 0.3)));
      const size = Size(400, 300);
      expect(textAt(const Offset(80, 90), word, photoRect(size, word, size)), 0);
      expect(textAt(const Offset(300, 200), word, photoRect(size, word, size)), isNull);
      photo.dispose();
    });
  });

  testWidgets('a straightened photo has no empty corners and a frame is outside it',
      (tester) async {
    await tester.runAsync(() async {
      final photo = await prepareEditorPhoto(await drawPhoto());
      for (final degrees in [-30.0, 7.0, 30.0]) {
        final image = await paint(photo, const PhotoEdit().withStraighten(degrees));
        for (final (x, y) in const [(0.003, 0.003), (0.996, 0.003), (0.003, 0.996), (0.996, 0.996)]) {
          expect((await pixel(image, x, y))[3], 255, reason: '$degrees at $x, $y');
        }
      }
      final framed = const PhotoEdit().withFrame(PhotoFrame.instant);
      final image = await paint(photo, framed);
      expect((image.width, image.height), (436, 384));
      expect((await pixel(image, 0.5, 0.95)).take(3), [0xF7, 0xF3, 0xEA]);
      final [r, _, b, _] = await pixel(image, 0.1, 0.5);
      expect(r, greaterThan(b + 40)); // The red left side of the photo.
      photo.dispose();
    });
  });

  testWidgets('what is hidden cannot be made out, and saved layers match', (tester) async {
    await tester.runAsync(() async {
      final photo = await prepareEditorPhoto(await drawPhoto());
      final edit = const PhotoEdit().withStrokes(const [
        Stroke(
          points: [Offset(0.1, 0.5), Offset(0.9, 0.5)],
          brush: Brush.hide,
          color: 0,
          width: 0.3,
        ),
      ]).withLeak(LightLeak.sunset).withDust(true).withStamp("'26 12 27");
      final layers = await drawSaveLayers(
        photo: photo.image,
        blocks: photo.blocks,
        edit: edit,
        longestSide: 6000,
      );
      Future<ui.Image> read(Uint8List png) async =>
          (await (await ui.instantiateImageCodec(png)).getNextFrame()).image;
      final onto = await read(layers.onto!);
      expect((onto.width, onto.height), (400, 300));
      expect((await pixel(onto, 0.5, 0.5))[3], 255);
      expect((await pixel(onto, 0.5, 0.1))[3], 0);
      final over = await read(layers.over!);
      expect((over.width, over.height), (4096, 3072));
      expect((await pixel(over, 0.02, 0.35))[3], greaterThan(120));
      photo.dispose();
    });
  });

  test('a face is followed when the photo is straightened', () {
    const face = Rect.fromLTWH(0.45, 0.45, 0.1, 0.1);
    final edit = const PhotoEdit().withStraighten(20);
    final moved = placeAfterTurning(face, edit, aspect: 4 / 3);
    expect(moved.center, offsetMoreOrLessEquals(const Offset(0.5, 0.5)));
    expect(moved.width, greaterThan(0.1));
    // Clockwise takes what is on the right down.
    final right = placeAfterTurning(const Rect.fromLTWH(0.7, 0.45, 0.1, 0.1), edit, aspect: 4 / 3);
    expect(right.center.dy, greaterThan(0.6));
  });

  test('dragging the crop stays inside and keeps its shape', () {
    const start = Rect.fromLTRB(0.2, 0.2, 0.8, 0.8);
    expect(dragCrop(start, const Offset(9, -9), (0, 0)), rectMoreOrLessEquals(
      const Rect.fromLTRB(0.4, 0, 1, 0.6), epsilon: 1e-9,
    ));
    expect(dragCrop(start, const Offset(-9, 9), (-1, 1)), const Rect.fromLTRB(0, 0.2, 0.8, 1));
    expect(dragCrop(start, const Offset(9, 0), (-1, 0)).width, closeTo(smallestCrop, 1e-9));
    for (final side in [(1, 1), (-1, 1), (1, -1), (-1, -1)]) {
      for (final by in const [Offset(3, 3), Offset(-3, -3), Offset(0.1, -0.05)]) {
        final r = dragCrop(cropOfRatio(start, 0.75), by, side, ratio: 0.75);
        expect(r.width / r.height, closeTo(0.75, 1e-6));
        expect(r.left >= -1e-9 && r.top >= -1e-9 && r.right <= 1 + 1e-9, isTrue);
        expect(r.bottom <= 1 + 1e-9, isTrue);
      }
    }
  });

  testWidgets('the drawn photo is turned, mirrored and cropped where the crop says',
      (tester) async {
    await tester.runAsync(() async {
      final photo = await drawPhoto();
      Future<Color> at(PhotoEdit edit, Offset place) async {
        final size = edit.resultSize(const Size(400, 300));
        final recorder = ui.PictureRecorder();
        EditedPhotoPainter(photo: photo, edit: edit).paint(Canvas(recorder), size);
        final image =
            await recorder.endRecording().toImage(size.width.round(), size.height.round());
        final data = (await image.toByteData())!;
        final x = (place.dx * image.width).floor(), y = (place.dy * image.height).floor();
        final i = (y * image.width + x) * 4;
        return Color.fromARGB(255, data.getUint8(i), data.getUint8(i + 1), data.getUint8(i + 2));
      }

      bool red(Color c) => c.r > c.b + 0.2;
      bool blue(Color c) => c.b > c.r + 0.2;
      const plain = PhotoEdit();
      expect(red(await at(plain, const Offset(0.1, 0.5))), isTrue);
      expect(blue(await at(plain.flipped(), const Offset(0.1, 0.5))), isTrue);
      // Clockwise puts the left side on top.
      expect(red(await at(plain.turned(), const Offset(0.5, 0.1))), isTrue);
      expect(blue(await at(plain.turned(), const Offset(0.5, 0.9))), isTrue);
      final right = plain.withCrop(const Rect.fromLTRB(0.75, 0, 1, 1));
      expect(blue(await at(right, const Offset(0.1, 0.5))), isTrue);
      expect(blue(await at(right.turned(), const Offset(0.5, 0.1))), isTrue);
      expect(blue(await at(right.flipped().turned(), const Offset(0.5, 0.9))), isTrue);
      photo.dispose();
    });
  });

  test('turning the small photo puts every point where the crop goes', () {
    final photo = PhotoSample(
      width: 3,
      height: 2,
      rgba: Uint8List.fromList([for (var i = 0; i < 6; i++) ...[i, 0, 0, 255]]),
    );
    List<int> points(PhotoEdit e) {
      final s = turnSample(photo, e);
      return [s.width, for (var i = 0; i < 6; i++) s.rgba[i * 4]];
    }

    const plain = PhotoEdit();
    expect(points(plain), [3, 0, 1, 2, 3, 4, 5]);
    expect(points(plain.turned()), [2, 3, 0, 4, 1, 5, 2]);
    expect(points(plain.flipped()), [3, 2, 1, 0, 5, 4, 3]);
    expect(points(plain.turned().turned()), [3, 5, 4, 3, 2, 1, 0]);
    expect(points(plain.turned().turned().turned()), [2, 2, 5, 1, 4, 0, 3]);
  });
}
