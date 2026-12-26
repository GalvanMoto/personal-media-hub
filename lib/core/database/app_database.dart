import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../constants/app_constants.dart';
import 'converters.dart';
import 'daos/foundation_dao.dart';
import 'tables/cloud_tables.dart';
import 'tables/media_tables.dart';
import 'tables/playback_tables.dart';
import 'tables/settings_tables.dart';

part 'app_database.g.dart';

/// Local-first SQLite database backed by Drift (WAL mode, FK enforcement, UUID PKs).
///
/// Uses Dart build hooks via `drift` 2.35+ / `drift_flutter` — no obsolete
/// `sqlite3_flutter_libs` dependency required.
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
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openDefaultConnection());

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
        },
        onUpgrade: (Migrator m, int from, int to) async {
          // Schema migrations are added here step-by-step from schemaVersion >= 2.
        },
        beforeOpen: (OpeningDetails details) async {
          await customStatement('PRAGMA foreign_keys = ON;');
          await customStatement('PRAGMA journal_mode = WAL;');
          await customStatement('PRAGMA synchronous = NORMAL;');
        },
      );

  static QueryExecutor _openDefaultConnection() {
    return driftDatabase(name: AppConstants.databaseName);
  }
}
