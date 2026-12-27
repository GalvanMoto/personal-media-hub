import 'package:drift/drift.dart';

import '../app_database.dart';
import '../converters.dart';
import '../tables/media_tables.dart';
import '../tables/playback_tables.dart';

part 'media_library_dao.g.dart';

/// Real indexed media record joined with metadata & favorite flag.
class IndexedMediaItem {
  const IndexedMediaItem({
    required this.file,
    this.metadata,
    required this.folderName,
    required this.relativePath,
    required this.isFavorite,
  });

  final MediaFileRow file;
  final MediaMetadataRow? metadata;
  final String folderName;
  final String? relativePath;
  final bool isFavorite;
}

/// Real SQL aggregate per media type (distinct from device StatFs storage).
class IndexedStorageTotals {
  const IndexedStorageTotals({
    required this.videoCount,
    required this.videoBytes,
    required this.audioCount,
    required this.audioBytes,
    required this.imageCount,
    required this.imageBytes,
    required this.folderCount,
    required this.favoriteCount,
    required this.playlistCount,
  });

  static const IndexedStorageTotals empty = IndexedStorageTotals(
    videoCount: 0,
    videoBytes: 0,
    audioCount: 0,
    audioBytes: 0,
    imageCount: 0,
    imageBytes: 0,
    folderCount: 0,
    favoriteCount: 0,
    playlistCount: 0,
  );

  final int videoCount;
  final int videoBytes;
  final int audioCount;
  final int audioBytes;
  final int imageCount;
  final int imageBytes;
  final int folderCount;
  final int favoriteCount;
  final int playlistCount;

  int get totalBytes => videoBytes + audioBytes + imageBytes;
}

class IndexedAlbumGroup {
  const IndexedAlbumGroup({
    required this.albumName,
    required this.artistName,
    required this.trackCount,
    required this.totalBytes,
    required this.sampleUri,
  });

  final String albumName;
  final String artistName;
  final int trackCount;
  final int totalBytes;
  final String sampleUri;
}

class IndexedArtistGroup {
  const IndexedArtistGroup({
    required this.artistName,
    required this.trackCount,
    required this.albumCount,
  });

  final String artistName;
  final int trackCount;
  final int albumCount;
}

/// A playlist with the number of songs in it that can be shown right now.
class PlaylistSummary {
  const PlaylistSummary({required this.id, required this.name, required this.trackCount});

  final String id;
  final String name;
  final int trackCount;
}

class DuplicateFileGroup {
  const DuplicateFileGroup({
    required this.displayName,
    required this.sizeBytes,
    required this.count,
  });

  final String displayName;
  final int sizeBytes;
  final int count;
}

@DriftAccessor(
  tables: [
    MediaFolders,
    MediaFiles,
    MediaMetadatas,
    Playlists,
    PlaylistItems,
    PlaybackHistories,
    PlaybackProgresses,
    Favorites,
  ],
)
class MediaLibraryDao extends DatabaseAccessor<AppDatabase> with _$MediaLibraryDaoMixin {
  MediaLibraryDao(super.db);

  static const String unknownAlbum = 'Unknown album';
  static const String unknownArtist = 'Unknown artist';

  static const String _albumSql =
      "COALESCE(NULLIF(TRIM(mm.album), ''), '$unknownAlbum')";
  static const String _artistSql =
      "COALESCE(NULLIF(TRIM(mm.artist), ''), '$unknownArtist')";

  /// Leaves out files in folders the user has hidden. Expects `media_files AS mf`.
  static const String _visibleSql = 'NOT EXISTS (SELECT 1 FROM media_folders hidden '
      'WHERE hidden.id = mf.folder_id AND hidden.is_excluded = 1)';

  /// Transactional upsert of a MediaStore batch emitted by Kotlin indexer.
  Future<void> upsertMediaBatch(List<Map<String, Object?>> rawItems) async {
    if (rawItems.isEmpty) return;
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    await transaction(() async {
      final folderIdCache = <String, String>{};
      // Read and written for the whole batch at once: a query per file is what makes
      // the first scan of a large library slow.
      final known = {
        for (final row in await (select(mediaFiles)
              ..where((m) => m.contentUri.isIn([for (final r in rawItems) r['contentUri']! as String])))
            .get())
          row.contentUri: row,
      };
      final files = <MediaFilesCompanion>[];
      final details = <MediaMetadatasCompanion>[];

      for (final raw in rawItems) {
        final folderUri = raw['folderUri'] as String?;
        final folderName = (raw['folderName'] as String?) ?? 'Media';
        final relativePath = raw['relativePath'] as String?;
        String? folderId;

        if (folderUri != null && folderUri.isNotEmpty) {
          folderId = folderIdCache[folderUri];
          if (folderId == null) {
            final existingFolder = await (select(mediaFolders)
                  ..where((f) => f.uri.equals(folderUri)))
                .getSingleOrNull();
            if (existingFolder != null) {
              folderId = existingFolder.id;
            } else {
              final insertedId = newRecordId();
              await into(mediaFolders).insert(
                MediaFoldersCompanion.insert(
                  id: Value(insertedId),
                  sourceType: StorageSource.mediastore,
                  uri: folderUri,
                  relativePath: Value(relativePath),
                  displayName: folderName,
                  lastScannedAtMs: Value(nowMs),
                  createdAtMs: nowMs,
                  updatedAtMs: nowMs,
                ),
                mode: InsertMode.insertOrIgnore,
              );
              final row = await (select(mediaFolders)..where((f) => f.uri.equals(folderUri)))
                  .getSingle();
              folderId = row.id;
            }
            folderIdCache[folderUri] = folderId;
          }
        }

        final contentUri = raw['contentUri'] as String;
        final mediaType = MediaType.fromKey(raw['mediaType'] as String);
        final existingFile = known[contentUri];

        final fileId = existingFile?.id ?? newRecordId();
        files.add(MediaFilesCompanion(
          id: Value(fileId),
          contentUri: Value(contentUri),
          mediaStoreId: Value((raw['mediaStoreId'] as num?)?.toInt()),
          folderId: Value(folderId),
          mediaType: Value(mediaType),
          title: Value((raw['title'] as String?) ?? 'Untitled'),
          displayName: Value((raw['displayName'] as String?) ?? 'file'),
          mimeType: Value((raw['mimeType'] as String?) ?? '*/*'),
          sizeBytes: Value((raw['sizeBytes'] as num?)?.toInt() ?? 0),
          durationMs: Value((raw['durationMs'] as num?)?.toInt()),
          widthPx: Value((raw['widthPx'] as num?)?.toInt()),
          heightPx: Value((raw['heightPx'] as num?)?.toInt()),
          dateAddedMs: Value((raw['dateAddedMs'] as num?)?.toInt() ?? nowMs),
          dateModifiedMs: Value((raw['dateModifiedMs'] as num?)?.toInt() ?? nowMs),
          generationModified: Value((raw['generationModified'] as num?)?.toInt()),
          isMissing: const Value(false),
          createdAtMs: Value(existingFile?.createdAtMs ?? nowMs),
          updatedAtMs: Value(nowMs),
        ));

        details.add(
          MediaMetadatasCompanion(
            mediaFileId: Value(fileId),
            artist: Value(raw['artist'] as String?),
            album: Value(raw['album'] as String?),
            albumId: Value((raw['albumId'] as num?)?.toInt()),
            genre: Value(raw['genre'] as String?),
            releaseYear: Value((raw['releaseYear'] as num?)?.toInt()),
            trackNumber: Value((raw['trackNumber'] as num?)?.toInt()),
            updatedAtMs: Value(nowMs),
          ),
        );
      }
      await batch((b) {
        b
          ..insertAllOnConflictUpdate(mediaFiles, files)
          ..insertAllOnConflictUpdate(mediaMetadatas, details);
      });
    });
  }

  /// Marks deleted files as missing and refreshes cached folder item counts.
  ///
  /// Returns the media types with files on the device that have no live row here,
  /// e.g. files an incremental scan skipped because access was widened later.
  Future<Set<MediaType>> reconcileAfterScan({
    required bool reconcileVideo,
    required bool reconcileAudio,
    required bool reconcileImages,
    required Set<String> presentVideoUris,
    required Set<String> presentAudioUris,
    required Set<String> presentImageUris,
  }) async {
    return transaction(() async {
      final unindexedTypes = <MediaType>{};

      Future<void> reconcileType(MediaType type, Set<String> present) async {
        final rows = await (select(mediaFiles)
              ..where((m) => m.mediaType.equals(type.storageKey) & m.isMissing.equals(false)))
            .get();
        final indexedUris = rows.map((r) => r.contentUri).toSet();
        if (!indexedUris.containsAll(present)) unindexedTypes.add(type);

        final missingIds = rows
            .where((r) => !present.contains(r.contentUri))
            .map((r) => r.id)
            .toList(growable: false);
        if (missingIds.isNotEmpty) {
          await (update(mediaFiles)..where((m) => m.id.isIn(missingIds))).write(
            MediaFilesCompanion(
              isMissing: const Value(true),
              updatedAtMs: Value(DateTime.now().millisecondsSinceEpoch),
            ),
          );
        }
      }

      if (reconcileVideo) await reconcileType(MediaType.video, presentVideoUris);
      if (reconcileAudio) await reconcileType(MediaType.audio, presentAudioUris);
      if (reconcileImages) await reconcileType(MediaType.image, presentImageUris);

      // Not customStatement: that would leave open pages showing the old counts.
      await customUpdate(
        '''
        UPDATE media_folders
        SET item_count = (
          SELECT COUNT(*)
          FROM media_files
          WHERE media_files.folder_id = media_folders.id AND media_files.is_missing = 0
        ),
        last_scanned_at_ms = ?
        ''',
        variables: [Variable.withInt(DateTime.now().millisecondsSinceEpoch)],
        updates: {mediaFolders},
        updateKind: UpdateKind.update,
      );

      return unindexedTypes;
    });
  }

  Future<void> markContentUrisMissing(List<String> uris) async {
    if (uris.isEmpty) return;
    await (update(mediaFiles)..where((m) => m.contentUri.isIn(uris))).write(
      MediaFilesCompanion(
        isMissing: const Value(true),
        updatedAtMs: Value(DateTime.now().millisecondsSinceEpoch),
      ),
    );
  }

  /// Stores real EXIF read from `ExifInterface` back into `media_metadata`.
  Future<void> saveImageExif({
    required String mediaFileId,
    String? cameraMake,
    String? cameraModel,
    int? takenAtMs,
    int? iso,
    double? aperture,
    String? shutterSpeed,
    double? focalLengthMm,
    String? colorSpace,
    double? gpsLatitude,
    double? gpsLongitude,
  }) async {
    await into(mediaMetadatas).insertOnConflictUpdate(
      MediaMetadatasCompanion(
        mediaFileId: Value(mediaFileId),
        cameraMake: Value(cameraMake),
        cameraModel: Value(cameraModel),
        takenAtMs: Value(takenAtMs),
        iso: Value(iso),
        aperture: Value(aperture),
        shutterSpeed: Value(shutterSpeed),
        focalLengthMm: Value(focalLengthMm),
        colorSpace: Value(colorSpace),
        gpsLatitude: Value(gpsLatitude),
        gpsLongitude: Value(gpsLongitude),
        updatedAtMs: Value(DateTime.now().millisecondsSinceEpoch),
      ),
    );
  }

  Stream<IndexedStorageTotals> watchStorageTotals() {
    return customSelect(
      '''
      SELECT
        SUM(CASE WHEN media_type = 'video' THEN 1 ELSE 0 END) AS v_cnt,
        COALESCE(SUM(CASE WHEN media_type = 'video' THEN size_bytes ELSE 0 END), 0) AS v_bytes,
        SUM(CASE WHEN media_type = 'audio' THEN 1 ELSE 0 END) AS a_cnt,
        COALESCE(SUM(CASE WHEN media_type = 'audio' THEN size_bytes ELSE 0 END), 0) AS a_bytes,
        SUM(CASE WHEN media_type = 'image' THEN 1 ELSE 0 END) AS i_cnt,
        COALESCE(SUM(CASE WHEN media_type = 'image' THEN size_bytes ELSE 0 END), 0) AS i_bytes,
        (SELECT COUNT(*) FROM media_folders WHERE item_count > 0 AND is_excluded = 0) AS f_cnt,
        (SELECT COUNT(*) FROM favorites fav
          INNER JOIN media_files mf ON mf.id = fav.media_file_id
          WHERE mf.is_missing = 0 AND $_visibleSql) AS fav_cnt,
        (SELECT COUNT(*) FROM playlists) AS pl_cnt
      FROM media_files mf
      WHERE mf.is_missing = 0 AND $_visibleSql
      ''',
      readsFrom: {mediaFiles, mediaFolders, favorites, playlists},
    ).watchSingle().map((row) {
      return IndexedStorageTotals(
        videoCount: row.readNullable<int>('v_cnt') ?? 0,
        videoBytes: row.readNullable<int>('v_bytes') ?? 0,
        audioCount: row.readNullable<int>('a_cnt') ?? 0,
        audioBytes: row.readNullable<int>('a_bytes') ?? 0,
        imageCount: row.readNullable<int>('i_cnt') ?? 0,
        imageBytes: row.readNullable<int>('i_bytes') ?? 0,
        folderCount: row.readNullable<int>('f_cnt') ?? 0,
        favoriteCount: row.readNullable<int>('fav_cnt') ?? 0,
        playlistCount: row.readNullable<int>('pl_cnt') ?? 0,
      );
    });
  }

  /// Paginated reactive media query (never loads entire library into memory).
  Stream<List<IndexedMediaItem>> watchMediaPage({
    required MediaType mediaType,
    String searchQuery = '',
    bool favoritesOnly = false,
    String? folderId,
    String? album,
    String? artist,
    String? genre,
    String? playlistId,
    String sortBy = 'dateModified',
    bool ascending = false,
    int limit = 60,
    int offset = 0,
  }) {
    final normalized = searchQuery.trim().toLowerCase();
    final whereClauses = <String>[
      'mf.media_type = ?',
      'mf.is_missing = 0',
      'COALESCE(fld.is_excluded, 0) = 0',
    ];
    final vars = <Variable<Object>>[
      // The playlist join comes before WHERE, so its variable must come first.
      if (playlistId != null) Variable.withString(playlistId),
      Variable.withString(mediaType.storageKey),
    ];

    if (playlistId != null) whereClauses.add('pi.id IS NOT NULL');
    if (album != null) {
      whereClauses.add('$_albumSql = ?');
      vars.add(Variable.withString(album));
    }
    if (artist != null) {
      whereClauses.add('$_artistSql = ?');
      vars.add(Variable.withString(artist));
    }
    if (genre != null) {
      whereClauses.add("TRIM(COALESCE(mm.genre, '')) = ?");
      vars.add(Variable.withString(genre));
    }
    if (favoritesOnly) {
      whereClauses.add('fav.id IS NOT NULL');
    }
    if (folderId != null && folderId.isNotEmpty) {
      whereClauses.add('mf.folder_id = ?');
      vars.add(Variable.withString(folderId));
    }
    if (normalized.isNotEmpty) {
      final pattern = '%$normalized%';
      whereClauses.add(
        '(LOWER(mf.title) LIKE ? OR LOWER(mf.display_name) LIKE ? '
        'OR LOWER(COALESCE(mm.artist, \'\')) LIKE ? '
        'OR LOWER(COALESCE(mm.album, \'\')) LIKE ? '
        'OR LOWER(COALESCE(fld.display_name, \'\')) LIKE ?)',
      );
      vars.addAll([
        Variable.withString(pattern),
        Variable.withString(pattern),
        Variable.withString(pattern),
        Variable.withString(pattern),
        Variable.withString(pattern),
      ]);
    }

    final dir = ascending ? 'ASC' : 'DESC';
    final orderCol = switch (sortBy) {
      'name' || 'title' => 'LOWER(mf.title)',
      'dateAdded' => 'mf.date_added_ms',
      'duration' => 'COALESCE(mf.duration_ms, 0)',
      'size' => 'mf.size_bytes',
      'artist' => 'LOWER(COALESCE(mm.artist, \'\'))',
      'album' => 'LOWER(COALESCE(mm.album, \'\'))',
      _ => 'mf.date_modified_ms',
    };
    final orderBy = playlistId != null ? 'pi.position ASC' : '$orderCol $dir, mf.id ASC';
    final playlistJoin = playlistId == null
        ? ''
        : 'LEFT JOIN playlist_items pi ON pi.media_file_id = mf.id AND pi.playlist_id = ?';

    vars
      ..add(Variable.withInt(limit))
      ..add(Variable.withInt(offset));

    return customSelect(
      '''
      SELECT
        mf.*,
        mm.artist AS mm_artist,
        mm.album AS mm_album,
        mm.album_id AS mm_album_id,
        mm.genre AS mm_genre,
        mm.release_year AS mm_year,
        mm.track_number AS mm_track,
        mm.camera_make AS mm_make,
        mm.camera_model AS mm_model,
        mm.iso AS mm_iso,
        mm.aperture AS mm_aperture,
        mm.shutter_speed AS mm_shutter,
        mm.focal_length_mm AS mm_focal,
        mm.color_space AS mm_color_space,
        mm.updated_at_ms AS mm_updated_at_ms,
        COALESCE(fld.display_name, 'Media') AS folder_name,
        fld.relative_path AS folder_rel_path,
        CASE WHEN fav.id IS NOT NULL THEN 1 ELSE 0 END AS is_fav
      FROM media_files mf
      LEFT JOIN media_metadata mm ON mm.media_file_id = mf.id
      LEFT JOIN media_folders fld ON fld.id = mf.folder_id
      LEFT JOIN favorites fav ON fav.media_file_id = mf.id
      $playlistJoin
      WHERE ${whereClauses.join(' AND ')}
      ORDER BY $orderBy
      LIMIT ? OFFSET ?
      ''',
      variables: vars,
      readsFrom: {mediaFiles, mediaMetadatas, mediaFolders, favorites, playlistItems},
    ).watch().map(
          (rows) => rows.map((row) {
            final file = mediaFiles.map(row.data);
            final meta = MediaMetadataRow(
              mediaFileId: file.id,
              rotationDeg: 0,
              artist: row.readNullable<String>('mm_artist'),
              album: row.readNullable<String>('mm_album'),
              albumId: row.readNullable<int>('mm_album_id'),
              genre: row.readNullable<String>('mm_genre'),
              releaseYear: row.readNullable<int>('mm_year'),
              trackNumber: row.readNullable<int>('mm_track'),
              hasEmbeddedArt: (row.readNullable<int>('mm_album_id') ?? 0) > 0,
              isAnimated: false,
              hasAlpha: false,
              cameraMake: row.readNullable<String>('mm_make'),
              cameraModel: row.readNullable<String>('mm_model'),
              iso: row.readNullable<int>('mm_iso'),
              aperture: row.readNullable<double>('mm_aperture'),
              shutterSpeed: row.readNullable<String>('mm_shutter'),
              focalLengthMm: row.readNullable<double>('mm_focal'),
              colorSpace: row.readNullable<String>('mm_color_space'),
              updatedAtMs: row.readNullable<int>('mm_updated_at_ms') ?? file.updatedAtMs,
            );
            return IndexedMediaItem(
              file: file,
              metadata: meta,
              folderName: row.read<String>('folder_name'),
              relativePath: row.readNullable<String>('folder_rel_path'),
              isFavorite: row.read<int>('is_fav') == 1,
            );
          }).toList(growable: false),
        );
  }

  Stream<List<MediaFileRow>> watchRecentlyAdded({int limit = 12}) {
    return customSelect(
      '''
      SELECT mf.* FROM media_files mf
      WHERE mf.is_missing = 0 AND $_visibleSql
      ORDER BY mf.date_added_ms DESC, mf.id ASC
      LIMIT ?
      ''',
      variables: [Variable.withInt(limit)],
      readsFrom: {mediaFiles, mediaFolders},
    ).watch().map((rows) => rows.map((r) => mediaFiles.map(r.data)).toList(growable: false));
  }

  /// With a [type], lists only folders the user has not hidden. Without one, lists
  /// every folder so hidden ones can be shown again.
  Stream<List<MediaFolderRow>> watchFolders({MediaType? type}) {
    return customSelect(
      type == null
          ? '''
            SELECT * FROM media_folders
            WHERE item_count > 0
            ORDER BY is_excluded ASC, LOWER(display_name) ASC
            '''
          : '''
            SELECT DISTINCT f.* FROM media_folders f
            INNER JOIN media_files m ON m.folder_id = f.id
            WHERE m.media_type = ? AND m.is_missing = 0 AND f.item_count > 0
              AND f.is_excluded = 0
            ORDER BY LOWER(f.display_name) ASC
            ''',
      variables: type == null ? const [] : [Variable.withString(type.storageKey)],
      readsFrom: {mediaFolders, mediaFiles},
    ).watch().map((rows) => rows.map((r) => mediaFolders.map(r.data)).toList(growable: false));
  }

  Stream<bool> watchIsFavorite(String mediaFileId) {
    return (select(favorites)..where((f) => f.mediaFileId.equals(mediaFileId)))
        .watch()
        .map((rows) => rows.isNotEmpty);
  }

  Future<MediaFileRow?> fileByContentUri(String contentUri) =>
      (select(mediaFiles)..where((t) => t.contentUri.equals(contentUri))).getSingleOrNull();

  /// Where to continue a file. Zero when it was barely started or already finished.
  Future<Duration> resumePosition(String mediaFileId) async {
    final row = await (select(playbackProgresses)
          ..where((t) => t.mediaFileId.equals(mediaFileId)))
        .getSingleOrNull();
    if (row == null || row.isCompleted || row.positionMs < 10000) return Duration.zero;
    return Duration(milliseconds: row.positionMs);
  }

  /// Within the last twentieth, usually the credits, a file counts as finished.
  Future<void> savePlaybackPosition(
    String mediaFileId, {
    required Duration position,
    required Duration duration,
  }) {
    final total = duration.inMilliseconds;
    final ratio = total <= 0 ? 0.0 : (position.inMilliseconds / total).clamp(0.0, 1.0);
    return into(playbackProgresses).insertOnConflictUpdate(
      PlaybackProgressesCompanion.insert(
        mediaFileId: mediaFileId,
        positionMs: Value(position.inMilliseconds),
        durationMs: Value(total),
        completionRatio: Value(ratio),
        isCompleted: Value(ratio >= 0.95),
        lastPlayedAtMs: DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }

  Future<MediaFolderRow?> folderById(String folderId) =>
      (select(mediaFolders)..where((f) => f.id.equals(folderId))).getSingleOrNull();

  /// Every copy in a duplicate group, with the folder each one is in.
  Future<List<({MediaFileRow file, String folder})>> filesInDuplicateGroup(
    DuplicateFileGroup group,
  ) async {
    final rows = await customSelect(
      '''
      SELECT mf.*, folder.relative_path AS folder_path, folder.display_name AS folder_name
      FROM media_files mf
      LEFT JOIN media_folders folder ON folder.id = mf.folder_id
      WHERE mf.is_missing = 0 AND mf.display_name = ? AND mf.size_bytes = ?
        AND COALESCE(folder.is_excluded, 0) = 0
      ORDER BY mf.date_added_ms ASC
      ''',
      variables: [Variable.withString(group.displayName), Variable.withInt(group.sizeBytes)],
    ).get();
    return rows
        .map(
          (r) => (
            file: mediaFiles.map(r.data),
            folder: r.readNullable<String>('folder_path') ??
                r.readNullable<String>('folder_name') ??
                'Unknown folder',
          ),
        )
        .toList(growable: false);
  }

  /// The kind of media a folder mostly holds, so it can open in the right tab.
  Future<MediaType?> mainTypeOfFolder(String folderId) async {
    final row = await customSelect(
      '''
      SELECT media_type FROM media_files
      WHERE folder_id = ? AND is_missing = 0
      GROUP BY media_type ORDER BY COUNT(*) DESC LIMIT 1
      ''',
      variables: [Variable.withString(folderId)],
    ).getSingleOrNull();
    if (row == null) return null;
    return const MediaTypeConverter().fromSql(row.read<String>('media_type'));
  }

  Future<void> setFolderExcluded(String folderId, bool excluded) {
    return (update(mediaFolders)..where((f) => f.id.equals(folderId))).write(
      MediaFoldersCompanion(
        isExcluded: Value(excluded),
        updatedAtMs: Value(DateTime.now().millisecondsSinceEpoch),
      ),
    );
  }

  Stream<List<IndexedAlbumGroup>> watchAlbums() {
    return customSelect(
      '''
      SELECT
        $_albumSql AS album_name,
        $_artistSql AS artist_name,
        COUNT(*) AS track_count,
        COALESCE(SUM(mf.size_bytes), 0) AS total_bytes,
        MIN(mf.content_uri) AS sample_uri
      FROM media_files mf
      LEFT JOIN media_metadata mm ON mm.media_file_id = mf.id
      WHERE mf.media_type = 'audio' AND mf.is_missing = 0 AND $_visibleSql
      GROUP BY album_name
      ORDER BY LOWER(album_name) ASC
      ''',
      readsFrom: {mediaFiles, mediaMetadatas, mediaFolders},
    ).watch().map(
          (rows) => rows
              .map(
                (r) => IndexedAlbumGroup(
                  albumName: r.read<String>('album_name'),
                  artistName: r.read<String>('artist_name'),
                  trackCount: r.read<int>('track_count'),
                  totalBytes: r.read<int>('total_bytes'),
                  sampleUri: r.read<String>('sample_uri'),
                ),
              )
              .toList(growable: false),
        );
  }

  Stream<List<IndexedArtistGroup>> watchArtists() {
    return customSelect(
      '''
      SELECT
        $_artistSql AS artist_name,
        COUNT(*) AS track_count,
        COUNT(DISTINCT $_albumSql) AS album_count
      FROM media_files mf
      LEFT JOIN media_metadata mm ON mm.media_file_id = mf.id
      WHERE mf.media_type = 'audio' AND mf.is_missing = 0 AND $_visibleSql
      GROUP BY artist_name
      ORDER BY LOWER(artist_name) ASC
      ''',
      readsFrom: {mediaFiles, mediaMetadatas, mediaFolders},
    ).watch().map(
          (rows) => rows
              .map(
                (r) => IndexedArtistGroup(
                  artistName: r.read<String>('artist_name'),
                  trackCount: r.read<int>('track_count'),
                  albumCount: r.read<int>('album_count'),
                ),
              )
              .toList(growable: false),
        );
  }

  Stream<List<String>> watchGenres() {
    return customSelect(
      '''
      SELECT DISTINCT TRIM(mm.genre) AS genre_name
      FROM media_files mf
      INNER JOIN media_metadata mm ON mm.media_file_id = mf.id
      WHERE mf.media_type = 'audio' AND mf.is_missing = 0 AND $_visibleSql
        AND mm.genre IS NOT NULL AND TRIM(mm.genre) != ''
      ORDER BY LOWER(genre_name) ASC
      ''',
      readsFrom: {mediaFiles, mediaMetadatas, mediaFolders},
    ).watch().map((rows) => rows.map((r) => r.read<String>('genre_name')).toList(growable: false));
  }

  Future<bool> toggleFavorite(String mediaFileId) async {
    return transaction(() async {
      final existing = await (select(favorites)..where((f) => f.mediaFileId.equals(mediaFileId)))
          .getSingleOrNull();
      if (existing != null) {
        await (delete(favorites)..where((f) => f.id.equals(existing.id))).go();
        return false;
      }
      await into(favorites).insert(
        FavoritesCompanion.insert(
          mediaFileId: mediaFileId,
          createdAtMs: DateTime.now().millisecondsSinceEpoch,
        ),
      );
      return true;
    });
  }

  Stream<List<MediaFileRow>> watchFavoriteFiles() {
    return customSelect(
      '''
      SELECT mf.* FROM media_files mf
      INNER JOIN favorites fav ON fav.media_file_id = mf.id
      WHERE mf.is_missing = 0 AND $_visibleSql
      ORDER BY fav.created_at_ms DESC
      ''',
      readsFrom: {mediaFiles, favorites, mediaFolders},
    ).watch().map((rows) => rows.map((r) => mediaFiles.map(r.data)).toList(growable: false));
  }

  Stream<List<PlaylistRow>> watchPlaylists() {
    return (select(playlists)..orderBy([(p) => OrderingTerm.desc(p.updatedAtMs)])).watch();
  }

  Future<String> createPlaylist({
    required String name,
    required String kind,
    String? description,
  }) async {
    final id = newRecordId();
    final now = DateTime.now().millisecondsSinceEpoch;
    await into(playlists).insert(
      PlaylistsCompanion.insert(
        id: Value(id),
        name: name.trim(),
        kind: kind,
        description: Value(description),
        createdAtMs: now,
        updatedAtMs: now,
      ),
    );
    return id;
  }

  Future<void> deletePlaylist(String playlistId) {
    return (delete(playlists)..where((p) => p.id.equals(playlistId))).go();
  }

  Future<void> renamePlaylist(String playlistId, String name) {
    return (update(playlists)..where((p) => p.id.equals(playlistId))).write(
      PlaylistsCompanion(
        name: Value(name.trim()),
        updatedAtMs: Value(DateTime.now().millisecondsSinceEpoch),
      ),
    );
  }

  Stream<List<PlaylistSummary>> watchPlaylistSummaries() {
    return customSelect(
      '''
      SELECT p.id AS id, p.name AS name, (
        SELECT COUNT(*) FROM playlist_items pi
        INNER JOIN media_files mf ON mf.id = pi.media_file_id
        WHERE pi.playlist_id = p.id AND mf.is_missing = 0 AND $_visibleSql
      ) AS track_count
      FROM playlists p
      ORDER BY p.updated_at_ms DESC
      ''',
      readsFrom: {playlists, playlistItems, mediaFiles, mediaFolders},
    ).watch().map(
          (rows) => rows
              .map(
                (r) => PlaylistSummary(
                  id: r.read<String>('id'),
                  name: r.read<String>('name'),
                  trackCount: r.read<int>('track_count'),
                ),
              )
              .toList(growable: false),
        );
  }

  /// Appends songs in the given order, skipping any already in the playlist.
  /// Returns how many were added.
  Future<int> addToPlaylist(String playlistId, List<String> mediaFileIds) {
    return transaction(() async {
      final existing = await (select(playlistItems)
            ..where((i) => i.playlistId.equals(playlistId)))
          .get();
      final known = existing.map((i) => i.mediaFileId).toSet();
      var position = existing.fold<int>(-1, (max, i) => i.position > max ? i.position : max);
      final now = DateTime.now().millisecondsSinceEpoch;
      var added = 0;
      for (final id in mediaFileIds) {
        if (!known.add(id)) continue;
        await into(playlistItems).insert(
          PlaylistItemsCompanion.insert(
            playlistId: playlistId,
            mediaFileId: id,
            position: ++position,
            addedAtMs: now,
          ),
        );
        added++;
      }
      if (added > 0) {
        await (update(playlists)..where((p) => p.id.equals(playlistId)))
            .write(PlaylistsCompanion(updatedAtMs: Value(now)));
      }
      return added;
    });
  }

  Future<void> removeFromPlaylist(String playlistId, String mediaFileId) {
    return (delete(playlistItems)
          ..where((i) => i.playlistId.equals(playlistId) & i.mediaFileId.equals(mediaFileId)))
        .go();
  }

  Future<List<DuplicateFileGroup>> findPotentialDuplicates({MediaType? type}) async {
    final rows = await customSelect(
      type == null
          ? '''
            SELECT display_name, size_bytes, COUNT(*) AS cnt
            FROM media_files mf
            WHERE $_visibleSql AND is_missing = 0 AND size_bytes > 0
            GROUP BY display_name, size_bytes
            HAVING COUNT(*) > 1
            ORDER BY size_bytes DESC
            LIMIT 50
            '''
          : '''
            SELECT display_name, size_bytes, COUNT(*) AS cnt
            FROM media_files mf
            WHERE $_visibleSql AND is_missing = 0 AND size_bytes > 0 AND media_type = ?
            GROUP BY display_name, size_bytes
            HAVING COUNT(*) > 1
            ORDER BY size_bytes DESC
            LIMIT 50
            ''',
      variables: type == null ? const [] : [Variable.withString(type.storageKey)],
    ).get();

    return rows
        .map(
          (r) => DuplicateFileGroup(
            displayName: r.read<String>('display_name'),
            sizeBytes: r.read<int>('size_bytes'),
            count: r.read<int>('cnt'),
          ),
        )
        .toList(growable: false);
  }

  Future<List<MediaFileRow>> searchMedia({
    required String query,
    MediaType? type,
    int limit = 60,
  }) async {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const <MediaFileRow>[];
    final pattern = '%$q%';
    final vars = <Variable<Object>>[
      if (type != null) Variable.withString(type.storageKey),
      Variable.withString(pattern),
      Variable.withString(pattern),
      Variable.withString(pattern),
      Variable.withString(pattern),
      Variable.withInt(limit),
    ];

    final rows = await customSelect(
      '''
      SELECT mf.* FROM media_files mf
      LEFT JOIN media_metadata mm ON mm.media_file_id = mf.id
      WHERE mf.is_missing = 0 AND $_visibleSql
        ${type != null ? 'AND mf.media_type = ?' : ''}
        AND (
          LOWER(mf.title) LIKE ?
          OR LOWER(mf.display_name) LIKE ?
          OR LOWER(COALESCE(mm.artist, '')) LIKE ?
          OR LOWER(COALESCE(mm.album, '')) LIKE ?
        )
      ORDER BY mf.date_modified_ms DESC
      LIMIT ?
      ''',
      variables: vars,
    ).get();

    return rows.map((r) => mediaFiles.map(r.data)).toList(growable: false);
  }

  Future<List<MediaFolderRow>> searchFolders(String query, {int limit = 30}) async {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const <MediaFolderRow>[];
    final pattern = '%$q%';
    final rows = await customSelect(
      '''
      SELECT * FROM media_folders
      WHERE item_count > 0 AND is_excluded = 0 AND (LOWER(display_name) LIKE ? OR LOWER(COALESCE(relative_path, '')) LIKE ?)
      ORDER BY LOWER(display_name) ASC
      LIMIT ?
      ''',
      variables: [
        Variable.withString(pattern),
        Variable.withString(pattern),
        Variable.withInt(limit),
      ],
    ).get();
    return rows.map((r) => mediaFolders.map(r.data)).toList(growable: false);
  }

  Future<List<PlaylistRow>> searchPlaylists(String query, {int limit = 20}) async {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const <PlaylistRow>[];
    final pattern = '%$q%';
    final rows = await customSelect(
      '''
      SELECT * FROM playlists
      WHERE LOWER(name) LIKE ?
      ORDER BY updated_at_ms DESC
      LIMIT ?
      ''',
      variables: [Variable.withString(pattern), Variable.withInt(limit)],
    ).get();
    return rows.map((r) => playlists.map(r.data)).toList(growable: false);
  }
}
