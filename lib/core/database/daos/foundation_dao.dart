import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables/settings_tables.dart';

part 'foundation_dao.g.dart';

/// Phase 1 foundation DAO providing transactional settings access and health checks.
/// Feature-specific DAOs (video, audio, photos, cloud) are added in their owning phases.
@DriftAccessor(tables: [AppSettings])
class FoundationDao extends DatabaseAccessor<AppDatabase> with _$FoundationDaoMixin {
  FoundationDao(super.db);

  Stream<String?> watchSetting(String key) {
    final query = select(appSettings)..where((t) => t.key.equals(key));
    return query.watchSingleOrNull().map((row) => row?.valueJson);
  }

  Future<String?> readSetting(String key) async {
    final query = select(appSettings)..where((t) => t.key.equals(key));
    final row = await query.getSingleOrNull();
    return row?.valueJson;
  }

  Future<void> upsertSetting({
    required String key,
    required String valueJson,
    int? nowMs,
  }) {
    final timestamp = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    return transaction(() async {
      await into(appSettings).insertOnConflictUpdate(
        AppSettingsCompanion.insert(
          key: key,
          valueJson: valueJson,
          updatedAtMs: timestamp,
        ),
      );
    });
  }

  /// Runs an integrity query verifying SQLite responds cleanly.
  Future<int> checkSchemaVersion() async {
    final row = await customSelect('PRAGMA user_version;').getSingle();
    return row.read<int>('user_version');
  }
}
