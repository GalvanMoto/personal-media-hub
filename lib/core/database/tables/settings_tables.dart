import 'package:drift/drift.dart';

/// Non-sensitive local application preferences (JSON-encoded values).
/// OAuth tokens and secrets MUST NEVER be written here.
@DataClassName('AppSettingRow')
class AppSettings extends Table {
  @override
  String get tableName => 'app_settings';

  TextColumn get key => text()();
  TextColumn get valueJson => text()();
  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}
