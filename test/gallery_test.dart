import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_media_hub/core/database/app_database.dart';
import 'package:personal_media_hub/core/di/providers.dart';
import 'package:personal_media_hub/core/platform/generated/system_api.g.dart';
import 'package:personal_media_hub/shared/widgets/gallery_grid.dart';
import 'package:personal_media_hub/shared/widgets/media_feed.dart';
import 'package:personal_media_hub/shared/widgets/real_thumbnail.dart';

import 'support/test_app.dart';

void main() {
  group('gallery layout', () {
    for (final (columns, zoom) in [(2, 1.0), (4, 1.0), (4, 1.23), (9, 0.8)]) {
      test('$columns columns at $zoom finds exactly what is on screen', () {
        final layout = GalleryLayout(
          sections: const [
            (title: 'Today', count: 1),
            (title: 'Yesterday', count: 23),
            (title: 'June 2026', count: 9),
          ],
          width: 411,
          columns: columns,
          headerExtent: 44,
          zoom: zoom,
          focalX: 120,
        );
        expect(layout.childCount, 36);
        expect(layout.itemAt(0), isNull);
        expect(layout.itemAt(1), 0);
        expect(layout.itemAt(2), isNull);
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
      });
    }

    test('fills the width without gaps at the sides', () {
      final layout = GalleryLayout(
        sections: const [(title: null, count: 4)],
        width: 411,
        columns: 4,
        headerExtent: 44,
      );
      final last = layout.getGeometryForChildIndex(3);
      expect(layout.getGeometryForChildIndex(0).crossAxisOffset, 0);
      expect(last.crossAxisOffset + last.crossAxisExtent, closeTo(411, 0.01));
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
      const uri = 'content://media/image/10';
      final before = tester.getRect(thumb(uri));
      await pinch(tester, before.center, 1.4);

      final after = tester.getRect(thumb(uri));
      expect(before.width, closeTo(101, 2));
      expect(after.width, closeTo(136, 2));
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
      const uri = 'content://media/image/10';
      await pinch(tester, tester.getCenter(thumb(uri)), 0.4);
      expect(tester.getSize(thumb('content://media/image/1')).width, closeTo(44, 3));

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
      await pinch(tester, tester.getCenter(thumb('content://media/video/1')), 0.5);
      expect(find.text('Beach walk'), findsNothing);
      expect(find.bySemanticsLabel(RegExp('^Beach walk')), findsOneWidget);

      await tester.longPress(thumb('content://media/video/1'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('More'));
      await tester.pumpAndSettle();
      expect(find.text('Add to favorites'), findsOneWidget);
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
