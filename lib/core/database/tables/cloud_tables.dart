import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../constants/app_constants.dart';
import '../converters.dart';
import 'media_tables.dart';

const Uuid _uuid = Uuid();

/// Connected cloud account metadata ONLY.
/// SECURITY: OAuth access/refresh tokens MUST NEVER be stored in SQLite.
/// Tokens live exclusively inside Android Keystore + Jetpack DataStore + Google Tink.
@DataClassName('CloudAccountRow')
@TableIndex(name: 'idx_cloud_accounts_provider', columns: {#provider, #email}, unique: true)
class CloudAccounts extends Table {
  @override
  String get tableName => 'cloud_accounts';

  TextColumn get id => text().clientDefault(() => _uuid.v4())();
  TextColumn get provider => text().map(const CloudProviderConverter())();
  TextColumn get accountSubjectId => text()();
  TextColumn get email => text()();
  TextColumn get displayName => text().nullable()();
  TextColumn get grantedScopes => text()(); // JSON array string
  TextColumn get tokenStoreKeyAlias => text()(); // Pointer into Tink DataStore
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  IntColumn get connectedAtMs => integer()();
  IntColumn get lastSyncedAtMs => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Persistent resumable upload queue for Google Drive & YouTube.
@DataClassName('UploadTaskRow')
@TableIndex(name: 'idx_upload_tasks_status', columns: {#status, #createdAtMs})
@TableIndex(name: 'idx_upload_tasks_account', columns: {#cloudAccountId})
class UploadTasks extends Table {
  @override
  String get tableName => 'upload_tasks';

  TextColumn get id => text().clientDefault(() => _uuid.v4())();
  TextColumn get cloudAccountId => text()
      .nullable()
      .references(CloudAccounts, #id, onDelete: KeyAction.setNull)();
  TextColumn get mediaFileId => text()
      .nullable()
      .references(MediaFiles, #id, onDelete: KeyAction.setNull)();
  TextColumn get provider => text().map(const CloudProviderConverter())();
  TextColumn get sourceUri => text()();
  TextColumn get displayName => text()();
  TextColumn get mimeType => text()();
  IntColumn get totalBytes => integer()();
  IntColumn get uploadedBytes => integer().withDefault(const Constant(0))();
  TextColumn get resumableSessionUri => text().nullable()();
  TextColumn get status => text()
      .withDefault(const Constant('queued'))
      .map(const UploadTaskStatusConverter())();

  /// Enforces PRIVATE default at the schema level for YouTube uploads.
  TextColumn get privacyStatus => text()
      .withDefault(const Constant(AppConstants.defaultYouTubePrivacy))
      .map(const YouTubePrivacyConverter())();

  TextColumn get payloadJson => text()(); // Title, description, tags, folderId, optimizeFlag
  TextColumn get remoteId => text().nullable()();
  IntColumn get attemptCount => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();
  IntColumn get createdAtMs => integer()();
  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
