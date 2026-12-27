import 'dart:async';

import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_media_hub/core/database/app_database.dart';
import 'package:personal_media_hub/core/database/converters.dart';
import 'package:personal_media_hub/core/di/providers.dart';
import 'package:personal_media_hub/core/platform/generated/system_api.g.dart';
import 'package:personal_media_hub/core/platform/system_platform_service.dart';

typedef _ScanRequest = ({int? video, int? audio, int? image});

class _FakePlatform extends Fake implements SystemPlatformService {
  final StreamController<Map<Object?, Object?>> _events =
      StreamController<Map<Object?, Object?>>.broadcast();
  final List<_ScanRequest> scans = <_ScanRequest>[];
  PermissionStatusDto videoStatus = PermissionStatusDto.granted;

  /// Plays Android's part for the given 1-based scan number.
  void Function(int scanNumber)? onStart;

  void emit(Map<Object?, Object?> event) => _events.add(event);

  Future<void> close() => _events.close();

  @override
  Future<void> startScan({
    required bool notifyProgress,
    int? lastVideoGen,
    int? lastAudioGen,
    int? lastImageGen,
  }) async {
    scans.add((video: lastVideoGen, audio: lastAudioGen, image: lastImageGen));
    onStart?.call(scans.length);
  }

  @override
  Future<void> cancelScan() async => emit(const <Object?, Object?>{'type': 'cancelled'});

  @override
  Future<void> startMediaObserver() async {}

  @override
  Future<void> stopMediaObserver() async {}

  @override
  Future<List<PermissionEntryDto>> getAllPermissionStatuses() async => <PermissionEntryDto>[
        PermissionEntryDto(
          key: 'media_video',
          androidPermission: 'android.permission.READ_MEDIA_VIDEO',
          category: 'Media',
          title: 'Videos',
          rationale: '',
          status: videoStatus,
          canRequestInApp: true,
        ),
      ];

  @override
  Stream<Map<Object?, Object?>> get scanEvents => _events.stream;

  @override
  Stream<Map<Object?, Object?>> get mediaChangeEvents => const Stream.empty();

  @override
  Stream<Object?> get permissionEvents => const Stream.empty();
}

String _uri(int id) => 'content://media/external/video/media/$id';

Map<String, Object?> _video(int id) => <String, Object?>{
      'mediaType': 'video',
      'contentUri': _uri(id),
      'displayName': 'clip_$id.mp4',
      'title': 'Clip $id',
      'mimeType': 'video/mp4',
      'sizeBytes': 1024,
    };

Map<Object?, Object?> _batch(List<Map<String, Object?>> items) => <Object?, Object?>{
      'type': 'batch',
      'items': items,
      'scanned': items.length,
      'total': items.length,
      'phase': 'Videos',
    };

Map<Object?, Object?> _completed(List<int> videoIds, {required int maxVideoGen}) =>
    <Object?, Object?>{
      'type': 'completed',
      'completedAtMs': 1000,
      'maxVideoGen': maxVideoGen,
      'maxAudioGen': 5,
      'maxImageGen': 6,
      'canReconcileVideo': true,
      'canReconcileAudio': false,
      'canReconcileImages': false,
      'presentVideoUris': videoIds.map(_uri).toList(),
      'presentAudioUris': const <Object?>[],
      'presentImageUris': const <Object?>[],
    };

void main() {
  late AppDatabase db;
  late _FakePlatform platform;
  late ProviderContainer container;

  MediaSyncController controller() => container.read(mediaSyncProvider.notifier);
  MediaSyncState syncState() => container.read(mediaSyncProvider);

  Future<void> waitForIdle() async {
    for (var i = 0; i < 200; i++) {
      await pumpEventQueue();
      if (!syncState().isScanning) return;
    }
    fail('Scan never finished');
  }

  Future<List<String>> indexedVideos() async {
    final items = await db.mediaLibraryDao.watchMediaPage(mediaType: MediaType.video).first;
    return items.map((i) => i.file.contentUri).toList()..sort();
  }

  Future<int?> savedVideoGen() async =>
      (await container.read(settingsRepositoryProvider).loadPreferences()).lastVideoGen;

  setUp(() async {
    db = AppDatabase(
      DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true),
    );
    platform = _FakePlatform();
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        systemPlatformServiceProvider.overrideWithValue(platform),
      ],
    );
    container.listen(mediaSyncProvider, (_, _) {});
    await container.read(appPreferencesProvider.future);
    await container.read(permissionsProvider.future);
    await container.read(appPreferencesProvider.notifier).saveSyncWatermarks(
          completedAtMs: 1,
          maxVideoGen: 10,
          maxAudioGen: 5,
          maxImageGen: 6,
        );
    await pumpEventQueue();
  });

  tearDown(() async {
    container.dispose();
    await platform.close();
    await db.close();
  });

  test('a batch that fails to save is reported and retried by the next scan', () async {
    platform.onStart = (n) {
      if (n == 1) {
        platform
          ..emit(_batch([<String, Object?>{..._video(1), 'mediaType': 'broken'}]))
          ..emit(_batch([_video(2)]));
      } else {
        platform.emit(_batch([_video(1)]));
      }
      platform.emit(_completed([1, 2], maxVideoGen: 20));
    };

    await controller().startIncrementalScan();
    await waitForIdle();

    expect(syncState().lastError, isNotNull);
    expect(await indexedVideos(), [_uri(2)]);
    expect(await savedVideoGen(), 10, reason: 'an incomplete scan must not advance');
    expect(platform.scans, hasLength(1), reason: 'failures must not retry in a loop');

    await controller().startIncrementalScan();
    await waitForIdle();

    expect(platform.scans.last.video, 10);
    expect(syncState().lastError, isNull);
    expect(await indexedVideos(), [_uri(1), _uri(2)]);
    expect(await savedVideoGen(), 20);
  });

  test('files hidden by the watermark trigger one full rescan of that type only', () async {
    platform.onStart = (n) {
      // Scan 1 skips the older file, exactly as Android does for a low generation.
      if (n > 1) platform.emit(_batch([_video(1)]));
      platform.emit(_completed([1], maxVideoGen: 10));
    };

    await controller().startIncrementalScan();
    await waitForIdle();
    await pumpEventQueue();

    expect(platform.scans, [
      (video: 10, audio: 5, image: 6),
      (video: 0, audio: 5, image: 6),
    ]);
    expect(await indexedVideos(), [_uri(1)]);
    expect(await savedVideoGen(), 10);
  });

  test('widening access in system settings starts a scan, unchanged access does not', () async {
    platform.onStart = (_) => platform.emit(_completed([], maxVideoGen: 10));
    Future<void> resumeWith(PermissionStatusDto status) async {
      platform.videoStatus = status;
      await container.read(permissionsProvider.notifier).refresh();
      await waitForIdle();
      await pumpEventQueue();
    }

    await resumeWith(PermissionStatusDto.limitedAccess);
    expect(platform.scans, isEmpty, reason: 'access was narrowed');
    await resumeWith(PermissionStatusDto.granted);
    expect(platform.scans, hasLength(1));
    await resumeWith(PermissionStatusDto.granted);
    expect(platform.scans, hasLength(1));
  });

  test('access allowed while a scan is running starts one more scan after it', () async {
    platform.videoStatus = PermissionStatusDto.limitedAccess;
    await container.read(permissionsProvider.notifier).refresh();
    await controller().startIncrementalScan(); // Android has not answered yet.

    platform.videoStatus = PermissionStatusDto.granted;
    await container.read(permissionsProvider.notifier).refresh();
    await pumpEventQueue();
    expect(platform.scans, hasLength(1), reason: 'two scans must not overlap');

    platform
      ..onStart = ((_) => platform.emit(_completed([], maxVideoGen: 10)))
      ..emit(_completed([], maxVideoGen: 10));
    await pumpEventQueue(times: 200);
    await waitForIdle();
    expect(platform.scans, hasLength(2), reason: 'exactly one more, not a loop');
  });

  test('cancelling with batches still being saved stays cancelled and allows a new scan',
      () async {
    await controller().startFullScan();
    for (var i = 0; i < 20; i++) {
      platform.emit(_batch([_video(i)]));
    }
    await Future<void>.delayed(Duration.zero); // Let the first batch start saving.
    await controller().cancelScan();

    await waitForIdle();
    await pumpEventQueue(times: 200);
    expect(syncState().isScanning, isFalse);
    expect(syncState().phaseLabel, 'Cancelled');
    expect(await savedVideoGen(), 10);

    platform.onStart = (_) => platform.emit(_completed([], maxVideoGen: 30));
    await controller().startFullScan();
    await waitForIdle();
    expect(platform.scans, hasLength(2));
    expect(syncState().phaseLabel, 'Up to date');
  });

  test('reconcile reports files that reappear after being marked missing', () async {
    final dao = db.mediaLibraryDao;
    Future<Set<MediaType>> reconcile(Set<String> present) => dao.reconcileAfterScan(
          reconcileVideo: true,
          reconcileAudio: false,
          reconcileImages: false,
          presentVideoUris: present,
          presentAudioUris: const <String>{},
          presentImageUris: const <String>{},
        );

    await dao.upsertMediaBatch([_video(1)]);
    expect(await reconcile({_uri(1)}), isEmpty);
    expect(await reconcile(const <String>{}), isEmpty);
    expect(await reconcile({_uri(1)}), {MediaType.video});
  });
}
