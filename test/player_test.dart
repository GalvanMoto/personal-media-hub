import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_media_hub/core/database/app_database.dart';
import 'package:personal_media_hub/core/platform/generated/system_api.g.dart';
import 'package:personal_media_hub/features/player/presentation/mini_player.dart';
import 'package:personal_media_hub/features/player/presentation/now_playing_screen.dart';
import 'package:personal_media_hub/features/player/presentation/video_player_screen.dart';

import 'support/test_app.dart';
import 'support/test_playback.dart';

void main() {
  late AppDatabase db;
  late TestPlayback playback;
  late TestPlatform platform;

  setUpAll(() => WidgetController.hitTestWarningShouldBeFatal = true);
  setUp(() {
    db = memoryDatabase();
    playback = TestPlayback();
    platform = TestPlatform(permissions: mediaPermissions(PermissionStatusDto.granted));
  });
  tearDown(() => closeDatabase(db));

  Future<void> start(WidgetTester tester, String tab, {TestPlatform? on}) async {
    await db.mediaLibraryDao.upsertMediaBatch(sampleLibrary());
    await pumpApp(tester, db: db, platform: on ?? platform, playback: playback);
    await tester.tap(find.byTooltip(tab));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  Finder inMini(Finder finder) =>
      find.descendant(of: find.byType(MiniPlayer), matching: finder);

  testWidgets('a song plays in the app with the rest of its list behind it', (tester) async {
    await start(tester, 'Music');
    expect(find.byType(MiniPlayer), findsNothing);
    await tap(tester, find.text('Nine Lanterns'));

    expect(platform.opened, isEmpty, reason: 'nothing is handed to another app');
    expect(playback.items, hasLength(6));
    expect(playback.item?.title, 'Nine Lanterns');
    expect(playback.item?.artist, 'The Harbour Quartet');
    expect(inMini(find.text('Nine Lanterns')), findsOneWidget);

    await tap(tester, inMini(find.byTooltip('Pause')));
    expect(playback.playing, isFalse);
    await tap(tester, inMini(find.byTooltip('Next song')));
    expect(inMini(find.text(playback.item!.title)), findsOneWidget);

    await tap(tester, inMini(find.text(playback.item!.title)));
    expect(find.byType(NowPlayingScreen), findsOneWidget);
    await tap(tester, find.byTooltip('Shuffle'));
    expect(playback.shuffle, isTrue);
    await tap(tester, find.byTooltip('Repeat all'));
    expect(playback.repeat, RepeatModeDto.all);
    await tap(tester, find.byTooltip('Add to favorites'));
    expect(find.byTooltip('Remove from favorites'), findsOneWidget);
    await tap(tester, find.byTooltip('Close player'));
    expect(find.byType(NowPlayingScreen), findsNothing);

    await tester.fling(find.byType(MiniPlayer), const Offset(300, 0), 1500);
    await tester.pumpAndSettle();
    expect(playback.items, isEmpty);
    expect(find.byType(MiniPlayer), findsNothing);
  });

  testWidgets('an album plays only its own songs', (tester) async {
    await start(tester, 'Music');
    await tap(tester, find.text('Albums'));
    await tap(tester, find.text('Low Tide'));
    await tap(tester, find.text('Salt and Static'));
    expect(playback.items.map((i) => i.title), ['Paper Boats', 'Salt and Static']);
    expect(playback.index, 1);
  });

  testWidgets('a video continues where it was left, and can start over', (tester) async {
    await start(tester, 'Videos');
    await tap(tester, find.text('Beach walk'));
    expect(find.byType(VideoPlayerScreen), findsOneWidget);
    expect(platform.opened, isEmpty);
    expect(playback.positionMs, 0);

    playback
      ..positionMs = 754000
      ..report();
    await tester.pumpAndSettle();
    await back(tester);
    expect(find.byType(VideoPlayerScreen), findsNothing);
    expect(playback.items, isEmpty, reason: 'leaving the video stops it');

    await tap(tester, find.text('Beach walk'));
    expect(playback.positionMs, 754000);
    await tap(tester, find.text('Continued from 12:34. Start over'));
    expect(playback.positionMs, 0);
    await back(tester);
  });

  testWidgets('a finished video starts from the beginning', (tester) async {
    await start(tester, 'Videos');
    await tap(tester, find.text('Beach walk'));
    playback
      ..positionMs = 3500000
      ..report();
    await tester.pumpAndSettle();
    await back(tester);
    await tap(tester, find.text('Beach walk'));
    expect(playback.positionMs, 0);
    await back(tester);
  });

  testWidgets('video controls hide while playing and return on a tap', (tester) async {
    await start(tester, 'Videos');
    await tap(tester, find.text('Beach walk'));
    double opacity() => tester
        .widget<AnimatedOpacity>(
          find.ancestor(of: find.byTooltip('Rotate'), matching: find.byType(AnimatedOpacity)),
        )
        .opacity;
    expect(opacity(), 1);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(opacity(), 0);

    playback.showSubtitle('Look at the sea');
    await tester.pumpAndSettle();
    expect(find.text('Look at the sea'), findsOneWidget);

    await tester.tapAt(const Offset(200, 300));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(opacity(), 1);
    await tap(tester, find.byTooltip('Forward 10 seconds'));
    expect(playback.positionMs, 10000);
    await tap(tester, find.byTooltip('Pause'));
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(opacity(), 1, reason: 'controls stay while paused');
    await back(tester);
  });

  testWidgets('sound and subtitles can be chosen, but not ones that cannot play',
      (tester) async {
    Map<String, Object?> track(String id, String name, {bool on = false, bool ok = true}) =>
        {'id': id, 'name': name, 'selected': on, 'supported': ok};
    playback.extra = {
      'audioTracks': [track('1:0', 'Telugu, 5.1 surround', on: true), track('2:0', 'Hindi')],
      'textTracks': [track('3:0', 'English'), track('4:0', 'French', ok: false)],
    };
    await start(tester, 'Videos');
    await tap(tester, find.text('Beach walk'));
    await tap(tester, find.byTooltip('Sound and subtitles'));
    await tester.tap(find.text('French'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(playback.selectedTracks, isEmpty);
    await tap(tester, find.text('Hindi'));
    expect(playback.selectedTracks, ['2:0']);
    await back(tester);
  });

  testWidgets('sound can go to several devices, and back to automatic', (tester) async {
    await start(tester, 'Music');
    await tap(tester, find.text('Nine Lanterns'));
    await tap(tester, inMini(find.text('Nine Lanterns')));
    await tap(tester, find.byTooltip('Play on'));
    await tap(tester, find.text('Buds'));
    await tap(tester, find.text('This phone'));
    expect([for (final o in playback.outputs) if (o.selected) o.id], [1, 2]);

    playback.unplug(2);
    await tester.pumpAndSettle();
    expect(find.text('Buds'), findsNothing);
    await tap(tester, find.text('Automatic'));
    expect(playback.outputs.any((o) => o.selected), isFalse);
    await tap(tester, find.text('Two Bluetooth headphones'));
    expect(playback.sharingOpened, 1);
  });

  testWidgets('a video that cannot play says so and offers another app', (tester) async {
    playback.extra = {'playing': false, 'error': 'unsupported'};
    await start(tester, 'Videos');
    await tap(tester, find.text('Beach walk'));
    expect(
      find.text("This phone can't decode this file. Another app may be able to."),
      findsOneWidget,
    );
    await tap(tester, find.widgetWithText(TextButton, 'Open in another app'));
    expect(platform.opened, ['content://media/video/1']);
    await back(tester);
  });

  testWidgets('files in a folder play too, by their own name', (tester) async {
    SafEntryDto entry(String name, String mime) => SafEntryDto(
          uri: 'doc://$name',
          name: name,
          mimeType: mime,
          isDirectory: false,
          sizeBytes: 2048,
          lastModifiedMs: 0,
        );
    final folders = TestPlatform(
      permissions: mediaPermissions(PermissionStatusDto.granted),
      safFolders: [
        SafFolderDto(uri: 'tree://docs', displayName: 'Docs', canWrite: true, persistedAtMs: 0),
      ],
      safEntries: {
        null: [entry('Talk.mp3', 'audio/mpeg'), entry('Plan.pdf', 'application/pdf')],
      },
    );
    await start(tester, 'Browse', on: folders);
    await tap(tester, find.text('Docs'));
    await tap(tester, find.text('Talk.mp3'));
    expect(playback.item?.uri, 'doc://Talk.mp3');
    expect(inMini(find.text('Talk.mp3')), findsOneWidget);
    await tap(tester, find.text('Plan.pdf'));
    expect(folders.opened, ['doc://Plan.pdf']);
  });

  const sizes = {
    'small phone': Size(360, 640),
    'phone': Size(411, 904),
    'phone landscape': Size(904, 411),
    'tablet': Size(1280, 800),
  };
  for (final MapEntry(key: name, value: size) in sizes.entries) {
    testWidgets('the players fit on a $name with large text', (tester) async {
      await db.mediaLibraryDao.upsertMediaBatch(sampleLibrary());
      await pumpApp(
        tester,
        db: db,
        platform: platform,
        playback: playback,
        size: size,
        textScale: 1.3,
      );
      Future<void> openTab(String label) async {
        final tab = size.width >= 1200 ? find.text(label).first : find.byTooltip(label);
        await tap(tester, tab);
      }

      await openTab('Music');
      await tester.scrollUntilVisible(
        find.text('Copper Wire'),
        120,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView).hitTestable(),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tap(tester, find.text('Copper Wire'));
      expect(tester.takeException(), isNull, reason: 'mini player');
      await tap(tester, inMini(find.text('Copper Wire')));
      expect(find.byType(NowPlayingScreen), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'music player');
      await back(tester);

      await openTab('Home');
      await tap(tester, find.bySemanticsLabel(RegExp('Beach walk')).first);
      if (find.byType(VideoPlayerScreen).evaluate().isNotEmpty) {
        expect(tester.takeException(), isNull, reason: 'video player');
        await back(tester);
      }
    });
  }
}
