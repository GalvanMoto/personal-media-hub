# Technical Architecture — Personal Media Hub

> **Target:** Android-only (`minSdk 26`, `targetSdk 36`, `compileSdk 36`) · Primary validation target: Realme / OPPO (ColorOS / realme UI)
> **Frontend:** Flutter (Dart) + Riverpod 3 + GoRouter 18 + Drift 2.35 + Freezed 4 + Dio + Pigeon
> **Native Layer:** Kotlin + AndroidX Media3 (Primary, Phase 3) + optional LibVLC fallback (deferred) + MediaStore/SAF + Keystore/Tink + Cast + jUPnP
> **Database Details:** See [DATABASE_SCHEMA.md](DATABASE_SCHEMA.md) · **Device / ColorOS Details:** See [DEVICE_COMPATIBILITY.md](DEVICE_COMPATIBILITY.md)

---

## 1. High-Level System Architecture

```mermaid
flowchart TB
    subgraph Flutter["Flutter Layer (Dart)"]
        UI["Screens & Design System\n(AMOLED Material 3)"]
        State["Riverpod Providers / Controllers\n(AsyncNotifier, StreamProvider)"]
        Domain["Use Cases & Immutable Models\n(Freezed)"]
        DB["Drift (SQLite + WAL + FTS5)\nLocal Metadata, Queue, History"]
        Net["Dio HTTP Client\nGoogle Drive v3 & YouTube v3"]
        Bridge["Pigeon Typed APIs +\nEventChannels"]
    end

    subgraph Android["Native Android Layer (Kotlin Modules)"]
        PC["platform_channels\n(Pigeon Handlers & Streams)"]
        Media["media_engine\nMedia3 ExoPlayer (Primary)\nLibVLC Fallback (Optional Flavor)\nMediaLibraryService (Audio/Auto)"]
        Cast["casting\nCast SDK (media3-cast)\njUPnP DLNA/UPnP\nLocal LAN HTTP Range Server"]
        Storage["storage\nMediaStore Incremental Indexer\nSAF Manager · File Ops · EXIF\nLossless Image Optimizer"]
        Int["integrations\nAndroid Keystore + Tink DataStore\nSharesheet (content:// URIs)\nWorkManager Upload Runner\nPiP & External Display"]
    end

    UI --> State --> Domain
    Domain --> DB
    Domain --> Net
    Domain --> Bridge
    Bridge <--> PC
    PC --> Media
    PC --> Cast
    PC --> Storage
    PC --> Int
```

### Architectural Rules
- **Repository Pattern & Dependency Injection:** UI widgets never touch SQLite, Dio, or Pigeon directly. Concrete repositories (`DriftSettingsRepository`, `PigeonDeviceDiagnosticsService`) sit behind Dart `abstract interface class` contracts wired via Riverpod DI providers in `lib/core/di/providers.dart` (easy to fake/mock in unit tests).
- **Phase 1 Engine Decision — Media3 Only Initially:** AndroidX Media3 (`ExoPlayer`) is the **single initial playback implementation** in `android/native/media/`. LibVLC can be added later **only after** real-device compatibility testing justifies the APK size and maintenance cost. We deliberately do NOT implement two playback engines simultaneously.
- **`MainActivity` stays thin:** only hosts `FlutterActivity`, and registers modular Pigeon handlers. It was a `FlutterFragmentActivity` for the planned Cast `MediaRouteButton`, but that class reports only a finished back gesture, so pages could not follow the finger. The Cast picker dialog needs a `FragmentActivity`: when casting is built, show it from a small activity of its own.
- **No all-in-one plugin spaghetti:** Flutter handles UI, navigation, state, Drift DB, and lightweight REST metadata; Kotlin modules under `android/native/{media,storage,casting,background,device,sharing}` handle **diagnostics, media decoding, audio/video services, HDR surfaces, casting, LAN HTTP serving, file I/O, SAF, Keystore crypto, and Android Sharesheet**.
- **Java-keyword safety:** Directory uses `android/native/device/`, while the Kotlin package uses `dev.personal.mediahub.device` (avoiding Java hard keyword `native` in package names).
- **Strict surface rendering rule for video:** Full-screen video uses a native Android **`SurfaceView`** (via Android `PlatformView` Hybrid Composition or a dedicated native playback `Activity`/fragment overlay for uninterrupted PiP + HDR), **NOT** Flutter's `SurfaceTexture` (`Texture` widget). Why? `SurfaceTexture` routes frames through GPU OpenGL/Vulkan texture composition, which breaks zero-copy hardware **HDR10/HDR10+/HLG/Dolby Vision** metadata passthrough, increases memory bandwidth, and drains battery at 4K/60.

---

## 2. Flutter ↔ Kotlin Bridge Strategy

Use **Pigeon** for type-safe, code-generated bidirectional RPC instead of fragile stringly-typed `MethodChannel` maps, paired with `EventChannel` (or Pigeon `@FlutterApi` callbacks) for high-frequency state streams.

| Channel / API Contract | Direction | Responsibility |
| :--- | :--- | :--- |
| `PlaybackControlHostApi` | Dart → Kotlin | `loadMedia`, `play`, `pause`, `seekTo`, `setSpeed`, `setLoopMode`, `setAbRepeat`, `selectTrack`, `setSubtitleDelay`, `setAudioDelay`, `setSubtitleStyle`, `setDecoderMode`, `stepFrame`, `switchEngine`, `enterPip`, `release` |
| `PlaybackStateFlutterApi` | Kotlin → Dart | Throttled state snapshot (position @ ~250 ms while playing, buffered, tracks, active decoder, dropped frames, HDR transfer/color info, audio output format, errors) |
| `AudioSessionHostApi` | Dart → Kotlin | Queue CRUD, shuffle/repeat, crossfade config, equalizer bands, bass boost, virtualizer, sleep timer, metadata edit requests |
| `CapabilityHostApi` | Dart → Kotlin | Queries `MediaCodecList`, display HDR caps (`Display.HdrCapabilities`), `AudioTrack.isDirectPlaybackSupported()` passthrough matrix, Android Auto/PiP availability |
| `MediaLibraryHostApi` | Dart → Kotlin | Incremental `MediaStore` scan (using `GENERATION_MODIFIED` on API 30+), thumbnail generation/cache path, SAF tree picker & persisted URI permissions, file ops (copy/move/rename/delete via MediaStore/SAF) |
| `ImageOpsHostApi` | Dart → Kotlin | EXIF read/strip, lossless rotation, lossless WebP (API 30+ `WEBP_LOSSLESS`) / PNG optimization / JPEG lossless transform (`jpegtran`), perceptual hash for duplicate detection |
| `CastingHostApi` | Dart → Kotlin | Start/stop Cast & jUPnP discovery, connect/disconnect, cast local URI (starts LAN HTTP server), remote transport & volume control, open system screen-cast settings, external display detection |
| `SharingHostApi` | Dart → Kotlin | Launch Android Sharesheet (`ACTION_SEND` / `ACTION_SEND_MULTIPLE`) with `content://` URIs, MIME preservation, `FLAG_GRANT_READ_URI_PERMISSION`, "Open With" |
| `SecureAuthHostApi` | Dart → Kotlin | Read/write/delete OAuth tokens in **Jetpack DataStore + Google Tink (Android Keystore master key)**, Google Sign-In/AppAuth flow |
| `UploadWorkerHostApi` | Dart → Kotlin | Enqueue/pause/resume/cancel WorkManager foreground upload jobs for Google Drive and YouTube resumable uploads (persisting `sessionUri` in SQLite) |

> **Why throttle position updates?** Emitting playback position at 4 Hz (250 ms) with an isolated Riverpod selector (`ref.watch(playbackPositionProvider)`) prevents rebuilding the entire video HUD or home tree at 60/120 Hz. The seekbar interpolates smoothly between ticks with a local `Ticker`/animation controller when playing.

---

## 3. Media Playback Engine Abstraction & Evaluation

### Engine Comparison Matrix

| Criterion | AndroidX Media3 / ExoPlayer (`1.11.x`) | LibVLC (`libvlc-android` 3.6.x) | `libmpv` / `mpv-android` / `media_kit` |
| :--- | :--- | :--- | :--- |
| **Role** | **Primary Engine (Default)** | **Recommended Secondary Fallback** | **Alternative / Future Power-User Option** |
| **License** | Apache 2.0 (core + `dav1d` BSD-2) | LGPL-2.1+ (core `libvlc` dynamic link) | Often **GPL-3.0** in prebuilts; LGPL requires custom `-Dgpl=false` build |
| **Hardware Decoding (`MediaCodec`)** | Best-in-class, zero-copy | Good | Good (`mediacodec-copy` / `mediacodec`) |
| **HDR10 / HDR10+ / HLG / Dolby Vision** | Excellent (native DV profile 10/20 + HDR10+ metadata) | Partial / device-dependent | Good on `gpu-next`, fragile with Flutter overlay |
| **Dolby/DTS HDMI Passthrough** | First-class `AudioCapabilities` + IEC 61937 | Good | Good |
| **Container Breadth (AVI, VOB, FLV, MPG, VC-1)** | Moderate (misses legacy AVI/VOB/VC-1 edge cases) | **Excellent** (built-in FFmpeg/libav) | **Excellent** (FFmpeg-based) |
| **ASS / SSA Complex Styling** | Basic built-in; **full fidelity via `libass-android` (`lib_ass_media`)** | Built-in `libass` | Best-in-class built-in `libass` |
| **Gapless Audio & `MediaLibraryService`** | **Native first-class** (Android Auto, notifications, Bluetooth) | Manual wrapper required | Manual wrapper required |
| **Google Cast Integration** | First-class (`media3-cast`) | Not built-in | Not built-in |
| **Frame Stepping & A-B Repeat** | Custom seek/frame-step wrapper (keyframe/decoder limited) | Moderate | **Best-in-class** |
| **APK Size Impact (arm64-v8a)** | ~4–8 MB (+ ~2–4 MB `dav1d` + FFmpeg audio ext) | ~25–40 MB extra `.so` | ~25–45 MB extra `.so` |
| **16 KB Page Size (Android 15+)** | Compliant | Verify exact patch release via `readelf` | Must build/pin NDK r27+ 16 KB-aligned build |
| **Maintenance & Ecosystem** | Active Google official stack | Active VideoLAN (3.6 stable, 4.0 evolving) | Active community; Flutter `media_kit` focuses on cross-platform |

### Recommended Strategy: Gradle Product Flavors + Runtime Routing
Define a clean Kotlin interface `MediaPlaybackEngine` with concrete implementations:

1. **Flavor `standard` (Default, Apache-2.0/BSD clean, small APK):**
   - `Media3PlaybackEngine` using `media3-exoplayer` + `media3-session` + `media3-cast` + `media3-decoder-av1` (`dav1d`) + optional `lib_ass_media` (verify license before bundling).
   - Handles **95%+** of modern MP4/MKV/WebM/MOV/TS/FLV/H.264/H.265/AV1/VP9/FLAC/AAC/MP3/Opus/HDR content with lowest battery draw and best Android integration.
2. **Flavor `extended` (Power-user / Personal sideload, larger APK):**
   - Includes `Media3PlaybackEngine` as primary **plus** `LibVlcPlaybackEngine` as automatic/manual fallback for containers/codecs Media3 reports as unsupported (e.g., AVI, VOB, DVD-MPG, VC-1, software AC3/EAC3/DTS/TrueHD — subject to patent/licensing disclosures in [CODEC_COMPATIBILITY.md](CODEC_COMPATIBILITY.md)).
   - Alternatively, `Media3` + GPL-3.0 `nextlib-media3ext` FFmpeg audio extension **strictly for personal non-distributed builds** if user prefers unified Media3 UX + software AC3/EAC3/DTS/TrueHD decode without carrying LibVLC's full APK weight.
3. **Engine Router Logic:**
   - Probe container + codec tracks + device `MediaCodecList` support before playback.
   - If user pinned an engine override (`Auto` / `Media3` / `LibVLC`), honor it.
   - On `DecoderException` / unsupported track error in `Auto`, offer seamless one-tap fallback to the secondary engine with exact resume position and clear user notice.

### What is built (2026-12-27)
- `android/native/media`: `PlaybackService` (a `MediaSessionService`) owns one ExoPlayer for both videos and music, so starting either stops the other. `PlaybackClient` is a `MediaController` that drives it from the activity and reports state every 500 ms while playing.
- Only this app may choose what plays. Other apps can still use play, pause and skip through the media session.
- Bridge: `PlaybackHostApi` in `pigeons/system_api.dart` for commands, event channel `dev.personal.mediahub/playback_events` for state. The names in the table above are the original plan.
- Picture: a `SurfaceView` through hybrid composition (`initExpensiveAndroidView`), which keeps it out of a texture.
- Decoders: `PlaybackRenderersFactory` adds nextlib's FFmpeg audio renderer after the phone's own, so it is used only for sound the phone cannot decode. nextlib and Media3 versions must match exactly.
- Dart: `lib/features/player`. `PlayerController` holds the state and saves positions to `playback_progress`.
- There is one build, not the two flavors described above. Because it contains GPL-3.0 code it is for personal use only.

### Audio Engine
The plan for music is **Media3 `ExoPlayer` inside a `MediaLibraryService`** (foreground service `mediaPlayback`) — providing:
- Gapless playback (native `ConcatenatingMediaSource` / playlist timeline).
- Background playback, lock-screen controls, Bluetooth AVRCP/media buttons, headphone unplug (`ACTION_AUDIO_BECOMING_NOISY`).
- Optional **crossfade** via dual-player crossfade coordinator (feature-flagged with volume ramp — cleanly handles seek/skip cancellation).
- Audio FX (`Equalizer`, `BassBoost`, `Virtualizer` attached to `audioSessionId`, with runtime `try/catch` + feature-availability checks because many Android OEMs disable or cap `Virtualizer`/`Equalizer` on Bluetooth/offload/passthrough paths!).
- Android Auto browsable hierarchy directly from the same `MediaLibraryService`.

---

## 4. Casting & Connectivity Architecture

```mermaid
flowchart LR
    Phone["Android Phone\nPersonal Media Hub"]
    HTTP["Local LAN HTTP Server\n(Kotlin Ktor CIO / NanoHTTPD)\n• Bound to active Wi-Fi IPv4\n• Ephemeral port + random token\n• HTTP Range + MIME + HEAD\n• Auto-shutdown timer"]
    CastSDK["Google Cast SDK\n(media3-cast)\nDefault Media Receiver"]
    UPnP["jUPnP 4.x Service\n(SSDP + AVTransport +\nRenderingControl)"]
    Mirror["System Cast Settings\n(ACTION_CAST_SETTINGS)"]
    HDMI["USB-C / HDMI Alt Mode\n(DisplayManager + Presentation)"]

    Phone --> HTTP
    Phone --> CastSDK -->|"http://<wifi-ip>:<port>/<token>/media"| TV1["Chromecast / Google TV"]
    Phone --> UPnP -->|"http://<wifi-ip>:<port>/<token>/media"| TV2["DLNA / Smart TV"]
    HTTP -.-> TV1
    HTTP -.-> TV2
    Phone --> Mirror --> TV3["System Mirroring Target"]
    Phone --> HDMI --> TV4["External Monitor / TV"]
```

### Critical Implementation Details
1. **Why a Local LAN HTTP Server is Mandatory:** Neither Google Cast nor DLNA renderers can read Android `content://` or `file://` URIs. The phone must serve bytes over HTTP with **Range requests** (seeking!) and proper `Content-Type` / `Accept-Ranges: bytes`.
2. **Direct Wi-Fi IPv4 Only (No `.local` mDNS):** Chromecast devices ignore DHCP DNS and hardcode Google DNS (`8.8.8.8` / `8.8.4.4`), so `.local` hostnames fail. Bind and advertise the device's Wi-Fi LAN IPv4 address.
3. **Security of Local HTTP Server:**
   - Generates a fresh CSPRNG 128-bit URL token per cast session.
   - Serves **only** the explicitly queued media item IDs (never exposes arbitrary paths!).
   - Stops automatically when casting ends, Wi-Fi disconnects, or idle timeout expires.
   - Requires `usesCleartextTraffic="false"` globally with a scoped `network_security_config.xml` permitting cleartext **only** for RFC 1918 LAN casting (`192.168.0.0/16`, `10.0.0.0/8`, `172.16.0.0/12`) — or self-signed HTTPS where required.
4. **Why `jUPnP 4.x` (NOT Cling):** `4thline/cling` is abandoned and incompatible with modern Android SDKs. `org.jupnp` (`4.x`) is actively maintained and ships `org.jupnp.android` + `org.jupnp.support`.
5. **Compatibility Pre-check Before Casting:** Check target receiver capabilities vs file container/codec (e.g., MKV/DTS/embedded ASS are **not** natively supported by Cast Default Media Receiver). Show clear user notice ("Direct cast unsupported — audio/container incompatible; try screen mirroring or a DLNA renderer that supports MKV"). Optional future on-device remux/transcode is scoped separately because mobile software transcoding kills battery and thermals.
6. **Screen Mirroring vs Media Casting:** Full phone screen mirroring launches Android's official `Settings.ACTION_CAST_SETTINGS` picker. Third-party apps cannot access unrestricted Miracast APIs or bypass HDCP/DRM `FLAG_SECURE`.

---

## 5. Local Database Schema (Drift / SQLite)

> **Authoritative Phase 1 schema:** See [DATABASE_SCHEMA.md](DATABASE_SCHEMA.md) for the implemented **11-entity UUID-based Drift schema** (`media_folders`, `media_files`, `media_metadata`, `playlists`, `playlist_items`, `playback_history`, `playback_progress`, `favorites`, `cloud_accounts`, `upload_tasks`, `app_settings`) in `lib/core/database/`. Below is the long-term target evolution (adding FTS5, `media_tracks`, `duplicate_groups`, `drive_items`, `youtube_uploads`, and `cast_devices` in Phases 3–6).

Configuration:
- **WAL mode** (`PRAGMA journal_mode = WAL`) for concurrent background indexing + UI reads.
- **Foreign keys ON** (`PRAGMA foreign_keys = ON`).
- **Schema migrations** managed explicitly via Drift `schemaVersion` + step-by-step migration tests.
- **Pagination** everywhere via keyset cursors (`(sort_col, id)`) instead of loading full tables into memory.
- **FTS5 virtual table** (`media_fts`) for instant global search across title, filename, artist, album, folder, and tags.

### Entity Relationship Overview

```mermaid
erDiagram
    folders ||--o{ media_items : contains
    media_items ||--o| video_details : extends
    media_items ||--o| audio_details : extends
    media_items ||--o| image_details : extends
    media_items ||--o| image_exif : extends
    media_items ||--o{ media_tracks : has
    media_items ||--o| playback_state : tracks
    media_items ||--o{ playback_history : logs
    playlists ||--o{ playlist_items : contains
    media_items ||--o{ playlist_items : referenced_by
    duplicate_groups ||--o{ duplicate_members : groups
    media_items ||--o{ duplicate_members : matched_in
    media_items ||--o{ upload_jobs : queued_for
    upload_jobs ||--o| youtube_uploads : records
    upload_jobs ||--o| drive_items : maps_to
```

### Table Definitions

```sql
-- 1. Indexed folders (MediaStore buckets + user-granted SAF trees)
CREATE TABLE folders (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  source_type TEXT NOT NULL CHECK(source_type IN ('mediastore','saf')),
  uri TEXT NOT NULL UNIQUE,            -- content:// tree URI or bucket key
  relative_path TEXT,
  display_name TEXT NOT NULL,
  is_favorite INTEGER NOT NULL DEFAULT 0,
  is_excluded INTEGER NOT NULL DEFAULT 0,
  last_scanned_at INTEGER,
  item_count INTEGER NOT NULL DEFAULT 0
);

-- 2. Unified media catalog (metadata only — never blobs/full images)
CREATE TABLE media_items (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  content_uri TEXT NOT NULL UNIQUE,    -- content:// URI (never rely solely on raw path)
  mediastore_id INTEGER,
  folder_id INTEGER REFERENCES folders(id) ON DELETE SET NULL,
  media_type TEXT NOT NULL CHECK(media_type IN ('video','audio','image')),
  title TEXT NOT NULL,
  display_name TEXT NOT NULL,
  mime_type TEXT NOT NULL,
  size_bytes INTEGER NOT NULL,
  duration_ms INTEGER,                 -- video / audio
  width INTEGER,                       -- video / image
  height INTEGER,                      -- video / image
  date_added INTEGER NOT NULL,
  date_modified INTEGER NOT NULL,
  generation_modified INTEGER,         -- MediaStore incremental sync cursor (API 30+)
  is_favorite INTEGER NOT NULL DEFAULT 0,
  is_missing INTEGER NOT NULL DEFAULT 0, -- soft tombstone until user cleans or file returns
  thumbnail_key TEXT,                  -- hash key into disk LRU cache
  content_hash TEXT                    -- optional lazy SHA-256 / partial hash for dedupe
);
CREATE INDEX idx_media_type_date ON media_items(media_type, date_modified DESC);
CREATE INDEX idx_media_folder ON media_items(folder_id, media_type);
CREATE INDEX idx_media_favorite ON media_items(is_favorite, media_type);
CREATE INDEX idx_media_gen ON media_items(generation_modified);

-- 3. Type-specific detail tables (1:1 with media_items)
CREATE TABLE video_details (
  media_id INTEGER PRIMARY KEY REFERENCES media_items(id) ON DELETE CASCADE,
  container TEXT,                      -- mp4, mkv, avi, webm...
  video_codec TEXT,                    -- h264, hevc, av1, vp9...
  bitrate_bps INTEGER,
  frame_rate REAL,
  bit_depth INTEGER,                   -- 8, 10, 12
  hdr_format TEXT,                     -- sdr, hdr10, hdr10_plus, hlg, dolby_vision
  color_transfer TEXT,
  rotation_deg INTEGER DEFAULT 0
);

CREATE TABLE audio_details (
  media_id INTEGER PRIMARY KEY REFERENCES media_items(id) ON DELETE CASCADE,
  artist TEXT,
  album TEXT,
  album_artist TEXT,
  genre TEXT,
  track_number INTEGER,
  disc_number INTEGER,
  year INTEGER,
  audio_codec TEXT,                    -- flac, mp3, aac, opus, alac...
  bitrate_bps INTEGER,
  sample_rate_hz INTEGER,
  channel_count INTEGER,
  bit_depth INTEGER,
  lyrics_uri TEXT,
  has_embedded_art INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX idx_audio_album ON audio_details(album, disc_number, track_number);
CREATE INDEX idx_audio_artist ON audio_details(artist, album);
CREATE INDEX idx_audio_genre ON audio_details(genre);

CREATE TABLE image_details (
  media_id INTEGER PRIMARY KEY REFERENCES media_items(id) ON DELETE CASCADE,
  format TEXT,                         -- jpeg, png, webp, gif, heic, avif, raw
  orientation INTEGER DEFAULT 0,
  is_animated INTEGER NOT NULL DEFAULT 0,
  has_alpha INTEGER NOT NULL DEFAULT 0,
  perceptual_hash TEXT,                -- dHash / pHash for near-duplicate grouping
  original_backup_uri TEXT             -- set when user saves optimized copy & keeps link
);
CREATE INDEX idx_image_phash ON image_details(perceptual_hash);

CREATE TABLE image_exif (
  media_id INTEGER PRIMARY KEY REFERENCES media_items(id) ON DELETE CASCADE,
  camera_make TEXT,
  camera_model TEXT,
  lens_model TEXT,
  taken_at INTEGER,
  iso INTEGER,
  aperture REAL,
  shutter_speed TEXT,
  focal_length_mm REAL,
  gps_lat REAL,                        -- stripped on export/share if user enables privacy option
  gps_lng REAL,
  color_space TEXT
);

-- 4. Multi-track metadata (cached on probe for instant track picker & diagnostics)
CREATE TABLE media_tracks (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  media_id INTEGER NOT NULL REFERENCES media_items(id) ON DELETE CASCADE,
  track_type TEXT NOT NULL CHECK(track_type IN ('video','audio','subtitle')),
  track_index INTEGER NOT NULL,
  is_external INTEGER NOT NULL DEFAULT 0,
  external_uri TEXT,
  codec TEXT,
  language TEXT,
  label TEXT,
  channels INTEGER,
  sample_rate_hz INTEGER,
  is_default INTEGER NOT NULL DEFAULT 0,
  is_forced INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX idx_tracks_media ON media_tracks(media_id, track_type);

-- 5. Resume / playback preferences per item
CREATE TABLE playback_state (
  media_id INTEGER PRIMARY KEY REFERENCES media_items(id) ON DELETE CASCADE,
  position_ms INTEGER NOT NULL DEFAULT 0,
  duration_ms INTEGER,
  completion_ratio REAL NOT NULL DEFAULT 0.0,
  is_completed INTEGER NOT NULL DEFAULT 0,
  selected_audio_track_id INTEGER,
  selected_subtitle_track_id INTEGER,
  audio_delay_ms INTEGER NOT NULL DEFAULT 0,
  subtitle_delay_ms INTEGER NOT NULL DEFAULT 0,
  playback_speed REAL NOT NULL DEFAULT 1.0,
  zoom_mode TEXT NOT NULL DEFAULT 'fit',
  preferred_engine TEXT,               -- null=auto, 'media3', 'libvlc'
  last_played_at INTEGER NOT NULL
);
CREATE INDEX idx_playback_continue ON playback_state(is_completed, last_played_at DESC);

-- 6. Chronological history log
CREATE TABLE playback_history (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  media_id INTEGER NOT NULL REFERENCES media_items(id) ON DELETE CASCADE,
  started_at INTEGER NOT NULL,
  ended_at INTEGER,
  watched_ms INTEGER NOT NULL DEFAULT 0,
  engine_used TEXT
);
CREATE INDEX idx_history_time ON playback_history(started_at DESC);

-- 7. Playlists
CREATE TABLE playlists (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  kind TEXT NOT NULL CHECK(kind IN ('video','audio','mixed')),
  description TEXT,
  cover_media_id INTEGER REFERENCES media_items(id) ON DELETE SET NULL,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
);

CREATE TABLE playlist_items (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  playlist_id INTEGER NOT NULL REFERENCES playlists(id) ON DELETE CASCADE,
  media_id INTEGER NOT NULL REFERENCES media_items(id) ON DELETE CASCADE,
  position INTEGER NOT NULL,
  added_at INTEGER NOT NULL,
  UNIQUE(playlist_id, position)
);
CREATE INDEX idx_playlist_items_order ON playlist_items(playlist_id, position);

-- 8. Duplicate image detection
CREATE TABLE duplicate_groups (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  match_type TEXT NOT NULL CHECK(match_type IN ('exact','near')),
  signature TEXT NOT NULL,
  created_at INTEGER NOT NULL
);

CREATE TABLE duplicate_members (
  group_id INTEGER NOT NULL REFERENCES duplicate_groups(id) ON DELETE CASCADE,
  media_id INTEGER NOT NULL REFERENCES media_items(id) ON DELETE CASCADE,
  PRIMARY KEY (group_id, media_id)
);

-- 9. Persistent resumable upload queue (Google Drive & YouTube)
CREATE TABLE upload_jobs (
  id TEXT PRIMARY KEY,                 -- UUID
  provider TEXT NOT NULL CHECK(provider IN ('google_drive','youtube')),
  media_id INTEGER REFERENCES media_items(id) ON DELETE SET NULL,
  source_uri TEXT NOT NULL,
  display_name TEXT NOT NULL,
  mime_type TEXT NOT NULL,
  total_bytes INTEGER NOT NULL,
  uploaded_bytes INTEGER NOT NULL DEFAULT 0,
  resumable_session_uri TEXT,          -- encrypted or kept strictly app-private; cleared on completion
  status TEXT NOT NULL CHECK(status IN (
    'queued','optimizing','uploading','paused','waiting_network','completed','failed','cancelled'
  )),
  attempt_count INTEGER NOT NULL DEFAULT 0,
  last_error TEXT,
  privacy_status TEXT CHECK(privacy_status IN ('private','unlisted','public')), -- YouTube ONLY; ALWAYS defaults to 'private'
  payload_json TEXT NOT NULL,          -- title, description, tags, playlistId, targetDriveFolderId, optimizeFlag
  remote_id TEXT,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
);
CREATE INDEX idx_upload_status ON upload_jobs(status, created_at);

-- 10. YouTube upload history (mirrored for quick status & privacy changes)
CREATE TABLE youtube_uploads (
  video_id TEXT PRIMARY KEY,
  job_id TEXT REFERENCES upload_jobs(id) ON DELETE SET NULL,
  title TEXT NOT NULL,
  description TEXT,
  tags_json TEXT,
  privacy_status TEXT NOT NULL DEFAULT 'private' CHECK(privacy_status IN ('private','unlisted','public')),
  playlist_id TEXT,
  processing_status TEXT,
  uploaded_at INTEGER NOT NULL,
  last_synced_at INTEGER
);

-- 11. Google Drive local mirror cache (for app-managed / picker-opened files)
CREATE TABLE drive_items (
  drive_file_id TEXT PRIMARY KEY,
  parent_id TEXT,
  local_media_id INTEGER REFERENCES media_items(id) ON DELETE SET NULL,
  name TEXT NOT NULL,
  mime_type TEXT NOT NULL,
  is_folder INTEGER NOT NULL DEFAULT 0,
  size_bytes INTEGER,
  optimized_from_bytes INTEGER,
  md5_checksum TEXT,
  modified_at INTEGER,
  last_synced_at INTEGER NOT NULL
);
CREATE INDEX idx_drive_parent ON drive_items(parent_id, is_folder DESC, name);

-- 12. Recently seen cast / DLNA devices
CREATE TABLE cast_devices (
  device_id TEXT PRIMARY KEY,
  protocol TEXT NOT NULL CHECK(protocol IN ('google_cast','dlna')),
  friendly_name TEXT NOT NULL,
  model_name TEXT,
  last_ip TEXT,
  capabilities_json TEXT,
  last_connected_at INTEGER
);

-- 13. Non-sensitive app settings & dashboard layout JSON (tokens NEVER stored here!)
CREATE TABLE app_settings (
  key TEXT PRIMARY KEY,
  value_json TEXT NOT NULL,
  updated_at INTEGER NOT NULL
);

-- 14. FTS5 global instant search
CREATE VIRTUAL TABLE media_fts USING fts5(
  title,
  display_name,
  artist,
  album,
  genre,
  folder_name,
  content=''
);
```

> **Security Note:** OAuth access tokens, refresh tokens, and sensitive credentials are **never** stored in SQLite. They live exclusively in Android **Jetpack DataStore + Google Tink** protected by an **Android Keystore** master key.

---

## 6. Complete Application Folder Structure

```text
multimedia player/
├── README.md
├── docs/
│   ├── ARCHITECTURE.md
│   ├── DEVICE_COMPATIBILITY.md
│   ├── DATABASE_SCHEMA.md
│   ├── DEVELOPMENT_PLAN.md
│   ├── CI_CD.md
│   ├── FEATURES.md
│   ├── CODEC_COMPATIBILITY.md
│   ├── ANDROID_DEVICE_COMPATIBILITY.md
│   ├── GOOGLE_INTEGRATIONS.md
│   ├── API_CONFIGURATION.md
│   ├── PERMISSIONS.md
│   ├── CHANGELOG.md
│   └── KNOWN_LIMITATIONS.md
├── pubspec.yaml
├── analysis_options.yaml
├── pigeons/                             # Pigeon Dart <-> Kotlin interface definitions
│   ├── playback_api.dart
│   ├── library_api.dart
│   ├── casting_api.dart
│   ├── image_ops_api.dart
│   └── platform_api.dart
├── .github/workflows/
│   └── android-ci.yml                   # Cloud APK builder (arm64-v8a split + analyze + 16KB check)
├── lib/
│   ├── main.dart
│   ├── app/
│   │   ├── app.dart                     # MaterialApp.router, theme, shortcuts, PiP observer
│   │   ├── bootstrap.dart               # Error boundaries, Drift init, Riverpod container
│   │   └── lifecycle_observer.dart
│   ├── core/
│   │   ├── constants/                   # Defaults (e.g., YouTube privacy = 'private'), limits
│   │   ├── theme/                       # AMOLED & dark palettes, typography, radii, motion tokens
│   │   ├── router/                      # GoRouter shell (Home, Videos, Music, Photos, Browse, Settings)
│   │   ├── database/                    # Drift database, DAOs, migrations, FTS5 sync
│   │   ├── permissions/                 # Permission state machine (API 26–36)
│   │   ├── security/                    # Token store bridge, privacy redaction helpers
│   │   ├── network/                     # Dio client, interceptors, retry/backoff, connectivity
│   │   ├── platform/                    # Generated Pigeon bindings + EventChannel streams
│   │   └── utilities/                   # Formatters, keyset pagination, hash utils
│   ├── features/
│   │   ├── home/                        # Customizable dashboard sections, storage summary, quick actions
│   │   ├── videos/                      # Video library, folders, detail sheet, full-screen HUD player
│   │   ├── audio/                       # Albums, artists, genres, queue, Now Playing, EQ, lyrics, tags
│   │   ├── photos/                      # Gallery grid/list, viewer, EXIF, editor, optimizer, dedupe
│   │   ├── file_manager/                # Internal/SD/SAF explorer, multi-select, copy/move/rename/delete
│   │   ├── playlists/                   # CRUD, reorder, M3U/M3U8 import/export
│   │   ├── search/                      # Global FTS5 search + filters
│   │   ├── casting/                     # Device picker, Cast & DLNA controls, mirroring shortcut
│   │   ├── youtube/                     # Account, resumable queue, metadata editor, privacy guard
│   │   ├── google_drive/                # Account, folder browser, optimize->upload flow, storage quota
│   │   ├── sharing/                     # Sharesheet triggers, multi-share, copy/save/open-with
│   │   └── settings/                    # Theme, gestures, codecs/engine, backup/restore, diagnostics
│   └── shared/
│       ├── models/                      # Freezed domain models & enums
│       ├── services/                    # Upload coordinator, thumbnail cache, settings backup
│       └── widgets/                     # Mini-player, state views (loading/empty/error/offline/denied)
├── android/
│   ├── settings.gradle.kts              # Includes modular Gradle subprojects
│   ├── build.gradle.kts
│   ├── app/                             # Thin shell: MainActivity, Manifest, flavors (standard/extended)
│   │   └── src/main/res/xml/
│   │       ├── network_security_config.xml
│   │       └── automotive_app_desc.xml
│   ├── media_engine/                    # Kotlin module: PlaybackEngine interface, Media3 impl,
│   │   │                                # optional LibVLC impl, MediaLibraryService (Audio/Auto),
│   │   │                                # AudioFX, PiP, Codec/HDR/Passthrough capability probe
│   ├── casting/                         # Kotlin module: CastOptionsProvider, media3-cast bridge,
│   │   │                                # jUPnP Android service, LAN HTTP Range server, DisplayManager
│   ├── storage/                         # Kotlin module: MediaStore incremental scanner, SAF helper,
│   │   │                                # thumbnails, EXIF, lossless image optimizer, file ops
│   ├── integrations/                    # Kotlin module: Keystore+Tink DataStore, Google Auth,
│   │   │                                # WorkManager resumable uploader, Sharesheet intent builder
│   └── platform_channels/               # Kotlin module: generated Pigeon stubs + handler registration
└── test/
    ├── core/
    ├── features/
    └── integration_test/                # Physical-device tests via adb/flutter test -d
```

---

## 7. Dependencies & Licensing Assessment

| Layer | Package / Library | Purpose | License | Notes / Risk |
| :--- | :--- | :--- | :--- | :--- |
| Flutter | `flutter_riverpod` / `riverpod_annotation` | State management | MIT | Clean |
| Flutter | `go_router` | Declarative navigation | BSD-3 | Clean |
| Flutter | `freezed` + `json_serializable` | Immutable models | MIT | Dev codegen |
| Flutter | `drift` + `drift_flutter` | Local SQLite (Dart build hooks; replaces EOL `sqlite3_flutter_libs`) | MIT | Verify 16 KB `.so` alignment in CI |
| Flutter | `dio` | HTTP / resumable upload chunks | MIT | Clean |
| Flutter | `pigeon` | Type-safe Dart↔Kotlin bridge | BSD-3 | Dev codegen |
| Flutter | `extended_image` / `cached_network_image` | Photo zoom/pan & Drive thumbs | MIT | Memory-aware cache caps required |
| Android | `androidx.media3:*` (`1.11.x`) | ExoPlayer, Session, Cast, UI, Dash/HLS | Apache 2.0 | Primary engine |
| Android | `androidx.media3:media3-decoder-av1` | `dav1d` software AV1 fallback | Apache 2.0 / BSD-2 | Clean |
| Android | `org.videolan.android:libvlc-all` (`3.6.x`) | Optional secondary fallback engine | LGPL-2.1+ | `extended` flavor only; verify 16 KB alignment & dynamic-link notices |
| Android | `peerless2012/libass-android` | Optional ASS/SSA full fidelity on Media3 | LGPL-2.1+ / check sub-libs (`harfbuzz`, `freetype`, `fribidi`) | Verify exact transitive licenses & 16 KB page alignment |
| Android | `nextlib-media3ext` (optional alternative) | Prebuilt FFmpeg Media3 decoders (AC3/EAC3/DTS/TrueHD) | **GPL-3.0** | **Copyleft + codec patent risk!** Personal non-distributed APK only unless open-sourcing app & resolving patents |
| Android | `org.jupnp:*` (`4.x`) | DLNA / UPnP discovery & AVTransport | EPL-2.0 | Replaces abandoned Cling |
| Android | `com.google.android.gms:play-services-cast-framework` | Google Cast SDK | Google APIs ToS | Closed-source Play Services dep (standard Android) |
| Android | `androidx.datastore:datastore` + `tink-android` (`datastore-tink`) | Encrypted OAuth token storage | Apache 2.0 | Replaces deprecated `EncryptedSharedPreferences` |
| Android | `androidx.work:work-runtime-ktx` | Resumable background upload worker | Apache 2.0 | Subject to Android background execution limits |
| Android | `androidx.exifinterface:exifinterface` | Read/write/strip EXIF tags | Apache 2.0 | Clean |
| Android | `io.ktor:ktor-server-cio` (or `NanoHTTPD`) | Embedded LAN HTTP Range server for Cast/DLNA | Apache 2.0 (Ktor) / BSD-3 (NanoHTTPD) | Bind strictly to Wi-Fi IPv4 + token auth |
| Android | `libjpeg-turbo` (`jpegtran`) / `oxipng` (optional native) | Lossless JPEG Huffman & PNG optimization | BSD / IJG / MIT | Build NDK r27+ with 16 KB ELF alignment |
| Android | `Bitmap.CompressFormat.WEBP_LOSSLESS` | Lossless WebP compression (API 30+) | Android OS built-in | Zero APK bloat |

> **Golden Licensing Rule:** Keep the **`standard` flavor** free of GPL copyleft dependencies and proprietary/unlicensed Dolby/DTS codec blobs. Never illegally bundle Dolby/DTS libraries. Keep optional GPL/FFmpeg/LibVLC extensions isolated behind Gradle flavor flags and clearly documented.
