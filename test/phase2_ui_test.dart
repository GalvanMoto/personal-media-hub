import 'dart:async';

import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_media_hub/app/app.dart';
import 'package:personal_media_hub/core/database/app_database.dart';
import 'package:personal_media_hub/core/di/providers.dart';
import 'package:personal_media_hub/core/platform/device_diagnostics_service.dart';
import 'package:personal_media_hub/core/platform/generated/system_api.g.dart';
import 'package:personal_media_hub/core/platform/system_platform_service.dart';
import 'package:personal_media_hub/shared/models/device_diagnostics.dart';

class _TestDiagnosticsService implements DeviceDiagnosticsService {
  const _TestDiagnosticsService();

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
class _TestSystemPlatformService implements SystemPlatformService {
  _TestSystemPlatformService({required this.permissions});

  final List<PermissionEntryDto> permissions;
  final StreamController<Map<Object?, Object?>> _scanController =
      StreamController<Map<Object?, Object?>>.broadcast();

  void dispose() {
    unawaited(_scanController.close());
  }

  @override
  Future<List<PermissionEntryDto>> getAllPermissionStatuses() async => permissions;

  @override
  Future<PermissionStatusDto> requestPermission(String key) async =>
      PermissionStatusDto.denied;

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
    _scanController.add(<Object?, Object?>{
      'type': 'completed',
      'completedAtMs': 0,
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
      null;

  @override
  Future<String?> getImagePreviewPath({
    required String contentUri,
    int maxEdgePx = 1920,
  }) async =>
      null;

  @override
  Future<ExifDataDto?> readImageExif(String contentUri) async => null;

  @override
  Future<int> getThumbnailCacheSizeBytes() async => 0;

  @override
  Future<void> clearThumbnailCache() async {}

  @override
  Future<bool> openWithSystem({required String contentUri, required String mimeType}) async => true;

  @override
  Future<bool> shareContentUris({
    required List<String> uris,
    required String mimeType,
    String? title,
  }) async =>
      true;

  @override
  Future<SafFolderDto?> pickSafFolder() async => null;

  @override
  Future<List<SafFolderDto>> getGrantedSafFolders() async => const <SafFolderDto>[];

  @override
  Future<void> revokeSafFolder(String treeUri) async {}

  @override
  Future<List<SafEntryDto>> listSafDirectory({
    required String treeUri,
    String? parentDocumentUri,
  }) async =>
      const <SafEntryDto>[];

  @override
  Future<bool> deleteMediaUris(List<String> contentUris) async => false;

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

List<PermissionEntryDto> _deniedPermissions() => <PermissionEntryDto>[
      PermissionEntryDto(
        key: 'media_video',
        androidPermission: 'android.permission.READ_MEDIA_VIDEO',
        category: 'Media',
        title: 'Videos',
        rationale: 'Indexes local videos via MediaStore.',
        status: PermissionStatusDto.notRequested,
        canRequestInApp: true,
      ),
      PermissionEntryDto(
        key: 'media_audio',
        androidPermission: 'android.permission.READ_MEDIA_AUDIO',
        category: 'Media',
        title: 'Audio & Music',
        rationale: 'Indexes local songs via MediaStore.',
        status: PermissionStatusDto.notRequested,
        canRequestInApp: true,
      ),
      PermissionEntryDto(
        key: 'media_images',
        androidPermission: 'android.permission.READ_MEDIA_IMAGES',
        category: 'Media',
        title: 'Photos & Images',
        rationale: 'Indexes local photos via MediaStore.',
        status: PermissionStatusDto.notRequested,
        canRequestInApp: true,
      ),
      PermissionEntryDto(
        key: 'notifications',
        androidPermission: 'android.permission.POST_NOTIFICATIONS',
        category: 'Notifications',
        title: 'Notifications',
        rationale: 'Displays real scan progress.',
        status: PermissionStatusDto.granted,
        canRequestInApp: false,
      ),
    ];

Widget _buildTestApp(
  AppDatabase db, {
  List<PermissionEntryDto>? permissions,
  void Function(_TestSystemPlatformService service)? onServiceCreated,
}) {
  final service = _TestSystemPlatformService(permissions: permissions ?? _deniedPermissions());
  onServiceCreated?.call(service);
  return ProviderScope(
    overrides: [
      appDatabaseProvider.overrideWithValue(db),
      deviceDiagnosticsServiceProvider.overrideWithValue(const _TestDiagnosticsService()),
      systemPlatformServiceProvider.overrideWithValue(service),
    ],
    child: const PersonalMediaHubApp(),
  );
}

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets('main shell renders 5 tabs with honest permission gates and live storage stats',
      (tester) async {
    await tester.pumpWidget(_buildTestApp(db));
    await tester.pumpAndSettle();

    expect(find.text('Media Access Needed'), findsOneWidget);
    final homeScrollable = find.descendant(
      of: find.byKey(const PageStorageKey<String>('home-scroll')),
      matching: find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      ),
    );
    await tester.scrollUntilVisible(
      find.text('System & Connections'),
      250,
      scrollable: homeScrollable,
    );
    expect(find.text('Not configured'), findsNWidgets(2));
    await tester.scrollUntilVisible(
      find.text('Device Storage'),
      250,
      scrollable: homeScrollable,
    );
    expect(find.text('128.0 GB used'), findsOneWidget);

    await tester.tap(find.text('Videos').last);
    await tester.pumpAndSettle();
    expect(find.text('Video Permission Required'), findsOneWidget);

    await tester.tap(find.text('Music').last);
    await tester.pumpAndSettle();
    expect(find.text('Audio Permission Required'), findsOneWidget);

    await tester.tap(find.text('Photos').last);
    await tester.pumpAndSettle();
    expect(find.text('Photo Permission Required'), findsOneWidget);

    await tester.tap(find.text('Browse').last);
    await tester.pumpAndSettle();
    expect(find.text('User-Selected SAF Folders'), findsOneWidget);
  });

  testWidgets('photos screen and permissions screen display limited visual access honestly',
      (tester) async {
    final limited = <PermissionEntryDto>[
      ..._deniedPermissions().where((p) => p.key != 'media_images'),
      PermissionEntryDto(
        key: 'media_images',
        androidPermission: 'android.permission.READ_MEDIA_IMAGES',
        category: 'Media',
        title: 'Photos & Images',
        rationale: 'Indexes local photos via MediaStore.',
        status: PermissionStatusDto.limitedAccess,
        canRequestInApp: true,
      ),
    ];
    _TestSystemPlatformService? svc;
    await tester.pumpWidget(
      _buildTestApp(db, permissions: limited, onServiceCreated: (s) => svc = s),
    );
    addTearDown(() => svc?.dispose());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Photos').last);
    await tester.pumpAndSettle();
    expect(find.text('Limited photo access active.'), findsOneWidget);

    await tester.tap(find.text('Home').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Permissions'), 250);
    await tester.tap(find.text('Permissions'));
    await tester.pumpAndSettle();

    expect(find.text('Permissions'), findsOneWidget);
    expect(find.text('Limited Access'), findsOneWidget);
    expect(find.text('Not Requested'), findsNWidgets(2));
  });

  testWidgets('settings screen switches theme preset & accent color and exposes ColorOS guide',
      (tester) async {
    await tester.pumpWidget(_buildTestApp(db));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('AMOLED Black'), findsOneWidget);
    expect(find.text('Light'), findsOneWidget);
    expect(find.text('Teal'), findsOneWidget);

    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Teal'));
    await tester.pumpAndSettle();

    final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(materialApp.theme?.brightness, Brightness.light);

    await tester.scrollUntilVisible(find.text('ColorOS / OPPO Background Guide'), 250);
    expect(find.text('ColorOS / OPPO Background Guide'), findsOneWidget);
  });

  testWidgets('permissions screen renders real statuses and ColorOS/media categories',
      (tester) async {
    await tester.pumpWidget(_buildTestApp(db));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Manage Permissions'));
    await tester.pumpAndSettle();

    expect(find.text('Permissions'), findsOneWidget);
    expect(find.text('Not Requested'), findsNWidgets(3));
  });

  testWidgets('global search screen renders honest empty state before queries', (tester) async {
    await tester.pumpWidget(_buildTestApp(db));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Search library'));
    await tester.pumpAndSettle();

    expect(find.text('Search Local Library'), findsOneWidget);
  });
}
