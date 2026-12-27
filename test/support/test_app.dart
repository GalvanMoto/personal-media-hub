import 'dart:async';

import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_media_hub/app/app.dart';
import 'package:personal_media_hub/core/database/app_database.dart';
import 'package:personal_media_hub/core/di/providers.dart';
import 'package:personal_media_hub/core/platform/device_diagnostics_service.dart';
import 'package:personal_media_hub/core/platform/generated/system_api.g.dart';
import 'package:personal_media_hub/core/platform/system_platform_service.dart';
import 'package:personal_media_hub/core/theme/app_theme.dart';
import 'package:personal_media_hub/features/photos/application/editor_photo.dart';
import 'package:personal_media_hub/features/player/application/player_controller.dart';
import 'package:personal_media_hub/shared/models/device_diagnostics.dart';

import 'test_playback.dart';

/// Stand-ins for Android, used only by tests.
class TestDiagnosticsService implements DeviceDiagnosticsService {
  const TestDiagnosticsService({this.palette});

  final SystemPalette? palette;

  @override
  Future<SystemPalette?> fetchSystemPalette() async => palette;

  @override
  Future<DeviceDiagnostics> fetchDiagnostics() async => const DeviceDiagnostics(
        manufacturer: 'OPPO',
        brand: 'OPPO',
        model: 'CPH-TEST',
        device: 'test',
        androidVersion: '17',
        apiLevel: 37,
        securityPatch: '2026-12-01',
        colorOsVersion: 'V17.0.0',
        isOplusFamily: true,
        supportedAbis: <String>['arm64-v8a'],
        displayWidthPx: 1080,
        displayHeightPx: 2374,
        refreshRateHz: 120.0,
        supportedHdrTypes: <String>['HDR10'],
        hardwareVideoDecoders: <String>['video/hevc (c2.test.hevc.decoder)'],
        hardwareAudioDecoders: <String>[],
        audioOutputs: <String>['Built-in Speaker'],
        storageTotalBytes: 256 * 1024 * 1024 * 1024,
        storageAvailableBytes: 128 * 1024 * 1024 * 1024,
        isIgnoringBatteryOptimizations: false,
        notificationsEnabled: true,
        isNetworkConnected: true,
        isWifiConnected: true,
        permissionStatuses: <String, bool>{'READ_MEDIA_VIDEO': false},
      );
}

/// Test-only stub implementing `SystemPlatformService` (never bundled in production).
class TestPlatform implements SystemPlatformService {
  TestPlatform({
    List<PermissionEntryDto>? permissions,
    this.grantOnRequest = false,
    this.deletes = true,
    this.safFolders = const <SafFolderDto>[],
    this.safEntries = const <String?, List<SafEntryDto>>{},
    this.thumbnailFor,
  }) : permissions = permissions ?? mediaPermissions(PermissionStatusDto.notRequested);

  List<PermissionEntryDto> permissions;

  /// Whether the user taps Allow when Android asks.
  final bool grantOnRequest;

  /// Whether the user confirms Android's delete prompt.
  final bool deletes;
  final List<SafFolderDto> safFolders;

  /// Folder contents by address; the root's address is null.
  final Map<String?, List<SafEntryDto>> safEntries;
  final String? Function(String contentUri)? thumbnailFor;

  final List<String> requested = <String>[];
  final List<String> opened = <String>[];
  final List<List<String>> shared = <List<String>>[];
  final List<List<String>> deleted = <List<String>>[];
  int scans = 0;
  final StreamController<Map<Object?, Object?>> _scanController =
      StreamController<Map<Object?, Object?>>.broadcast();

  void dispose() {
    unawaited(_scanController.close());
  }

  @override
  Future<List<PermissionEntryDto>> getAllPermissionStatuses() async => permissions;

  @override
  Future<PermissionStatusDto> requestPermission(String key) async {
    requested.add(key);
    final status = grantOnRequest ? PermissionStatusDto.granted : PermissionStatusDto.denied;
    permissions = [
      for (final p in permissions) p.key == key ? permission(key, status) : p,
    ];
    return status;
  }

  @override
  Future<void> openAppSettings() async {}

  @override
  Future<void> openNotificationSettings() async {}

  @override
  Future<void> openBatteryOptimizationSettings() async {}

  @override
  Future<void> startScan({
    required bool notifyProgress,
    int? lastVideoGen,
    int? lastAudioGen,
    int? lastImageGen,
  }) async {
    scans++;
    _scanController.add(<Object?, Object?>{
      'type': 'completed',
      'completedAtMs': DateTime.now().millisecondsSinceEpoch,
      'maxVideoGen': 0,
      'maxAudioGen': 0,
      'maxImageGen': 0,
      'canReconcileVideo': false,
      'canReconcileAudio': false,
      'canReconcileImages': false,
      'presentVideoUris': const <Object?>[],
      'presentAudioUris': const <Object?>[],
      'presentImageUris': const <Object?>[],
    });
  }

  @override
  Future<void> cancelScan() async {
    _scanController.add(const <Object?, Object?>{'type': 'cancelled'});
  }

  @override
  Future<void> startMediaObserver() async {}

  @override
  Future<void> stopMediaObserver() async {}

  @override
  Future<String?> getThumbnailPath({
    required String contentUri,
    required String mediaType,
    int widthPx = 320,
    int heightPx = 320,
  }) async =>
      thumbnailFor?.call(contentUri);

  /// Files whose small picture is asked for ahead of scrolling.
  final List<String> smallAsked = <String>[];

  @override
  Future<List<String?>> smallPicturePaths(List<String> contentUris, String mediaType) async {
    smallAsked.addAll(contentUris);
    return [for (final uri in contentUris) thumbnailFor?.call(uri)];
  }

  @override
  Future<String?> getImagePreviewPath({
    required String contentUri,
    int maxEdgePx = 1920,
  }) async =>
      thumbnailFor?.call(contentUri);

  @override
  Future<ExifDataDto?> readImageExif(String contentUri) async => null;

  final List<(String, PhotoEditDto)> savedPhotos = <(String, PhotoEditDto)>[];
  bool savingFails = false;
  List<FaceBoxDto> faces = const <FaceBoxDto>[];
  final List<String> openedInPhoneEditor = <String>[];

  @override
  Future<String> savePhotoCopy({required String contentUri, required PhotoEditDto edit}) async {
    if (savingFails) throw PlatformException(code: 'save_failed');
    savedPhotos.add((contentUri, edit));
    return '$contentUri-copy';
  }

  /// Photos that can glow.
  final Set<String> hdrPhotos = <String>{};

  @override
  Future<bool> isHdrPhoto(String contentUri) async => hdrPhotos.contains(contentUri);

  @override
  Widget hdrPhoto(String contentUri) => SizedBox.expand(key: ValueKey<String>('hdr $contentUri'));

  @override
  Future<List<FaceBoxDto>> findFaces(String contentUri) async => faces;

  @override
  Future<bool> openPhoneEditor({required String contentUri, required String mimeType}) async {
    openedInPhoneEditor.add(contentUri);
    return true;
  }

  @override
  Future<int> getThumbnailCacheSizeBytes() async => 0;

  @override
  Future<void> clearThumbnailCache() async {}

  @override
  Future<bool> openWithSystem({required String contentUri, required String mimeType}) async {
    opened.add(contentUri);
    return true;
  }

  @override
  Future<bool> shareContentUris({
    required List<String> uris,
    required String mimeType,
    String? title,
  }) async {
    shared.add(uris);
    return true;
  }

  @override
  Future<SafFolderDto?> pickSafFolder() async => null;

  @override
  Future<List<SafFolderDto>> getGrantedSafFolders() async => safFolders;

  @override
  Future<void> revokeSafFolder(String treeUri) async {}

  @override
  Future<List<SafEntryDto>> listSafDirectory({
    required String treeUri,
    String? parentDocumentUri,
  }) async =>
      safEntries[parentDocumentUri] ?? const <SafEntryDto>[];

  @override
  Future<bool> deleteMediaUris(List<String> contentUris) async {
    deleted.add(contentUris);
    return deletes;
  }

  @override
  Future<bool> deleteSafDocument(String documentUri) async => false;

  @override
  Future<String?> renameSafDocument({
    required String documentUri,
    required String newName,
  }) async =>
      null;

  @override
  Future<String?> createSafFolder({
    required String parentDocumentUri,
    required String name,
  }) async =>
      null;

  @override
  Future<String?> copySafDocument({
    required String sourceUri,
    required String destinationFolderUri,
    required String displayName,
    required String mimeType,
  }) async =>
      null;

  @override
  Future<String?> moveSafDocument({
    required String sourceUri,
    required String destinationFolderUri,
    required String displayName,
    required String mimeType,
  }) async =>
      null;

  @override
  Future<CloudConfigStatusDto> getCloudConfigurationStatus() async => CloudConfigStatusDto(
        googleOAuthConfigured: false,
        castSdkIntegrated: false,
        message: 'GOOGLE_OAUTH_CLIENT_ID is not configured in this build.',
      );

  @override
  Stream<Map<Object?, Object?>> get scanEvents => _scanController.stream;

  @override
  Stream<Map<Object?, Object?>> get mediaChangeEvents => const Stream.empty();

  @override
  Stream<Object?> get permissionEvents => const Stream.empty();

  @override
  Stream<Map<String, bool>> get connectivityEvents =>
      Stream.value(const <String, bool>{'connected': true, 'wifi': true});
}

PermissionEntryDto permission(String key, PermissionStatusDto status) => PermissionEntryDto(
      key: key,
      androidPermission: 'android.permission.$key',
      category: key == 'notifications' ? 'Notifications' : 'Media',
      title: switch (key) {
        'media_video' => 'Videos',
        'media_audio' => 'Audio & Music',
        'media_images' => 'Photos & Images',
        _ => 'Notifications',
      },
      rationale: 'Shows the files on this phone.',
      status: status,
      canRequestInApp: status == PermissionStatusDto.notRequested ||
          status == PermissionStatusDto.limitedAccess,
    );

List<PermissionEntryDto> mediaPermissions(
  PermissionStatusDto status, {
  PermissionStatusDto? photos,
}) =>
    <PermissionEntryDto>[
      permission('media_video', status),
      permission('media_audio', status),
      permission('media_images', photos ?? status),
      permission('notifications', PermissionStatusDto.granted),
    ];

AppDatabase memoryDatabase() => AppDatabase(
      DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true),
    );

/// Closes a test's database. A failed test leaves its page open, still listening, and
/// closing would then wait forever; the memory database can simply be dropped.
Future<void> closeDatabase(AppDatabase db) =>
    db.close().timeout(const Duration(seconds: 5), onTimeout: () {});

/// A small library with awkward cases: long names, missing tags, several folders.
List<Map<String, Object?>> sampleLibrary() {
  final now = DateTime.now();
  int at(int hoursAgo) => now.subtract(Duration(hours: hoursAgo)).millisecondsSinceEpoch;
  Map<String, Object?> item(
    String type,
    int id,
    String title,
    String folder, {
    required int hoursAgo,
    int size = 48000000,
    int? durationMs,
    String? artist,
    String? album,
    String? genre,
  }) {
    final (extension, mime) = switch (type) {
      'video' => ('mp4', 'video/mp4'),
      'audio' => ('mp3', 'audio/mpeg'),
      _ => ('jpg', 'image/jpeg'),
    };
    // Upright, wide and screenshot shapes, as on a real phone.
    final shape = switch (type) {
      'audio' => null,
      'video' => id.isEven ? (1080, 1920) : (1920, 1080),
      _ => const [(4000, 3000), (3000, 4000), (1080, 2400), (4000, 2250)][id % 4],
    };
    return <String, Object?>{
      'mediaType': type,
      'contentUri': 'content://media/$type/$id',
      'mediaStoreId': id,
      'displayName': '$title.$extension',
      'title': title,
      'mimeType': mime,
      'sizeBytes': size,
      'durationMs': durationMs,
      'widthPx': shape?.$1,
      'heightPx': shape?.$2,
      'dateAddedMs': at(hoursAgo),
      'dateModifiedMs': at(hoursAgo),
      'folderUri': 'mediastore://$type/$folder',
      'folderName': folder,
      'relativePath': '$folder/',
      'artist': artist,
      'album': album,
      'genre': genre,
    };
  }

  const videos = [
    'Beach walk',
    'Birthday candles and the very long speech that followed it',
    'Drone over the lake',
    'Cat vs vacuum',
    'Night market',
    'First steps',
    'Train window',
  ];
  const songs = [
    ('Paper Boats', 'Mira Sol', 'Low Tide', 'Indie'),
    ('Salt and Static', 'Mira Sol', 'Low Tide', 'Indie'),
    ('Nine Lanterns', 'The Harbour Quartet', 'Evening Ferry', 'Jazz'),
    ('Slow Arithmetic', 'The Harbour Quartet', 'Evening Ferry', 'Jazz'),
    ('Copper Wire', 'Juno Vale', 'Conductors', 'Electronic'),
    ('AUD-20261104-WA0007', null, null, null),
  ];
  return [
    for (final (i, title) in videos.indexed)
      item(
        'video',
        i + 1,
        title,
        i.isEven ? 'Camera' : 'Screen recordings',
        hoursAgo: 3 + i * 20,
        size: 90000000 * (i + 1),
        durationMs: 34000 * (i + 1),
      ),
    for (final (i, (title, artist, album, genre)) in songs.indexed)
      item(
        'audio',
        i + 1,
        title,
        'Music',
        hoursAgo: 300 + i,
        size: 8200000,
        durationMs: 187000 + i * 21000,
        artist: artist,
        album: album,
        genre: genre,
      ),
    for (var i = 0; i < 40; i++)
      item(
        'image',
        i + 1,
        'IMG_${2000 + i}',
        i % 4 == 0 ? 'Screenshots' : 'Camera photos',
        hoursAgo: 1 + i * 9,
        size: 3400000,
      ),
  ];
}

/// Starts the whole app on a screen of [size] dp.
Future<void> pumpApp(
  WidgetTester tester, {
  required AppDatabase db,
  required TestPlatform platform,
  TestPlayback? playback,
  Size size = const Size(411, 904),
  double textScale = 1,
  Brightness brightness = Brightness.dark,
  SystemPalette? palette,
  EdgeInsets insets = const EdgeInsets.only(top: 36, bottom: 20),
  EditorPhoto? editorPhoto,
}) async {
  const ratio = 2.625;
  final view = tester.view;
  view.devicePixelRatio = ratio;
  view.physicalSize = size * ratio;
  view.padding = FakeViewPadding(
    left: insets.left * ratio,
    top: insets.top * ratio,
    right: insets.right * ratio,
    bottom: insets.bottom * ratio,
  );
  tester.platformDispatcher
    ..textScaleFactorTestValue = textScale
    ..platformBrightnessTestValue = brightness;
  addTearDown(view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  addTearDown(platform.dispose);
  final player = playback ?? TestPlayback();
  addTearDown(player.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        deviceDiagnosticsServiceProvider
            .overrideWithValue(TestDiagnosticsService(palette: palette)),
        systemPlatformServiceProvider.overrideWithValue(platform),
        playbackPlatformProvider.overrideWithValue(player),
        if (editorPhoto != null)
          editorPhotoLoaderProvider.overrideWithValue((_) async => editorPhoto),
      ],
      child: const PersonalMediaHubApp(),
    ),
  );
  await tester.pumpAndSettle();
}
