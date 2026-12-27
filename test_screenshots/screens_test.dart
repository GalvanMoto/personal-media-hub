@Tags(['screenshots'])
library;

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:personal_media_hub/core/database/app_database.dart';
import 'package:personal_media_hub/core/platform/generated/system_api.g.dart';
import 'package:personal_media_hub/core/router/app_routes.dart';
import 'package:personal_media_hub/features/photos/application/editor_photo.dart';
import 'package:personal_media_hub/core/theme/app_theme.dart';

import '../test/support/test_app.dart';
import '../test/support/test_playback.dart';

/// Pictures of the main pages for review. Run with `--update-goldens`; the images are
/// output, not something to compare against. The artwork is generated here.
void main() {
  late AppDatabase db;
  late Directory artwork;

  Future<void> loadFont(String family, List<String> files) async {
    final root = Platform.environment['FLUTTER_ROOT'];
    final loader = FontLoader(family);
    for (final file in files) {
      final bytes = File('$root/bin/cache/artifacts/material_fonts/$file').readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }

  Future<void> paintArtwork(int i) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const size = 320.0;
    final hue = (i * 47) % 360.0;
    Color tone(double h, double s, double l) => HSLColor.fromAHSL(1, h % 360, s, l).toColor();
    canvas
      ..drawRect(
        const Rect.fromLTWH(0, 0, size, size),
        Paint()
          ..shader = ui.Gradient.linear(
            Offset.zero,
            const Offset(0, size),
            [tone(hue, 0.5, 0.68), tone(hue + 30, 0.45, 0.38)],
          ),
      )
      ..drawCircle(Offset(70 + (i * 53) % 180, 95), 34, Paint()..color = tone(hue + 40, 0.8, 0.86));
    final hills = Path()
      ..moveTo(0, 210)
      ..quadraticBezierTo(90, 150 + i % 5 * 12, 180, 220)
      ..quadraticBezierTo(250, 260, size, 190)
      ..lineTo(size, size)
      ..lineTo(0, size)
      ..close();
    canvas.drawPath(hills, Paint()..color = tone(hue + 200, 0.35, 0.24));
    final image = await recorder.endRecording().toImage(320, 320);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('${artwork.path}/$i.png').writeAsBytesSync(png!.buffer.asUint8List());
  }

  setUpAll(() async {
    const roboto = ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf'];
    await loadFont('sans-serif', roboto);
    await loadFont('Roboto', roboto);
    await loadFont('MaterialIcons', ['MaterialIcons-Regular.otf']);
    artwork = Directory.systemTemp.createTempSync('artwork');
  });
  setUp(() => db = memoryDatabase());
  tearDown(() => closeDatabase(db));
  tearDownAll(() => artwork.deleteSync(recursive: true));

  // The accent this phone's wallpaper gives.
  const palette = SystemPalette(
    darkAccent: Color(0xFFFFB3AD),
    onDarkAccent: Color(0xFF68000D),
    darkContainer: Color(0xFF4A1218),
    lightAccent: Color(0xFFB32829),
    lightContainer: Color(0xFFFFDAD6),
  );

  Future<void> shoot(
    WidgetTester tester,
    String set,
    Map<String, String> pages, {
    required Size size,
    Future<void> Function(GoRouter router)? after,
    Brightness brightness = Brightness.dark,
    bool withLibrary = true,
    TestPlayback? playback,
  }) async {
    debugDisableShadows = false;
    await tester.runAsync(() async {
      for (var i = 0; i < 12; i++) {
        await paintArtwork(i);
      }
    });
    if (withLibrary) await db.mediaLibraryDao.upsertMediaBatch(sampleLibrary());
    await pumpApp(
      tester,
      db: db,
      platform: TestPlatform(
        permissions: withLibrary ? mediaPermissions(PermissionStatusDto.granted) : null,
        thumbnailFor: (uri) => '${artwork.path}/${uri.hashCode.abs() % 12}.png',
      ),
      playback: playback,
      size: size,
      textScale: 0.9,
      brightness: brightness,
      palette: palette,
    );
    final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
    for (final MapEntry(key: name, value: route) in pages.entries) {
      router.go(route);
      await tester.pumpAndSettle();
      // Real time for image files to be read and decoded.
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
        await tester.pumpAndSettle();
      }
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('out/$set-$name.png'),
      );
    }
    await after?.call(router);
    debugDisableShadows = true;
  }

  const main = {
    'home': AppRoutes.home,
    'videos': AppRoutes.videos,
    'music': AppRoutes.audio,
    'photos': AppRoutes.photos,
    'browse': AppRoutes.browse,
  };

  testWidgets('phone, night', (tester) async {
    await shoot(
      tester,
      'night',
      {
        ...main,
        'settings': AppRoutes.settings,
        'permissions': AppRoutes.settingsPermissions,
      },
      size: const Size(411, 904),
    );
  });

  for (final (name, size) in [
    ('night', const Size(411, 904)),
    ('landscape', const Size(904, 411)),
  ]) {
    testWidgets('photo editor, $name', (tester) async {
      debugDisableShadows = false;
      final photo = await tester.runAsync(() async {
        await paintArtwork(3);
        final bytes = File('${artwork.path}/3.png').readAsBytesSync();
        final codec = await ui.instantiateImageCodec(bytes);
        return prepareEditorPhoto((await codec.getNextFrame()).image);
      });
      await db.mediaLibraryDao.upsertMediaBatch(sampleLibrary());
      await pumpApp(
        tester,
        db: db,
        platform: TestPlatform(permissions: mediaPermissions(PermissionStatusDto.granted)),
        size: size,
        textScale: 0.9,
        palette: palette,
        editorPhoto: photo,
      );
      final file = await db.mediaLibraryDao.fileByContentUri('content://media/image/1');
      final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
      unawaited(router.push(AppRoutes.photoEditor, extra: file));
      await tester.pumpAndSettle();
      Future<void> picture(String page) => expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile('out/editor-$name-$page.png'),
          );
      await tester.tap(find.text('Album'));
      await tester.pumpAndSettle();
      await picture('1-filters');
      await tester.tap(find.text('Adjust'));
      await tester.pumpAndSettle();
      await picture('2-adjust');
      await tester.tap(find.text('Crop'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Close-up'));
      await tester.pumpAndSettle();
      await picture('3-crop');
      Future<void> open(String tool) async {
        await tester.ensureVisible(find.text(tool));
        await tester.pumpAndSettle();
        await tester.tap(find.text(tool));
        await tester.pumpAndSettle();
      }

      await open('Colors');
      await picture('4-colors');
      await open('Effects');
      for (final one in ['Sunset', 'Dust', 'Date', 'Instant']) {
        await open(one);
      }
      await picture('5-effects');
      await open('Blur');
      await open('Around');
      await picture('6-blur');
      await open('Text');
      await open('Add text');
      await tester.enterText(find.byType(TextField), 'Goa 2026');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      await picture('7-text');
      await open('Draw');
      final middle = tester.getCenter(find.bySemanticsLabel('Photo. Draw with a finger'));
      await tester.dragFrom(middle + const Offset(-60, 50), const Offset(120, 10));
      await open('Hide');
      await tester.dragFrom(middle + const Offset(-60, -40), const Offset(100, 0));
      await tester.pumpAndSettle();
      await picture('8-draw');
      debugDisableShadows = true;
    });
  }

  // Halfway through each movement, where a mistake would otherwise go unseen.
  for (final brightness in Brightness.values) {
    testWidgets('phone, motion, ${brightness.name}', (tester) async {
      Future<void> picture(String name) => expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile('out/motion-${brightness.name}-$name.png'),
          );
      await shoot(
        tester,
        'motion-${brightness.name}',
        {'photos': AppRoutes.photos},
        size: const Size(411, 904),
        brightness: brightness,
        after: (router) async {
          await tester.drag(find.byType(CustomScrollView).hitTestable(), const Offset(0, -260));
          await tester.pumpAndSettle();
          await picture('1-scrolled');

          final from = tester.getCenter(find.byTooltip('Photos'));
          final finger = await tester.startGesture(from);
          for (var step = 1; step <= 5; step++) {
            await finger.moveTo(from - Offset(34.0 * step, 0));
            await tester.pump(const Duration(milliseconds: 16));
          }
          await picture('2-sliding');
          await finger.up();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 70));
          await picture('3-changing-tab');
          await tester.pumpAndSettle();

          final pull = await tester.startGesture(const Offset(200, 400));
          for (var step = 0; step < 8; step++) {
            await pull.moveBy(const Offset(0, 40));
            await tester.pump(const Duration(milliseconds: 16));
          }
          await picture('4-stretched');
          await pull.up();
          await tester.pumpAndSettle();

          unawaited(router.push(AppRoutes.settings));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 70));
          await picture('5-page-sliding-in');
          await tester.pumpAndSettle();
        },
      );
    });
  }

  for (final (name, size) in [
    ('night', const Size(411, 904)),
    ('landscape', const Size(904, 411)),
    ('tablet', const Size(1280, 800)),
  ]) {
    testWidgets('players, $name', (tester) async {
      Future<void> picture(String page) async {
        for (var i = 0; i < 4; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
          await tester.pumpAndSettle();
        }
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('out/$name-player-$page.png'),
        );
      }

      final playback = TestPlayback()..durationMs = 187000;
      await shoot(
        tester,
        '$name-player',
        {'0-music': AppRoutes.audio},
        size: size,
        playback: playback,
        after: (router) async {
          await tester.tap(find.text('Nine Lanterns'));
          await tester.pumpAndSettle();
          playback
            ..positionMs = 71000
            ..report();
          await tester.pumpAndSettle();
          await picture('1-mini');
          unawaited(router.push(AppRoutes.nowPlaying));
          await tester.pumpAndSettle();
          await picture('2-music');
          router.pop();
          await tester.pumpAndSettle();
          router.go(AppRoutes.videos);
          await tester.pumpAndSettle();
          playback.durationMs = 7440000;
          await tester.tap(find.text('Beach walk'));
          await tester.pumpAndSettle();
          playback
            ..positionMs = 2520000
            ..report()
            ..showSubtitle('We should have brought the big umbrella.');
          await tester.pumpAndSettle();
          await picture('3-video');
          router.pop();
          await tester.pumpAndSettle();
        },
      );
    });
  }

  testWidgets('phone, day', (tester) async {
    await shoot(
      tester,
      'day',
      {...main, 'settings': AppRoutes.settings},
      size: const Size(411, 904),
      brightness: Brightness.light,
    );
  });

  testWidgets('phone, first run', (tester) async {
    await shoot(tester, 'first-run', main, size: const Size(411, 904), withLibrary: false);
  });

  testWidgets('phone, landscape', (tester) async {
    await shoot(tester, 'landscape', main, size: const Size(904, 411));
  });

  testWidgets('tablet', (tester) async {
    await shoot(
      tester,
      'tablet',
      {...main, 'settings': AppRoutes.settings},
      size: const Size(1280, 800),
    );
  });
}
