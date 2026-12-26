import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import 'media_tables.dart';

const Uuid _uuid = Uuid();

/// User-created playlists (video, audio, or mixed).
@DataClassName('PlaylistRow')
@TableIndex(name: 'idx_playlists_kind_updated', columns: {#kind, #updatedAtMs})
class Playlists extends Table {
  @override
  String get tableName => 'playlists';

  TextColumn get id => text().clientDefault(() => _uuid.v4())();
  TextColumn get name => text()();
  TextColumn get kind => text()(); // 'video' | 'audio' | 'mixed'
  TextColumn get description => text().nullable()();
  TextColumn get coverMediaFileId => text()
      .nullable()
      .references(MediaFiles, #id, onDelete: KeyAction.setNull)();
  IntColumn get createdAtMs => integer()();
  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Ordered items belonging to a [Playlists] record.
@DataClassName('PlaylistItemRow')
@TableIndex(name: 'idx_playlist_items_order', columns: {#playlistId, #position}, unique: true)
@TableIndex(name: 'idx_playlist_items_media', columns: {#mediaFileId})
class PlaylistItems extends Table {
  @override
  String get tableName => 'playlist_items';

  TextColumn get id => text().clientDefault(() => _uuid.v4())();
  TextColumn get playlistId =>
      text().references(Playlists, #id, onDelete: KeyAction.cascade)();
  TextColumn get mediaFileId =>
      text().references(MediaFiles, #id, onDelete: KeyAction.cascade)();
  IntColumn get position => integer()();
  IntColumn get addedAtMs => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Chronological log of playback sessions.
@DataClassName('PlaybackHistoryRow')
@TableIndex(name: 'idx_playback_history_started', columns: {#startedAtMs})
@TableIndex(name: 'idx_playback_history_media', columns: {#mediaFileId, #startedAtMs})
class PlaybackHistories extends Table {
  @override
  String get tableName => 'playback_history';

  TextColumn get id => text().clientDefault(() => _uuid.v4())();
  TextColumn get mediaFileId =>
      text().references(MediaFiles, #id, onDelete: KeyAction.cascade)();
  IntColumn get startedAtMs => integer()();
  IntColumn get endedAtMs => integer().nullable()();
  IntColumn get watchedDurationMs => integer().withDefault(const Constant(0))();
  TextColumn get engineUsed => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Resume position and per-media playback preferences (1:1 with [MediaFiles]).
@DataClassName('PlaybackProgressRow')
@TableIndex(name: 'idx_playback_progress_continue', columns: {#isCompleted, #lastPlayedAtMs})
class PlaybackProgresses extends Table {
  @override
  String get tableName => 'playback_progress';

  TextColumn get mediaFileId =>
      text().references(MediaFiles, #id, onDelete: KeyAction.cascade)();
  IntColumn get positionMs => integer().withDefault(const Constant(0))();
  IntColumn get durationMs => integer().nullable()();
  RealColumn get completionRatio => real().withDefault(const Constant(0))();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
  IntColumn get audioTrackIndex => integer().nullable()();
  IntColumn get subtitleTrackIndex => integer().nullable()();
  IntColumn get audioDelayMs => integer().withDefault(const Constant(0))();
  IntColumn get subtitleDelayMs => integer().withDefault(const Constant(0))();
  RealColumn get playbackSpeed => real().withDefault(const Constant(1.0))();
  TextColumn get zoomMode => text().withDefault(const Constant('fit'))();
  TextColumn get preferredEngine => text().nullable()();
  IntColumn get lastPlayedAtMs => integer()();

  @override
  Set<Column<Object>> get primaryKey => {mediaFileId};
}

/// Explicit favorites join table (allows ordering & timestamps independently of [MediaFiles]).
@DataClassName('FavoriteRow')
@TableIndex(name: 'idx_favorites_media', columns: {#mediaFileId}, unique: true)
@TableIndex(name: 'idx_favorites_created', columns: {#createdAtMs})
class Favorites extends Table {
  @override
  String get tableName => 'favorites';

  TextColumn get id => text().clientDefault(() => _uuid.v4())();
  TextColumn get mediaFileId =>
      text().references(MediaFiles, #id, onDelete: KeyAction.cascade)();
  IntColumn get createdAtMs => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
