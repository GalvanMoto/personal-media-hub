import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_media_hub/core/database/app_database.dart';
import 'package:personal_media_hub/core/database/converters.dart';
import 'package:personal_media_hub/core/platform/generated/system_api.g.dart';

import 'support/test_app.dart';

void main() {
  late AppDatabase db;

  // A tap that lands on nothing fails there, not at some later expectation.
  setUpAll(() => WidgetController.hitTestWarningShouldBeFatal = true);
  setUp(() => db = memoryDatabase());
  tearDown(() => closeDatabase(db));

  Future<TestPlatform> startWithLibrary(WidgetTester tester, {TestPlatform? platform}) async {
    await db.mediaLibraryDao.upsertMediaBatch(sampleLibrary());
    await db.mediaLibraryDao.reconcileAfterScan(
      reconcileVideo: false,
      reconcileAudio: false,
      reconcileImages: false,
      presentVideoUris: const {},
      presentAudioUris: const {},
      presentImageUris: const {},
    );
    final p = platform ??
        TestPlatform(permissions: mediaPermissions(PermissionStatusDto.granted));
    await pumpApp(tester, db: db, platform: p);
    return p;
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> openTab(WidgetTester tester, String label) => tap(tester, find.byTooltip(label));

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  testWidgets('first run: one button asks for each kind of media, then scans', (tester) async {
    final platform = TestPlatform(grantOnRequest: true);
    await pumpApp(tester, db: db, platform: platform);

    expect(find.text('Bring your media in'), findsOneWidget);
    await tap(tester, find.text('Allow access'));

    expect(platform.requested, ['media_video', 'media_audio', 'media_images']);
    expect(platform.scans, greaterThan(0));
    expect(find.text('Bring your media in'), findsNothing);
    // Nothing left to do, so nothing about scanning is shown.
    expect(find.text('Scan now'), findsNothing);
  });

  testWidgets('every library tab explains missing access and offers the way in', (tester) async {
    await pumpApp(tester, db: db, platform: TestPlatform());
    for (final (tab, what) in [('Videos', 'videos'), ('Music', 'music'), ('Photos', 'photos')]) {
      await openTab(tester, tab);
      expect(find.text('Allow access to your $what'), findsOneWidget);
    }
    await openTab(tester, 'Browse');
    expect(find.text('Your folders'), findsOneWidget);
  });

  testWidgets('refused access leads to Settings instead of a dead button', (tester) async {
    final platform = TestPlatform();
    await pumpApp(tester, db: db, platform: platform);
    await openTab(tester, 'Videos');
    await tap(tester, find.text('Allow access'));
    expect(find.text('Open Settings'), findsOneWidget);
  });

  testWidgets('home shows recent files, library counts and measured storage', (tester) async {
    await startWithLibrary(tester);
    expect(find.text('Recently added'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('128.0 GB used'), 200);
    expect(find.text('128.0 GB free'), findsOneWidget);
  });

  testWidgets('a genre opens the songs in it, and back returns to the list', (tester) async {
    await startWithLibrary(tester);
    await openTab(tester, 'Music');
    await tester.ensureVisible(find.text('Genres'));
    await tap(tester, find.text('Genres'));
    await tap(tester, find.text('Jazz'));
    expect(find.text('Nine Lanterns'), findsOneWidget);
    expect(find.text('Copper Wire'), findsNothing);

    await back(tester);
    expect(find.text('Electronic'), findsOneWidget);
    await back(tester);
    expect(find.text('Recently added'), findsOneWidget);
  });

  testWidgets('songs can be picked, put in a new playlist and taken out again', (tester) async {
    await startWithLibrary(tester);
    await openTab(tester, 'Music');
    await tester.longPress(find.text('Copper Wire'));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Paper Boats'));
    expect(find.text('2 selected'), findsOneWidget);

    await tap(tester, find.byTooltip('Add to playlist'));
    await tester.enterText(find.byType(TextField).last, 'Drive');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Create'));
    expect(find.text('Added 2 songs to Drive'), findsOneWidget);
    expect(find.text('2 selected'), findsNothing);

    await tester.ensureVisible(find.text('Playlists'));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Playlists'));
    expect(find.text('2 songs'), findsOneWidget);
    await tap(tester, find.text('Drive'));
    await tap(tester, find.byTooltip('More').first);
    await tap(tester, find.text('Remove from this playlist'));
    expect(find.byTooltip('More'), findsOneWidget);
  });

  testWidgets('an empty playlist is filled by tapping songs', (tester) async {
    await startWithLibrary(tester);
    await openTab(tester, 'Music');
    await tester.ensureVisible(find.text('Playlists'));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Playlists'));
    await tap(tester, find.text('New playlist'));
    await tester.enterText(find.byType(TextField).last, 'Drive');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Create'));

    await tap(tester, find.text('Pick songs'));
    expect(find.text('Add to Drive'), findsOneWidget);
    await back(tester);
    expect(find.text('This playlist is empty'), findsOneWidget);

    await tap(tester, find.text('Pick songs'));
    await tap(tester, find.text('Copper Wire'));
    expect(find.text('1 selected'), findsOneWidget);
    expect(find.byTooltip('Delete'), findsNothing);
    await tap(tester, find.byTooltip('Add to playlist'));
    expect(find.text('Added to Drive'), findsOneWidget);
    expect(find.text('Copper Wire'), findsOneWidget);
    expect(find.text('Paper Boats'), findsNothing);
  });

  testWidgets('deleting asks Android once, then says what happened', (tester) async {
    final platform = await startWithLibrary(tester);
    await openTab(tester, 'Videos');
    await tester.longPress(find.text('Beach walk'));
    await tester.pumpAndSettle();
    await tap(tester, find.byTooltip('Delete'));

    expect(platform.deleted, [
      ['content://media/video/1'],
    ]);
    expect(find.text('Deleted 1 video'), findsOneWidget);
    expect(find.text('Beach walk'), findsNothing);
  });

  testWidgets('a cancelled delete keeps the files and the selection', (tester) async {
    await startWithLibrary(
      tester,
      platform: TestPlatform(
        permissions: mediaPermissions(PermissionStatusDto.granted),
        deletes: false,
      ),
    );
    await openTab(tester, 'Videos');
    await tester.longPress(find.text('Beach walk'));
    await tester.pumpAndSettle();
    await tap(tester, find.byTooltip('Delete'));
    expect(find.text('Nothing was deleted'), findsOneWidget);
    expect(find.text('Beach walk'), findsOneWidget);
    expect(find.text('1 selected'), findsOneWidget);

    await back(tester);
    expect(find.text('1 selected'), findsNothing);
    expect(find.text('Videos'), findsWidgets);
  });

  testWidgets('photos page through the viewer and can be favourited', (tester) async {
    await startWithLibrary(tester);
    await openTab(tester, 'Photos');
    await tap(tester, find.bySemanticsLabel('IMG_2000.jpg').first);
    expect(find.text('1 of 40'), findsOneWidget);
    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1200);
    await tester.pumpAndSettle();
    expect(find.text('2 of 40'), findsOneWidget);

    await tap(tester, find.byTooltip('Add to favorites'));
    expect(find.byTooltip('Remove from favorites'), findsOneWidget);
    await back(tester);
    expect(find.text('2 of 40'), findsNothing);
    await tester.ensureVisible(find.text('Favorites'));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Favorites'));
    expect(find.bySemanticsLabel('IMG_2001.jpg'), findsWidgets);
  });

  testWidgets('limited photo access says so and offers to pick more', (tester) async {
    await pumpApp(
      tester,
      db: db,
      platform: TestPlatform(
        permissions: mediaPermissions(
          PermissionStatusDto.notRequested,
          photos: PermissionStatusDto.limitedAccess,
        ),
      ),
    );
    await openTab(tester, 'Photos');
    expect(find.text('Only the photos you picked are shown'), findsOneWidget);
    expect(find.text('Pick more'), findsOneWidget);
  });

  testWidgets('a media folder opens in the right tab and can be hidden', (tester) async {
    await startWithLibrary(tester);
    await openTab(tester, 'Browse');
    await tester.scrollUntilVisible(find.text('Screen recordings'), 120);
    await tester.pumpAndSettle();
    await tap(tester, find.text('Screen recordings'));
    expect(find.text('Cat vs vacuum'), findsOneWidget);
    expect(find.text('Beach walk'), findsNothing);

    await openTab(tester, 'Browse');
    await tester.scrollUntilVisible(find.text('Screen recordings'), 120);
    await tester.pumpAndSettle();
    final row = find.ancestor(of: find.text('Screen recordings'), matching: find.byType(InkWell));
    await tap(
      tester,
      find.descendant(of: row.first, matching: find.byTooltip('More')),
    );
    await tap(tester, find.text('Hide from library'));
    expect(find.text('Screen recordings is hidden from your library'), findsOneWidget);
    final visible = await db.mediaLibraryDao.watchFolders(type: MediaType.video).first;
    expect(visible.map((f) => f.displayName), ['Camera']);
  });

  testWidgets('back climbs out of folders one level at a time', (tester) async {
    SafEntryDto entry(String name, {bool folder = false}) => SafEntryDto(
          uri: 'doc://$name',
          name: name,
          mimeType: folder ? 'vnd.android.document/directory' : 'application/pdf',
          isDirectory: folder,
          sizeBytes: 2048,
          lastModifiedMs: 0,
        );
    await pumpApp(
      tester,
      db: db,
      platform: TestPlatform(
        safFolders: [
          SafFolderDto(uri: 'tree://docs', displayName: 'Docs', canWrite: true, persistedAtMs: 0),
        ],
        safEntries: {
          null: [entry('Trips', folder: true)],
          'doc://Trips': [entry('Tickets.pdf')],
        },
      ),
    );
    await openTab(tester, 'Browse');
    await tap(tester, find.text('Docs'));
    await tap(tester, find.text('Trips'));
    expect(find.text('Tickets.pdf'), findsOneWidget);
    await back(tester);
    expect(find.text('Trips'), findsOneWidget);
    await back(tester);
    expect(find.text('Your folders'), findsOneWidget);
  });

  testWidgets('sliding along the tabs opens the one under the finger on release', (tester) async {
    await startWithLibrary(tester);
    expect(find.text('Recently added'), findsOneWidget);

    final from = tester.getCenter(find.byTooltip('Home'));
    final gesture = await tester.startGesture(from);
    final target = tester.getCenter(find.byTooltip('Browse'));
    for (var step = 1; step <= 8; step++) {
      await gesture.moveTo(Offset.lerp(from, target, step / 8)!);
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.text('Recently added'), findsOneWidget, reason: 'nothing opens before release');
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('Your folders'), findsOneWidget);
    expect(find.text('Recently added'), findsNothing);
  });

  testWidgets('the back gesture drags the page and can be cancelled or finished', (tester) async {
    await startWithLibrary(tester);
    await tap(tester, find.byTooltip('Settings'));
    final left = tester.getTopLeft(find.text('Appearance')).dx;

    Future<void> send(String method, [double? progress]) =>
        tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          'flutter/backgesture',
          const StandardMethodCodec().encodeMethodCall(
            MethodCall(
              method,
              progress == null
                  ? null
                  : {'touchOffset': <double>[5, 300], 'progress': progress, 'swipeEdge': 0},
            ),
          ),
          (_) {},
        );

    await send('startBackGesture', 0);
    await send('updateBackGestureProgress', 0.6);
    await tester.pump();
    expect(tester.getTopLeft(find.text('Appearance')).dx, greaterThan(left + 40));
    await send('cancelBackGesture');
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Appearance')).dx, left);

    await send('startBackGesture', 0);
    await send('updateBackGestureProgress', 0.6);
    await send('commitBackGesture');
    await tester.pumpAndSettle();
    expect(find.text('Appearance'), findsNothing);
    expect(find.text('Recently added'), findsOneWidget);
  });

  testWidgets('search finds files, remembers opened results and handles no matches',
      (tester) async {
    final platform = await startWithLibrary(tester);
    await tap(tester, find.byTooltip('Search library'));
    expect(find.text('Find anything on this phone'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('No matches for "zzz"'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'lantern');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Nine Lanterns'));
    expect(platform.opened, isEmpty);
    expect(find.byTooltip('Close player'), findsOneWidget);
    await back(tester);

    await tap(tester, find.byTooltip('Clear search'));
    expect(find.text('Recent searches'), findsOneWidget);
    expect(find.text('lantern'), findsOneWidget);
  });

  testWidgets('settings change the theme and accent straight away', (tester) async {
    await pumpApp(tester, db: db, platform: TestPlatform());
    await tap(tester, find.byTooltip('Settings'));
    await tap(tester, find.text('Light'));
    await tap(tester, find.text('Teal'));
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.theme?.brightness, Brightness.light);
    expect(await db.foundationDao.checkSchemaVersion(), 2);
  });

  testWidgets('permissions use plain words for each state', (tester) async {
    await pumpApp(
      tester,
      db: db,
      platform: TestPlatform(
        permissions: mediaPermissions(
          PermissionStatusDto.notRequested,
          photos: PermissionStatusDto.limitedAccess,
        ),
      ),
    );
    await tap(tester, find.byTooltip('Settings'));
    await tester.scrollUntilVisible(find.text('Permissions'), 200);
    await tester.pumpAndSettle();
    await tap(tester, find.text('Permissions'));
    expect(find.text('Not allowed yet'), findsNWidgets(2));
    expect(find.text('Only the items you picked'), findsOneWidget);
    expect(find.text('Allowed'), findsOneWidget);
  });
}
