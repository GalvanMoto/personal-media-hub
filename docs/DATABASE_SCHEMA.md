# Local Database Schema (Drift / SQLite)

> **Architecture:** Local-first SQLite via **Drift `2.35+` + `drift_flutter`** (Dart build hooks — no obsolete `sqlite3_flutter_libs`).
> **Location in Code:** `lib/core/database/`
> **Security Rule:** OAuth access/refresh tokens and secrets are **NEVER** stored in SQLite. They belong exclusively in **Android Keystore + Jetpack DataStore + Google Tink**.

---

## 1. Engine Configuration

- **Journal mode:** `PRAGMA journal_mode = WAL;` (concurrent background indexing + responsive UI reads)
- **Integrity:** `PRAGMA foreign_keys = ON;`
- **Durability / Performance:** `PRAGMA synchronous = NORMAL;`
- **Primary keys:** **UUID v4 strings** (`clientDefault(() => _uuid.v4())`) across all entities except singleton-keyed `app_settings` (`key`) and 1:1 extensions (`media_metadata`, `playback_progress` keyed by `media_file_id`).
- **Migrations:** Explicit `schemaVersion` + `MigrationStrategy` (`onCreate`, `onUpgrade`, `beforeOpen`). Current release uses **`schemaVersion = 2`** (upgraded from v1 via `addColumn(mediaMetadatas.albumId)` and two lookup indexes).
- **Transactions:** Multi-table mutations wrap inside Drift `transaction(() async { ... })` (e.g., `FoundationDao.upsertSetting`).
- **Zero backend dependency:** All playback, playlists, history, favorites, and settings operate 100% offline.

---

## 2. Entity Relationship Diagram

```mermaid
erDiagram
    media_folders ||--o{ media_files : contains
    media_files ||--o| media_metadata : extends
    media_files ||--o| playback_progress : tracks
    media_files ||--o{ playback_history : logs
    media_files ||--o| favorites : bookmarked_as
    playlists ||--o{ playlist_items : contains
    media_files ||--o{ playlist_items : referenced_by
    cloud_accounts ||--o{ upload_tasks : owns
    media_files ||--o{ upload_tasks : uploads
```

---

## 3. Schema Tables (11 Core Entities — `schemaVersion = 2`)

### 1. `media_folders` (`MediaFolders`)
| Column | Type | Constraints / Index | Purpose |
| :--- | :--- | :--- | :--- |
| `id` | TEXT | PK (UUID v4) | Stable local identifier |
| `source_type` | TEXT | NOT NULL, IDX (`idx_media_folders_source`) | `mediastore` \| `saf` |
| `uri` | TEXT | NOT NULL, UNIQUE | `content://` bucket or SAF tree URI |
| `relative_path` | TEXT | NULL | Display path relative to volume |
| `display_name` | TEXT | NOT NULL | Folder title |
| `is_favorite` | INTEGER (bool) | DEFAULT 0, IDX (`idx_media_folders_favorite`) | Quick pin |
| `is_excluded` | INTEGER (bool) | DEFAULT 0 | Hidden from scans |
| `item_count` | INTEGER | DEFAULT 0 | Cached count |
| `last_scanned_at_ms` | INTEGER | NULL | Incremental scan watermark |
| `created_at_ms` / `updated_at_ms` | INTEGER | NOT NULL | Timestamps |

### 2. `media_files` (`MediaFiles`)
| Column | Type | Constraints / Index | Purpose |
| :--- | :--- | :--- | :--- |
| `id` | TEXT | PK (UUID v4) | Stable UUID |
| `content_uri` | TEXT | NOT NULL, UNIQUE | `content://` URI (never rely on raw path) |
| `media_store_id` | INTEGER | NULL | Android MediaStore row ID |
| `folder_id` | TEXT | NULL, FK → `media_folders(id)` SET NULL | Parent folder |
| `media_type` | TEXT | NOT NULL, IDX (`idx_media_files_type_modified`, `idx_media_files_folder_type`) | `video` \| `audio` \| `image` |
| `title` / `display_name` / `mime_type` | TEXT | NOT NULL, IDX (`idx_media_files_title`) | Display & sharing metadata |
| `size_bytes` | INTEGER | NOT NULL, IDX (`idx_media_files_size_bytes`) | File size & duplicate grouping |
| `duration_ms` / `width_px` / `height_px` | INTEGER | NULL | Media dimensions |
| `date_added_ms` / `date_modified_ms` | INTEGER | NOT NULL | Sorting & change detection |
| `generation_modified` | INTEGER | NULL, IDX (`idx_media_files_generation`) | Incremental cursor (API 30+) |
| `is_missing` | INTEGER (bool) | DEFAULT 0 | Soft tombstone |
| `thumbnail_key` / `content_hash` | TEXT | NULL | LRU cache key & exact dedupe hash |
| `created_at_ms` / `updated_at_ms` | INTEGER | NOT NULL | Timestamps |

### 3. `media_metadata` (`MediaMetadatas`)
1:1 extension keyed by `media_file_id` (PK, FK → `media_files(id)` CASCADE).
- **Video:** `container_format`, `video_codec`, `video_bitrate_bps`, `frame_rate`, `bit_depth`, `hdr_format`, `color_transfer`, `rotation_deg`
- **Audio:** `artist`, `album`, `album_id` *(added in v2)*, `album_artist`, `genre`, `track_number`, `disc_number`, `release_year`, `audio_codec`, `audio_bitrate_bps`, `sample_rate_hz`, `channel_count`, `has_embedded_art`, `lyrics_uri`
- **Image / EXIF:** `image_format`, `is_animated`, `has_alpha`, `perceptual_hash`, `camera_make`, `camera_model`, `taken_at_ms`, `iso`, `aperture`, `shutter_speed`, `focal_length_mm`, `gps_latitude`, `gps_longitude`, `color_space`, `original_backup_uri`
- **Indexes:** `idx_media_metadata_album (album, artist)`, `idx_media_metadata_artist (artist)`, `idx_media_metadata_genre (genre)`, `idx_media_metadata_phash (perceptual_hash)`

### 4. `playlists` (`Playlists`)
`id` (UUID PK), `name`, `kind` (`video` \| `audio` \| `mixed`), `description`, `cover_media_file_id` (FK SET NULL), `created_at_ms`, `updated_at_ms`. Index: `idx_playlists_kind_updated (kind, updated_at_ms)`.

### 5. `playlist_items` (`PlaylistItems`)
`id` (UUID PK), `playlist_id` (FK CASCADE), `media_file_id` (FK CASCADE), `position`, `added_at_ms`. Indexes: UNIQUE `idx_playlist_items_order (playlist_id, position)`, `idx_playlist_items_media (media_file_id)`.

### 6. `playback_history` (`PlaybackHistories`)
`id` (UUID PK), `media_file_id` (FK CASCADE), `started_at_ms`, `ended_at_ms`, `watched_duration_ms`, `engine_used`. Indexes: `idx_playback_history_started (started_at_ms)`, `idx_playback_history_media (media_file_id, started_at_ms)`.

### 7. `playback_progress` (`PlaybackProgresses`)
`media_file_id` (PK, FK CASCADE), `position_ms`, `duration_ms`, `completion_ratio`, `is_completed`, `audio_track_index`, `subtitle_track_index`, `audio_delay_ms`, `subtitle_delay_ms`, `playback_speed`, `zoom_mode`, `preferred_engine`, `last_played_at_ms`. Index: `idx_playback_progress_continue (is_completed, last_played_at_ms)`.

### 8. `favorites` (`Favorites`)
`id` (UUID PK), `media_file_id` (UNIQUE FK CASCADE), `created_at_ms`. Indexes: UNIQUE `idx_favorites_media`, `idx_favorites_created`.

### 9. `cloud_accounts` (`CloudAccounts`)
**Metadata only — ZERO OAuth tokens.**
`id` (UUID PK), `provider` (`google_drive` \| `youtube`), `account_subject_id`, `email`, `display_name`, `granted_scopes` (JSON array), `token_store_key_alias` (pointer into Tink DataStore), `is_active`, `connected_at_ms`, `last_synced_at_ms`. Index: UNIQUE `idx_cloud_accounts_provider (provider, email)`.

### 10. `upload_tasks` (`UploadTasks`)
`id` (UUID PK), `cloud_account_id` (FK SET NULL), `media_file_id` (FK SET NULL), `provider`, `source_uri`, `display_name`, `mime_type`, `total_bytes`, `uploaded_bytes`, `resumable_session_uri`, `status`, **`privacy_status` (DEFAULT `'private'`)**, `payload_json`, `remote_id`, `attempt_count`, `last_error`, `created_at_ms`, `updated_at_ms`. Indexes: `idx_upload_tasks_status (status, created_at_ms)`, `idx_upload_tasks_account (cloud_account_id)`.

### 11. `app_settings` (`AppSettings`)
`key` (TEXT PK), `value_json` (TEXT), `updated_at_ms` (INTEGER). Stores only live operational preferences and sync watermarks:
- `ui.theme_mode` (`"amoled"` \| `"dark"` \| `"light"`)
- `ui.accent_color` (`"indigo"` \| `"teal"` \| `"amber"` \| `"rose"`)
- `ui.default_tab` (`0..4`), `ui.animations_enabled`, `ui.haptics_enabled`, `ui.language`
- `library.auto_scan`, `library.thumbnail_quality`, `notifications.scan_progress`
- `sync.last_scan_at_ms`, `sync.last_video_gen`, `sync.last_audio_gen`, `sync.last_image_gen`
- `search.recent_queries`

---

## 4. DAO Layer & Migrations
- **`FoundationDao`:** key-value `app_settings` CRUD and schema version lookup.
- **`MediaLibraryDao` (`lib/core/database/daos/media_library_dao.dart`):** transactional `upsertMediaBatch`, tombstone `reconcileAfterScan`, `markContentUrisMissing`, `saveImageExif`, `watchStorageTotals` (SQL aggregates separated from `StatFs`), paginated `watchMediaPage`, `watchRecentlyAdded`, `watchFolders`, `setFolderExcluded`, `watchAlbums`, `watchArtists`, `watchGenres`, `toggleFavorite`, `watchFavoriteFiles`, `watchPlaylists`, `createPlaylist`, `deletePlaylist`, `findPotentialDuplicates`, `searchMedia`, `searchFolders`, `searchPlaylists`.
- **v2 (Current):** Added `media_metadata.album_id`, `idx_media_files_title`, `idx_media_files_size_bytes`.
- **Planned v3+:** `media_tracks`, FTS5 `media_fts`, `duplicate_groups`, `drive_items`, `youtube_uploads`, `cast_devices`.
