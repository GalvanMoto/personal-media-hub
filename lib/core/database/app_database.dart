import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../constants/app_constants.dart';
import 'converters.dart';
import 'daos/foundation_dao.dart';
import 'daos/media_library_dao.dart';
import 'tables/cloud_tables.dart';
import 'tables/media_tables.dart';
import 'tables/playback_tables.dart';
import 'tables/settings_tables.dart';

part 'app_database.g.dart';

/// Local-first SQLite database backed by Drift (WAL mode, FK enforcement, UUID PKs).
@DriftDatabase(
  tables: [
    MediaFolders,
    MediaFiles,
    MediaMetadatas,
    Playlists,
    PlaylistItems,
    PlaybackHistories,
    PlaybackProgresses,
    Favorites,
    CloudAccounts,
    UploadTasks,
    AppSettings,
  ],
  daos: [
    FoundationDao,
    MediaLibraryDao,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openDefaultConnection());

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
        },
        onUpgrade: (Migrator m, int from, int to) async {
          if (from < 2) {
            await m.addColumn(mediaMetadatas, mediaMetadatas.albumId);
            await m.createIndex(idxMediaFilesTitle);
            await m.createIndex(idxMediaFilesSizeBytes);
          }
        },
        beforeOpen: (OpeningDetails details) async {
          // Wait for a write that is still running instead of failing.
          await customStatement('PRAGMA busy_timeout = 5000;');
          await customStatement('PRAGMA foreign_keys = ON;');
          await customStatement('PRAGMA journal_mode = WAL;');
          await customStatement('PRAGMA synchronous = NORMAL;');
        },
      );

  static QueryExecutor _openDefaultConnection() {
    return driftDatabase(name: AppConstants.databaseName);
  }
}
