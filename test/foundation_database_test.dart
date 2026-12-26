import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_media_hub/core/constants/app_constants.dart';
import 'package:personal_media_hub/core/database/app_database.dart';
import 'package:personal_media_hub/core/database/converters.dart';
import 'package:personal_media_hub/core/theme/app_theme.dart';
import 'package:personal_media_hub/shared/repositories/settings_repository.dart';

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

  test('database reports schemaVersion 2', () async {
    expect(db.schemaVersion, 2);
    expect(await db.foundationDao.checkSchemaVersion(), 2);
  });

  test('settings repository defaults to AMOLED/indigo and persists live preferences', () async {
    final repo = DriftSettingsRepository(db.foundationDao);

    expect(await repo.getThemePreset(), AppThemePreset.amoled);

    await repo.setThemePreset(AppThemePreset.light);
    expect(await repo.getThemePreset(), AppThemePreset.light);
    expect(await repo.watchThemePreset().first, AppThemePreset.light);

    await repo.updateSetting(AppConstants.settingAccentColor, AppAccentColor.teal.storageKey);
    await repo.updateSetting(AppConstants.settingHapticsEnabled, false);
    await repo.updateSetting(AppConstants.settingScanNotifications, false);
    await repo.updateSetting(AppConstants.settingDefaultTab, 2);
    await repo.addRecentSearch('FLAC');
    await repo.addRecentSearch('4K');
    await repo.addRecentSearch('flac');

    final prefs = await repo.loadPreferences();
    expect(prefs.themePreset, AppThemePreset.light);
    expect(prefs.accentColor, AppAccentColor.teal);
    expect(prefs.hapticsEnabled, isFalse);
    expect(prefs.scanNotificationsEnabled, isFalse);
    expect(prefs.defaultTabIndex, 2);
    expect(prefs.recentSearches, const <String>['flac', '4K']);

    await repo.clearRecentSearches();
    expect((await repo.loadPreferences()).recentSearches, isEmpty);
  });

  test('MediaLibraryDao batch upserts, reconciles tombstones, searches, and finds duplicates',
      () async {
    final dao = db.mediaLibraryDao;
    final now = DateTime.now().millisecondsSinceEpoch;

    await dao.upsertMediaBatch([
      <String, Object?>{
        'mediaType': 'video',
        'contentUri': 'content://media/external/video/media/1',
        'mediaStoreId': 1,
        'displayName': 'clip_a.mp4',
        'title': 'Trip Clip A',
        'mimeType': 'video/mp4',
        'sizeBytes': 4096,
        'durationMs': 12000,
        'widthPx': 1920,
        'heightPx': 1080,
        'dateAddedMs': now,
        'dateModifiedMs': now,
        'folderUri': 'mediastore://video/cam',
        'folderName': 'Camera',
        'relativePath': 'DCIM/Camera/',
      },
      <String, Object?>{
        'mediaType': 'video',
        'contentUri': 'content://media/external/video/media/2',
        'mediaStoreId': 2,
        'displayName': 'clip_a.mp4',
        'title': 'Trip Clip Copy',
        'mimeType': 'video/mp4',
        'sizeBytes': 4096,
        'durationMs': 12000,
        'widthPx': 1920,
        'heightPx': 1080,
        'dateAddedMs': now,
        'dateModifiedMs': now,
        'folderUri': 'mediastore://video/dl',
        'folderName': 'Download',
        'relativePath': 'Download/',
      },
      <String, Object?>{
        'mediaType': 'audio',
        'contentUri': 'content://media/external/audio/media/9',
        'mediaStoreId': 9,
        'displayName': 'track.flac',
        'title': 'Midnight Tone',
        'mimeType': 'audio/flac',
        'sizeBytes': 2048,
        'durationMs': 180000,
        'dateAddedMs': now,
        'dateModifiedMs': now,
        'folderUri': 'mediastore://audio/music',
        'folderName': 'Music',
        'relativePath': 'Music/',
        'artist': 'Artist One',
        'album': 'Album One',
        'albumId': 77,
        'genre': 'Ambient',
      },
    ]);

    await dao.reconcileAfterScan(
      reconcileVideo: true,
      reconcileAudio: true,
      reconcileImages: true,
      presentVideoUris: const <String>{
        'content://media/external/video/media/1',
        'content://media/external/video/media/2',
      },
      presentAudioUris: const <String>{'content://media/external/audio/media/9'},
      presentImageUris: const <String>{},
    );

    final totals = await dao.watchStorageTotals().first;
    expect(totals.videoCount, 2);
    expect(totals.videoBytes, 8192);
    expect(totals.audioCount, 1);
    expect(totals.audioBytes, 2048);
    expect(totals.folderCount, 3);

    final videos = await dao.watchMediaPage(mediaType: MediaType.video).first;
    expect(videos.length, 2);

    final favNow = await dao.toggleFavorite(videos.first.file.id);
    expect(favNow, isTrue);
    final favs = await dao.watchFavoriteFiles().first;
    expect(favs.length, 1);

    final dupes = await dao.findPotentialDuplicates();
    expect(dupes.length, 1);
    expect(dupes.first.displayName, 'clip_a.mp4');
    expect(dupes.first.count, 2);

    final searchHits = await dao.searchMedia(query: 'midnight');
    expect(searchHits.length, 1);
    expect(searchHits.first.title, 'Midnight Tone');

    final plId = await dao.createPlaylist(name: 'Late Night', kind: 'audio');
    expect((await dao.watchPlaylists().first).length, 1);
    await dao.deletePlaylist(plId);
    expect((await dao.watchPlaylists().first), isEmpty);

    // Tombstone reconciliation removes video/2 when absent from latest scan.
    await dao.reconcileAfterScan(
      reconcileVideo: true,
      reconcileAudio: true,
      reconcileImages: false,
      presentVideoUris: const <String>{'content://media/external/video/media/1'},
      presentAudioUris: const <String>{'content://media/external/audio/media/9'},
      presentImageUris: const <String>{},
    );
    final afterTotals = await dao.watchStorageTotals().first;
    expect(afterTotals.videoCount, 1);
  });

  test('upload tasks preserve non-negotiable PRIVATE YouTube default', () async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.into(db.mediaFiles).insert(
          MediaFilesCompanion.insert(
            contentUri: 'content://media/external/video/media/42',
            mediaType: MediaType.video,
            title: 'Fixture Clip',
            displayName: 'fixture.mp4',
            mimeType: 'video/mp4',
            sizeBytes: 1024,
            dateAddedMs: now,
            dateModifiedMs: now,
            createdAtMs: now,
            updatedAtMs: now,
          ),
        );
    final media = await db.select(db.mediaFiles).getSingle();

    await db.into(db.uploadTasks).insert(
          UploadTasksCompanion.insert(
            mediaFileId: Value(media.id),
            provider: CloudProvider.youtube,
            sourceUri: media.contentUri,
            displayName: media.displayName,
            mimeType: media.mimeType,
            totalBytes: media.sizeBytes,
            payloadJson: '{}',
            createdAtMs: now,
            updatedAtMs: now,
          ),
        );
    final task = await db.select(db.uploadTasks).getSingle();
    expect(task.privacyStatus, YouTubePrivacyStatus.private);
  });
}
