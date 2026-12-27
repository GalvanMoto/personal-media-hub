import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_media_hub/core/database/app_database.dart';
import 'package:personal_media_hub/core/di/providers.dart';
import 'package:personal_media_hub/core/platform/generated/system_api.g.dart';
import 'package:personal_media_hub/features/photos/presentation/photo_viewer_screen.dart';
import 'package:personal_media_hub/shared/widgets/gallery_grid.dart';
import 'package:personal_media_hub/shared/widgets/media_feed.dart';
import 'package:personal_media_hub/shared/widgets/real_thumbnail.dart';

import 'support/test_app.dart';

void main() {
  group('zoomed photo', () {
    const screen = Size(400, 800);
    Matrix4 at(double scale, double x, double y) => Matrix4.identity()
      ..translateByDouble(x, y, 0, 1)
      ..scaleByDouble(scale, scale, scale, 1);
    (double, double) kept(Matrix4 m, double aspect) {
      final s = keepPhotoInView(m, screen, aspect).storage;
      return (s[12], s[13]);
    }

    test('a wide photo lower than the screen stays in the middle', () {
      // 400 × 200 on screen, so 1000 × 500 at 2.5: 150 above and below.
      final (x, y) = kept(at(2.5, -300, 400), 2);
      expect(x, closeTo(-300, 0.01));
      expect(y + 300 * 2.5, closeTo(150, 0.01));
    });

    test('a photo larger than the screen never leaves a gap', () {
      // 400 × 200 on screen, 2400 × 1200 at 6. Its top is at y + 300 * 6.
      expect(kept(at(6, 500, 0), 2).$1, 0);
      expect(kept(at(6, -5000, 0), 2).$1, closeTo(400 - 2400, 0.01));
      expect(kept(at(6, 0, 0), 2).$2 + 1800, closeTo(0, 0.01));
      expect(kept(at(6, 0, -5000), 2).$2 + 1800, closeTo(800 - 1200, 0.01));
    });

    test('a photo already in view is not touched, nor is one of unknown size', () {
      final inView = at(6, -200, -2000);
      expect(identical(keepPhotoInView(inView, screen, 2), inView), isTrue);
      final unknown = at(2, 900, 900);
      expect(identical(keepPhotoInView(unknown, screen, 0), unknown), isTrue);
    });
  });

  group('gallery layout', () {
    const shapes = [0.75, 1.33, 0.56, 1.78, 0.75, 3.6, 0.75, 1.0];
    GalleryLayout layoutOf(List<GallerySection> sections, double rowHeight) => GalleryLayout(
          sections: sections,
          aspects: [
            for (var i = 0; i < sections.fold(0, (n, s) => n + s.count); i++)
              shapes[i % shapes.length],
          ],
          width: 411,
          rowHeight: rowHeight,
          headerExtent: 44,
        );

    for (final (height, zoom) in [(250.0, 1.0), (130.0, 1.0), (130.0, 1.23), (56.0, 0.8)]) {
      test('rows of $height at $zoom find exactly what is on screen', () {
        final layout = layoutOf(
          const [
            (title: 'Today', count: 1),
            (title: 'Yesterday', count: 23),
            (title: 'June 2026', count: 9),
          ],
          height,
        ).zoomed(zoom, 120);
        expect(layout.childCount, 36);
        expect(layout.titleAt(0), 'Today');
        expect(layout.itemAt(0), isNull);
        expect(layout.itemAt(1), 0);
        expect(layout.titleAt(2), 'Yesterday');
        expect(layout.itemAt(35), 32);

        final tiles = [for (var i = 0; i < 36; i++) layout.getGeometryForChildIndex(i)];
        for (var top = 0.0; top < layout.extent; top += 7) {
          final bottom = top + 300;
          final first = layout.getMinChildIndexForScrollOffset(top);
          final last = layout.getMaxChildIndexForScrollOffset(bottom);
          for (final (i, t) in tiles.indexed) {
            if (t.trailingScrollOffset > top && t.scrollOffset < bottom) {
              expect(i, inInclusiveRange(first, last), reason: 'tile $i at $top');
            }
          }
        }
        expect(tiles.last.trailingScrollOffset, lessThanOrEqualTo(layout.extent));
        for (final (i, t) in tiles.indexed) {
          if (layout.itemAt(i) == null) continue;
          final x = t.crossAxisOffset + t.crossAxisExtent / 2;
          expect(layout.childAt(t.scrollOffset + 1, x), i);
        }
      });
    }

    test('pictures keep their shape and fill the width', () {
      final layout = layoutOf(const [(title: null, count: 40)], 130);
      final rows = <double, List<SliverGridGeometry>>{};
      for (var i = 0; i < 40; i++) {
        final g = layout.getGeometryForChildIndex(i);
        rows.putIfAbsent(g.scrollOffset, () => []).add(g);
        expect(
          g.crossAxisExtent / g.mainAxisExtent,
          closeTo(GalleryLayout.shape(shapes[i % shapes.length]), 0.001),
        );
      }
      for (final row in rows.values.take(rows.length - 1)) {
        expect(row.first.crossAxisOffset, 0);
        expect(row.last.crossAxisOffset + row.last.crossAxisExtent, closeTo(411, 0.01));
        expect(row.first.mainAxisExtent, inInclusiveRange(70, 200));
      }
    });

    test('a single picture is not blown up to the full width', () {
      final layout = layoutOf(const [(title: null, count: 1)], 130);
      expect(layout.tileSize(0), const Size(97.5, 130));
    });
  });

  test('small tiles load small pictures and large tiles sharp ones', () {
    expect(RealThumbnail.edgeFor(44, 2.625, high: false), 192);
    expect(RealThumbnail.edgeFor(101, 2.625, high: false), 320);
    expect(RealThumbnail.edgeFor(204, 2.625, high: false), 512);
    expect(RealThumbnail.edgeFor(204, 2.625, high: true), 768);
    expect(RealThumbnail.edgeFor(900, 3, high: true), 1024);
  });

  group('in the app', () {
    late AppDatabase db;
    setUp(() => db = memoryDatabase());
    tearDown(() => closeDatabase(db));

    Future<void> start(WidgetTester tester, String tab) async {
      await db.mediaLibraryDao.upsertMediaBatch(sampleLibrary());
      await pumpApp(
        tester,
        db: db,
        platform: TestPlatform(permissions: mediaPermissions(PermissionStatusDto.granted)),
      );
      await tester.tap(find.byTooltip(tab));
      await tester.pumpAndSettle();
    }

    Finder thumb(String uri) =>
        find.byWidgetPredicate((w) => w is MediaThumb && w.contentUri == uri).hitTestable();

    /// Two fingers around [center], ending [to] times as far apart.
    Future<void> pinch(WidgetTester tester, Offset center, double to) async {
      const half = Offset(0, 60);
      final one = await tester.startGesture(center - half);
      final two = await tester.startGesture(center + half);
      for (var step = 1; step <= 10; step++) {
        final scale = 1 + (to - 1) * step / 10;
        await one.moveTo(center - half * scale);
        await two.moveTo(center + half * scale);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await one.up();
      await two.up();
      await tester.pumpAndSettle();
    }

    testWidgets('spreading two fingers enlarges the photos, and that is remembered',
        (tester) async {
      await start(tester, 'Photos');
      const uri = 'content://media/image/1';
      final before = tester.getRect(thumb(uri));
      await pinch(tester, before.center, 1.4);

      final after = tester.getRect(thumb(uri));
      expect(after.height, greaterThan(before.height * 1.1));
      expect(after.width / after.height, closeTo(before.width / before.height, 0.01));
      expect(after.top, lessThan(before.center.dy), reason: 'stays under the fingers');
      expect(after.bottom, greaterThan(before.center.dy), reason: 'stays under the fingers');
      expect(find.byType(PageView), findsNothing, reason: 'no photo opens');
      final prefs = ProviderScope.containerOf(tester.element(find.byType(Scaffold).first))
          .read(appPreferencesProvider);
      expect(prefs.asData?.value.photoGridLevel, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('pinching shrinks the photos and scrolling still works', (tester) async {
      await start(tester, 'Photos');
      const uri = 'content://media/image/1';
      await pinch(tester, tester.getCenter(thumb(uri)), 0.4);
      expect(tester.getSize(thumb('content://media/image/1')).height, closeTo(56, 14));

      await pinch(tester, const Offset(200, 500), 5);
      await pinch(tester, const Offset(200, 500), 5);
      final top = find.text('Photos').hitTestable();
      expect(top, findsWidgets);
      await tester.drag(find.byType(CustomScrollView).hitTestable(), const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(thumb('content://media/image/1'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('videos zoom too, with their names while there is room', (tester) async {
      await start(tester, 'Videos');
      expect(find.text('Beach walk'), findsOneWidget);
      await pinch(tester, tester.getCenter(thumb('content://media/video/1')), 0.2);
      expect(find.text('Beach walk'), findsNothing);
      expect(find.bySemanticsLabel(RegExp('^Beach walk')), findsOneWidget);

      await tester.longPress(thumb('content://media/video/1'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('More'));
      await tester.pumpAndSettle();
      expect(find.text('Add to favorites'), findsOneWidget);
    });

    testWidgets('an HDR photo glows only while it is open and still', (tester) async {
      await db.mediaLibraryDao.upsertMediaBatch(sampleLibrary());
      final platform = TestPlatform(permissions: mediaPermissions(PermissionStatusDto.granted))
        ..hdrPhotos.add('content://media/image/1');
      await pumpApp(tester, db: db, platform: platform);
      await tester.tap(find.byTooltip('Photos'));
      await tester.pumpAndSettle();
      final glow = find.byKey(const ValueKey<String>('hdr content://media/image/1'));
      await tester.tap(
        find
            .byWidgetPredicate((w) => w is MediaThumb && w.contentUri == 'content://media/image/1')
            .hitTestable(),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(glow, findsNothing);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(glow, findsOneWidget);
      await tester.tap(find.byTooltip('HDR is on'));
      await tester.pumpAndSettle();
      expect(glow, findsNothing);
      await tester.tap(find.byTooltip('HDR is off'));
      await tester.pumpAndSettle();
      expect(glow, findsOneWidget);

      // The next photo has none, and says nothing about it.
      await tester.fling(find.byType(PageView).last, const Offset(-300, 0), 2000);
      await tester.pumpAndSettle(const Duration(milliseconds: 300));
      expect(glow, findsNothing);
      expect(find.byTooltip('HDR is on'), findsNothing);
      await tester.fling(find.byType(PageView).last, const Offset(300, 0), 2000);
      await tester.pumpAndSettle(const Duration(milliseconds: 300));
      expect(glow, findsOneWidget);

      await tester.tap(find.byTooltip('Back'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      expect(glow, findsNothing);
      await tester.pumpAndSettle();
    });

    testWidgets('pictures keep loading during a fast scroll', (tester) async {
      final one = sampleLibrary().firstWhere((m) => m['mediaType'] == 'image');
      await db.mediaLibraryDao.upsertMediaBatch([
        for (var i = 0; i < 380; i++)
          {...one, 'contentUri': 'content://media/image/$i', 'displayName': 'photo $i.jpg'},
      ]);
      await pumpApp(
        tester,
        db: db,
        platform: TestPlatform(
          permissions: mediaPermissions(PermissionStatusDto.granted),
          thumbnailFor: (uri) => '/nowhere/${uri.hashCode}.jpg',
        ),
      );
      await tester.tap(find.byTooltip('Photos'));
      await tester.pumpAndSettle();
      // As if everything asked for so far has loaded.
      imageCache
        ..clear()
        ..clearLiveImages();
      final list = find.byType(CustomScrollView).hitTestable();
      await tester.fling(list, const Offset(0, -600), 9000);
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      final tile = tester.element(find.byType(RealThumbnail).last);
      expect(Scrollable.recommendDeferredLoadingForContext(tile), isTrue);
      expect(imageCache.pendingImageCount, inInclusiveRange(20, 40));
      await tester.pumpAndSettle();
    });

    testWidgets('small pictures are looked up for the whole page, once', (tester) async {
      await db.mediaLibraryDao.upsertMediaBatch(sampleLibrary());
      final platform = TestPlatform(
        permissions: mediaPermissions(PermissionStatusDto.granted),
        thumbnailFor: (uri) => '/nowhere/$uri.jpg',
      );
      await pumpApp(tester, db: db, platform: platform);
      await tester.tap(find.byTooltip('Photos'));
      await tester.pumpAndSettle();
      final photos = platform.smallAsked.where((u) => u.contains('/image/')).toList();
      expect(photos, hasLength(40));
      await tester.tap(find.byTooltip('Videos'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Photos'));
      await tester.pumpAndSettle();
      expect(platform.smallAsked.where((u) => u.contains('/image/')), hasLength(40));
    });

    testWidgets('photos and videos have square corners', (tester) async {
      await start(tester, 'Photos');
      expect(
        find.descendant(of: find.byType(MediaThumb), matching: find.byType(ClipRRect)),
        findsNothing,
      );
    });

    testWidgets('pulling a photo down closes it, a small pull does not', (tester) async {
      await start(tester, 'Photos');
      await tester.tap(thumb('content://media/image/1'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(PageView), const Offset(0, 60));
      await tester.pumpAndSettle();
      expect(find.byType(PageView), findsOneWidget);
      await tester.drag(find.byType(PageView), const Offset(0, 260));
      await tester.pumpAndSettle();
      expect(find.byType(PageView), findsNothing);
    });

    testWidgets('a double-tapped photo cannot be dragged off the screen', (tester) async {
      await start(tester, 'Photos');
      await tester.tap(thumb('content://media/image/1'));
      await tester.pumpAndSettle();
      final center = tester.getCenter(find.byType(PageView));
      await tester.tapAt(center);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tapAt(center);
      await tester.pumpAndSettle();
      final viewer = tester.widget<InteractiveViewer>(find.byType(InteractiveViewer).first);
      final before = viewer.transformationController!.value.clone();
      expect(before.getMaxScaleOnAxis(), closeTo(2.5, 0.01));
      await tester.dragFrom(center, const Offset(0, 3000));
      await tester.pumpAndSettle();
      final after = viewer.transformationController!.value;
      final file = tester.widget<PhotoViewerScreen>(find.byType(PhotoViewerScreen)).args.items[0];
      expect(
        identical(
          keepPhotoInView(
            after,
            tester.getSize(find.byType(PageView)),
            file.widthPx! / file.heightPx!,
          ),
          after,
        ),
        isTrue,
      );
    });

    testWidgets('swiping goes on past the photos the gallery had loaded', (tester) async {
      await start(tester, 'Photos');
      await tester.tap(thumb('content://media/image/1'));
      await tester.pumpAndSettle();
      final opened = find.byType(PhotoViewerScreen);
      final items = tester.widget<PhotoViewerScreen>(opened).args.items.take(3).toList();
      final screen = tester.element(opened);
      unawaited(Navigator.of(screen).push(
        MaterialPageRoute<void>(
          builder: (_) => PhotoViewerScreen(
            args: PhotoViewerArgs(
              items: items.take(2).toList(),
              index: 1,
              heroPrefix: 'test',
              all: Future.value(items),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('2 of 3'), findsOneWidget);
    });

    testWidgets('a zoomed photo stays, and swiping past its side goes on', (tester) async {
      await start(tester, 'Photos');
      await tester.tap(thumb('content://media/image/1'));
      await tester.pumpAndSettle();
      final viewer = tester.getRect(find.byType(PageView));
      await pinch(tester, viewer.center, 2);
      await tester.dragFrom(viewer.center, const Offset(-900, 0));
      await tester.pumpAndSettle();
      expect(find.text('1 of 40'), findsOneWidget);
      await tester.flingFrom(viewer.center, const Offset(-250, 0), 2000);
      await tester.pumpAndSettle();
      expect(find.text('2 of 40'), findsOneWidget);
    });
  });
}
