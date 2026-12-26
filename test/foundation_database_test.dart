import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_media_hub/core/constants/app_constants.dart';
import 'package:personal_media_hub/core/database/app_database.dart';
import 'package:personal_media_hub/core/database/converters.dart';
import 'package:personal_media_hub/core/database/daos/media_library_dao.dart';
import 'package:personal_media_hub/core/theme/app_theme.dart';
import 'package:personal_media_hub/shared/repositories/settings_repository.dart';

Map<String, Object?> _song(
  int id, {
  required String genre,
  required String? artist,
  required String? album,
  String folder = 'Music',
}) =>
    <String, Object?>{
      'mediaType': 'audio',
      'contentUri': 'content://media/external/audio/media/$id',
      'displayName': 'song_$id.mp3',
      'title': 'Song $id',
      'mimeType': 'audio/mpeg',
      'sizeBytes': 1000 + id,
      'folderUri': 'mediastore://audio/$folder',
      'folderName': folder,
      'relativePath': '$folder/',
      'genre': genre,
      'artist': artist,
      'album': album,
    };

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

  test('settings repository follows the phone by default and persists live preferences', () async {
    final repo = DriftSettingsRepository(db.foundationDao);

    expect(await repo.getThemePreset(), AppThemePreset.system);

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

  group('library filters', () {
    Future<void> finishScan() => db.mediaLibraryDao.reconcileAfterScan(
          reconcileVideo: false,
          reconcileAudio: false,
          reconcileImages: false,
          presentVideoUris: const {},
          presentAudioUris: const {},
          presentImageUris: const {},
        );

    Future<void> seed() async {
      await db.mediaLibraryDao.upsertMediaBatch([
        _song(1, genre: 'Jazz', artist: 'Ana', album: 'Blue'),
        _song(2, genre: 'Jazz', artist: '  ', album: null, folder: 'WhatsApp'),
        _song(3, genre: 'Rock', artist: 'Ana', album: 'Red'),
      ]);
      await finishScan();
    }

    test('an open page sees folder counts change when a scan ends', () async {
      final counts = <int>[];
      final sub = db.mediaLibraryDao.watchStorageTotals().listen((t) => counts.add(t.folderCount));
      await pumpEventQueue();
      await seed();
      await pumpEventQueue();
      await sub.cancel();
      expect(counts.last, 2);
    });

    Future<List<String>> songs({
      String? genre,
      String? artist,
      String? album,
      String? playlistId,
    }) async {
      final items = await db.mediaLibraryDao
          .watchMediaPage(
            mediaType: MediaType.audio,
            genre: genre,
            artist: artist,
            album: album,
            playlistId: playlistId,
            sortBy: 'title',
            ascending: true,
          )
          .first;
      return items.map((i) => i.file.title).toList();
    }

    test('genre, artist and album match exactly, including untagged songs', () async {
      await seed();
      expect(await songs(genre: 'Jazz'), ['Song 1', 'Song 2']);
      expect(await songs(artist: 'Ana'), ['Song 1', 'Song 3']);
      expect(await songs(album: 'Blue'), ['Song 1']);

      final artists = await db.mediaLibraryDao.watchArtists().first;
      expect(artists.map((a) => a.artistName), contains(MediaLibraryDao.unknownArtist));
      expect(await songs(artist: MediaLibraryDao.unknownArtist), ['Song 2']);
      expect(await songs(album: MediaLibraryDao.unknownAlbum), ['Song 2']);
    });

    test('playlists keep their order, skip repeats and lose removed songs', () async {
      await seed();
      final dao = db.mediaLibraryDao;
      final all = await dao
          .watchMediaPage(mediaType: MediaType.audio, sortBy: 'title', ascending: true)
          .first;
      final ids = all.map((i) => i.file.id).toList();
      final playlist = await dao.createPlaylist(name: 'Drive', kind: 'audio');

      expect(await dao.addToPlaylist(playlist, [ids[2], ids[0]]), 2);
      expect(await dao.addToPlaylist(playlist, [ids[0], ids[1]]), 1);
      expect(await songs(playlistId: playlist), ['Song 3', 'Song 1', 'Song 2']);

      await dao.removeFromPlaylist(playlist, ids[0]);
      expect(await songs(playlistId: playlist), ['Song 3', 'Song 2']);
      expect(await dao.addToPlaylist(playlist, [ids[0]]), 1);
      expect(await songs(playlistId: playlist), ['Song 3', 'Song 2', 'Song 1']);

      await dao.renamePlaylist(playlist, 'Road');
      final summary = (await dao.watchPlaylistSummaries().first).single;
      expect((summary.name, summary.trackCount), ('Road', 3));
      expect(await songs(playlistId: 'missing'), isEmpty);
    });

    test('a hidden folder disappears everywhere until it is shown again', () async {
      await seed();
      final dao = db.mediaLibraryDao;
      final folders = await dao.watchFolders().first;
      final hidden = folders.firstWhere((f) => f.displayName == 'WhatsApp');
      final file = (await dao.searchMedia(query: 'Song 2')).single;
      await dao.toggleFavorite(file.id);
      final playlist = await dao.createPlaylist(name: 'Mix', kind: 'audio');
      await dao.addToPlaylist(playlist, [file.id]);

      await dao.setFolderExcluded(hidden.id, true);
      expect(await songs(), ['Song 1', 'Song 3']);
      expect(await songs(playlistId: playlist), isEmpty);
      expect(await dao.searchMedia(query: 'Song 2'), isEmpty);
      expect(await dao.searchFolders('WhatsApp'), isEmpty);
      expect(await dao.watchFavoriteFiles().first, isEmpty);
      expect((await dao.watchRecentlyAdded().first).length, 2);
      expect((await dao.watchPlaylistSummaries().first).single.trackCount, 0);
      expect((await dao.watchFolders(type: MediaType.audio).first).length, 1);
      expect((await dao.watchFolders().first).length, 2);
      final totals = await dao.watchStorageTotals().first;
      expect((totals.audioCount, totals.favoriteCount), (2, 0));

      await dao.setFolderExcluded(hidden.id, false);
      expect(await songs(playlistId: playlist), ['Song 2']);
    });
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
