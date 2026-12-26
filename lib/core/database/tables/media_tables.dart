import 'package:drift/drift.dart';
import '../converters.dart';

/// Indexed media directories from MediaStore buckets or user-granted SAF trees.
@DataClassName('MediaFolderRow')
@TableIndex(name: 'idx_media_folders_source', columns: {#sourceType})
@TableIndex(name: 'idx_media_folders_favorite', columns: {#isFavorite})
class MediaFolders extends Table {
  @override
  String get tableName => 'media_folders';

  TextColumn get id => text().clientDefault(newRecordId)();
  TextColumn get sourceType => text().map(const StorageSourceConverter())();
  TextColumn get uri => text().unique()();
  TextColumn get relativePath => text().nullable()();
  TextColumn get displayName => text()();
  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();
  BoolColumn get isExcluded => boolean().withDefault(const Constant(false))();
  IntColumn get itemCount => integer().withDefault(const Constant(0))();
  IntColumn get lastScannedAtMs => integer().nullable()();
  IntColumn get createdAtMs => integer()();
  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Core local media catalog (metadata references only — never file blobs).
@DataClassName('MediaFileRow')
@TableIndex(name: 'idx_media_files_type_modified', columns: {#mediaType, #dateModifiedMs})
@TableIndex(name: 'idx_media_files_folder_type', columns: {#folderId, #mediaType})
@TableIndex(name: 'idx_media_files_generation', columns: {#generationModified})
@TableIndex(name: 'idx_media_files_title', columns: {#title})
@TableIndex(name: 'idx_media_files_size_bytes', columns: {#sizeBytes})
class MediaFiles extends Table {
  @override
  String get tableName => 'media_files';

  TextColumn get id => text().clientDefault(newRecordId)();
  TextColumn get contentUri => text().unique()();
  IntColumn get mediaStoreId => integer().nullable()();
  TextColumn get folderId => text()
      .nullable()
      .references(MediaFolders, #id, onDelete: KeyAction.setNull)();
  TextColumn get mediaType => text().map(const MediaTypeConverter())();
  TextColumn get title => text()();
  TextColumn get displayName => text()();
  TextColumn get mimeType => text()();
  IntColumn get sizeBytes => integer()();
  IntColumn get durationMs => integer().nullable()();
  IntColumn get widthPx => integer().nullable()();
  IntColumn get heightPx => integer().nullable()();
  IntColumn get dateAddedMs => integer()();
  IntColumn get dateModifiedMs => integer()();
  IntColumn get generationModified => integer().nullable()();
  BoolColumn get isMissing => boolean().withDefault(const Constant(false))();
  TextColumn get thumbnailKey => text().nullable()();
  TextColumn get contentHash => text().nullable()();
  IntColumn get createdAtMs => integer()();
  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Extended technical, audio-tag, and EXIF metadata (1:1 with [MediaFiles]).
@DataClassName('MediaMetadataRow')
@TableIndex(name: 'idx_media_metadata_album', columns: {#album, #artist})
@TableIndex(name: 'idx_media_metadata_artist', columns: {#artist})
@TableIndex(name: 'idx_media_metadata_genre', columns: {#genre})
@TableIndex(name: 'idx_media_metadata_phash', columns: {#perceptualHash})
class MediaMetadatas extends Table {
  @override
  String get tableName => 'media_metadata';

  TextColumn get mediaFileId =>
      text().references(MediaFiles, #id, onDelete: KeyAction.cascade)();

  // Video technical properties
  TextColumn get containerFormat => text().nullable()();
  TextColumn get videoCodec => text().nullable()();
  IntColumn get videoBitrateBps => integer().nullable()();
  RealColumn get frameRate => real().nullable()();
  IntColumn get bitDepth => integer().nullable()();
  TextColumn get hdrFormat => text().nullable()();
  TextColumn get colorTransfer => text().nullable()();
  IntColumn get rotationDeg => integer().withDefault(const Constant(0))();

  // Audio tags & technical properties
  TextColumn get artist => text().nullable()();
  TextColumn get album => text().nullable()();
  IntColumn get albumId => integer().nullable()();
  TextColumn get albumArtist => text().nullable()();
  TextColumn get genre => text().nullable()();
  IntColumn get trackNumber => integer().nullable()();
  IntColumn get discNumber => integer().nullable()();
  IntColumn get releaseYear => integer().nullable()();
  TextColumn get audioCodec => text().nullable()();
  IntColumn get audioBitrateBps => integer().nullable()();
  IntColumn get sampleRateHz => integer().nullable()();
  IntColumn get channelCount => integer().nullable()();
  BoolColumn get hasEmbeddedArt => boolean().withDefault(const Constant(false))();
  TextColumn get lyricsUri => text().nullable()();

  // Image & EXIF summary properties
  TextColumn get imageFormat => text().nullable()();
  BoolColumn get isAnimated => boolean().withDefault(const Constant(false))();
  BoolColumn get hasAlpha => boolean().withDefault(const Constant(false))();
  TextColumn get perceptualHash => text().nullable()();
  TextColumn get cameraMake => text().nullable()();
  TextColumn get cameraModel => text().nullable()();
  IntColumn get takenAtMs => integer().nullable()();
  IntColumn get iso => integer().nullable()();
  RealColumn get aperture => real().nullable()();
  TextColumn get shutterSpeed => text().nullable()();
  RealColumn get focalLengthMm => real().nullable()();
  RealColumn get gpsLatitude => real().nullable()();
  RealColumn get gpsLongitude => real().nullable()();
  TextColumn get colorSpace => text().nullable()();
  TextColumn get originalBackupUri => text().nullable()();

  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column<Object>> get primaryKey => {mediaFileId};
}
