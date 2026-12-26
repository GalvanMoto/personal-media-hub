import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_media_hub/app/app.dart';
import 'package:personal_media_hub/core/database/app_database.dart';
import 'package:personal_media_hub/core/di/providers.dart';
import 'package:personal_media_hub/core/platform/device_diagnostics_service.dart';
import 'package:personal_media_hub/core/preview/preview_fixtures.dart';
import 'package:personal_media_hub/core/theme/app_theme.dart';
import 'package:personal_media_hub/shared/models/device_diagnostics.dart';
import 'package:personal_media_hub/shared/models/media_models.dart';
import 'package:personal_media_hub/shared/widgets/mini_player.dart';

class _FakeDiagnosticsService implements DeviceDiagnosticsService {
  const _FakeDiagnosticsService();

  @override
  Future<DeviceDiagnostics> fetchDiagnostics() async => const DeviceDiagnostics(
        manufacturer: 'realme',
        brand: 'realme',
        model: 'RMX-TEST',
        device: 'test',
        androidVersion: '15',
        apiLevel: 35,
        securityPatch: '2026-11-01',
        colorOsVersion: 'V15.0.0',
        supportedAbis: <String>['arm64-v8a'],
        displayWidthPx: 1080,
        displayHeightPx: 2400,
        refreshRateHz: 120.0,
        supportedHdrTypes: <String>['HDR10'],
        hardwareVideoDecoders: <String>['video/hevc (c2.test.hevc.decoder)'],
        hardwareAudioDecoders: <String>[],
        audioOutputs: <String>['Built-in Speaker'],
        storageTotalBytes: 256 * 1024 * 1024 * 1024,
        storageAvailableBytes: 128 * 1024 * 1024 * 1024,
        permissionStatuses: <String, bool>{'READ_MEDIA_VIDEO': false},
      );
}

Widget _buildTestApp(AppDatabase db) {
  return ProviderScope(
    overrides: [
      appDatabaseProvider.overrideWithValue(db),
      deviceDiagnosticsServiceProvider.overrideWithValue(const _FakeDiagnosticsService()),
    ],
    child: const PersonalMediaHubApp(),
  );
}

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets('main navigation switches across all 5 tabs with honest empty states', (tester) async {
    await tester.pumpWidget(_buildTestApp(db));
    await tester.pumpAndSettle();

    // Home dashboard (above the fold + scrolled sections)
    expect(find.text('Local Library Not Indexed Yet'), findsOneWidget);
    final homeScrollable = find.descendant(
      of: find.byKey(const PageStorageKey<String>('home-scroll')),
      matching: find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      ),
    );
    await tester.scrollUntilVisible(
      find.text('Connected Services'),
      250,
      scrollable: homeScrollable,
    );
    expect(find.text('Connected Services'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Storage Overview'),
      250,
      scrollable: homeScrollable,
    );
    expect(find.text('Storage Overview'), findsOneWidget);
    expect(find.text('128.0 GB used'), findsOneWidget);

    // Videos
    await tester.tap(find.text('Videos').last);
    await tester.pumpAndSettle();
    expect(find.text('No Videos Indexed Yet'), findsOneWidget);

    // Music
    await tester.tap(find.text('Music').last);
    await tester.pumpAndSettle();
    expect(find.text('No Music Indexed Yet'), findsOneWidget);

    // Photos
    await tester.tap(find.text('Photos').last);
    await tester.pumpAndSettle();
    expect(find.text('No Photos Indexed Yet'), findsOneWidget);

    // Browse
    await tester.tap(find.text('Browse').last);
    await tester.pumpAndSettle();
    expect(find.text('No Directories Linked Yet'), findsOneWidget);
  });

  testWidgets('settings screen switches between AMOLED Black and Light themes', (tester) async {
    await tester.pumpWidget(_buildTestApp(db));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('AMOLED Black'), findsOneWidget);
    expect(find.text('Light'), findsOneWidget);

    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();

    final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(materialApp.theme?.brightness, Brightness.light);
  });

  testWidgets('global search screen renders suggestions and handles queries', (tester) async {
    await tester.pumpWidget(_buildTestApp(db));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Global search'));
    await tester.pumpAndSettle();

    expect(find.text('Suggestions'), findsOneWidget);
    expect(find.text('FLAC'), findsOneWidget);

    await tester.tap(find.text('FLAC'));
    await tester.pumpAndSettle();
    expect(find.text('No Results Found'), findsOneWidget);
  });

  testWidgets('MiniPlayer displays preview badge, track info, and toggles play/pause', (tester) async {
    var toggled = false;
    var queueOpened = false;
    final sampleTrack = PreviewFixtures.tracks.first;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(AppThemePreset.amoled),
        home: Scaffold(
          body: MiniPlayer(
            session: PlaybackSessionState(
              currentTrack: sampleTrack,
              queue: <AudioEntry>[sampleTrack],
              isPlaying: true,
              progress: 0.4,
              isPreviewSession: true,
            ),
            onTogglePlayPause: () => toggled = true,
            onOpenQueue: () => queueOpened = true,
          ),
        ),
      ),
    );

    expect(find.text(sampleTrack.title), findsOneWidget);
    expect(find.text('UI PREVIEW'), findsOneWidget);

    await tester.tap(find.byTooltip('Pause'));
    expect(toggled, isTrue);

    await tester.tap(find.byTooltip('Open queue'));
    expect(queueOpened, isTrue);
  });

  testWidgets('Home enables isolated UI Preview Data and displays preview banner', (tester) async {
    await tester.pumpWidget(_buildTestApp(db));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Preview UI Layout'));
    await tester.pumpAndSettle();

    expect(find.text('UI Preview Data active — not real indexed files.'), findsOneWidget);
    expect(find.text('Coastal Highway 4K Test Clip'), findsOneWidget);
    final previewHomeScrollable = find.descendant(
      of: find.byKey(const PageStorageKey<String>('home-scroll')),
      matching: find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      ),
    );
    await tester.scrollUntilVisible(
      find.text('Storage Overview'),
      250,
      scrollable: previewHomeScrollable,
    );
    expect(find.text('Not connected'), findsNWidgets(2));
  });
}
