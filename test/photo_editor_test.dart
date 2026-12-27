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
        for (final tool in ['Adjust', 'Crop', 'Filters']) {
          await tapOn(tester, find.text(tool));
          expect(tester.takeException(), isNull);
        }
      });
    }
  }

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
