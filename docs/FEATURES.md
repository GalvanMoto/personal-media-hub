# Feature Status Tracker — Personal Media Hub

Allowed statuses:
- `Not Started`
- `In Progress`
- `Implemented`
- `Device Verified`
- `Blocked`

> **Zero Mock Data Policy:** All preview/mock layers (`lib/core/preview/`) and fake player widgets (`MiniPlayer`, `QueueBottomSheet`) were permanently removed in Phase 2 (Real Data & System Integration); the `MiniPlayer` there now is a real one. Every value displayed originates from real Android APIs, Drift SQLite, `MediaStore`, `StatFs`, `ConnectivityManager`, or `BuildConfig`. Features remain `Implemented` (never `Device Verified`) until validated directly on physical hardware (`OPPO CPH2651`, `8XPBAEZ5AQSSHAUC`).

---

## 0. Phase 1 & Phase 2 — Real Data, Permissions & Android System Integration

| Feature | Status | Notes |
| :--- | :--- | :--- |
| Android-only Flutter + modular Kotlin (`:native:device`, `:native:permissions`, `:native:notifications`, `:native:storage`) | Implemented | `minSdk 26`, `targetSdk 36`, AGP `9.3.1`, Kotlin `2.4.20`, no iOS |
| Match phone (default), Black, Dark grey, Light themes + Wallpaper, Indigo, Teal, Amber, Rose accents | Implemented | Persisted in Drift `app_settings`; wallpaper accent via `DeviceDiagnosticsHostApi.getSystemPalette()` (Android 12+) |
| Centralized Android `PermissionManager` (API 26–37, partial visual API 34+, contextual requests, revocation detection) | Implemented | Tracks `granted`, `denied`, `permanentlyDenied`, `limitedAccess`, `restricted`, `notRequested`, `notApplicable` |
| `PermissionsScreen` (grouped categories, rationale, Request, Open Settings, Refresh) | Implemented | Auto-refreshes on `AppLifecycleState.resumed` |
| Real `MediaStoreIndexer` (Videos, Audio, Images; 100-row batches, cancel, `GENERATION_MODIFIED` incremental) | Implemented | Never loads full library in RAM; preserves `content://` URIs |
| Drift SQLite v2 (`schemaVersion = 2`, `album_id`, new indexes, `MediaLibraryDao` transactions & tombstones) | Implemented | Unit-tested with in-memory SQLite |
| Real-time `MediaStoreObserver` (`ContentObserver`, 1500 ms debounce, zero polling) | Implemented | Triggers incremental reconcile on external changes |
| Native `ThumbnailCacheManager` (disk cache in `cacheDir/pmh_thumbnails` & `pmh_previews`) | Implemented | API 29+ `loadThumbnail`, API 28+ `ImageDecoder`, legacy fallbacks |
| Real Android `AppNotificationManager` (channels `pmh_media_scan`, `pmh_uploads`, `pmh_playback`) | Implemented | Real ongoing scan progress/complete/error gated on `POST_NOTIFICATIONS` |
| Live native Kotlin `DeviceDiagnosticsProvider` via Pigeon | Device Verified | Prior fields verified on **OPPO `CPH2651` / Android 17 (API 37) / ColorOS `V17.0.0`**; new battery/notification/network fields pending re-verify |
| ColorOS / OPPO / Realme Background Guidance screen | Implemented | Reads live `isOplusFamily`, `colorOsVersion`, battery opt & notification status |
| GitHub Actions Debug APK & Release Prep CI workflows | Implemented | Runs Pigeon (`device_diagnostics_api.dart` + `system_api.dart`), `build_runner`, analyze, test, arm64 APK |

## A. Home Dashboard

| Feature | Status | Notes |
| :--- | :--- | :--- |
| Live Library Sync card (scan / cancel / observer badge / last scan timestamp) | Implemented | Wired directly to `mediaSyncProvider` & `MediaStoreObserver` |
| Real Library counts & indexed sizes (Videos, Music, Photos, Folders, Favorites, Playlists) | Implemented | SQL aggregates via `MediaLibraryDao.watchStorageTotals()` |
| Recently Added horizontal carousel (real MediaStore thumbnails + Open With) | Implemented | Ordered by `date_added_ms DESC` |
| Live Network, Cloud (`BuildConfig`) & Casting status tiles | Implemented | Honest `Not configured` / `Unavailable` states |
| Real Device Storage (`StatFs`) vs Indexed Media Size separation | Implemented | Clearly distinguishes OS partition vs indexed media |
| Continue Watching / Recently Played | Not Started | Positions are saved and videos resume, but Home has no list of them |

## B. Video Library & Player

| Feature | Status | Notes |
| :--- | :--- | :--- |
| Real Video Library (MediaStore, grid/list, pagination, sort, search, folders, favorites) | Implemented | Multi-select Share & `MediaStore.createDeleteRequest` delete |
| In-app video player (Media3, `SurfaceView`, tracks, text subtitles, speed, fit/fill, resume) | Implemented | FFmpeg sound decoding for Dolby and DTS |
| Picture-in-picture, brightness/volume gestures, external subtitle files, subtitle and sound delay | Not Started | |
| LibVLC secondary playback engine | Not Started | Planned behind playback abstraction |

## C. Audio Library & Player

| Feature | Status | Notes |
| :--- | :--- | :--- |
| Real Audio Library (Songs, Albums, Artists, Genres, Playlists, Favorites) | Implemented | Real MediaStore tags & artwork; exact album/artist/genre filters; playlists can be filled, renamed, emptied and deleted; Share |
| Background music, queue, shuffle, repeat, mini player, lock-screen controls | Implemented | `MediaSessionService` |
| Equalizer, lyrics, crossfade, sleep timer, Android Auto | Not Started | |

## D. Photo Gallery & Manager

| Feature | Status | Notes |
| :--- | :--- | :--- |
| Real Photo Gallery (Timeline, Albums/Folders, Favorites, limited-access banner) | Implemented | Multi-select Share & `MediaStore.createDeleteRequest` delete |
| Photo editor (35 filters, adjustments, single colours, Auto, smart crops, straighten, blur, light leaks, frames, text, drawing, saves a full-size copy, opens the phone's own editor) | Implemented | `PhotoEditorScreen` + `PhotoEditor.kt`; checked on the OPPO Find X8 |
| Full-screen `PhotoViewerScreen` (downsampled native preview, zoom/pan, real `ExifInterface` sheet) | Implemented | Persists EXIF tags back to Drift `media_metadata` |
| Non-destructive editing (crop, rotate, lossless optimization) | Not Started | Planned for later phase |

## E. File Manager (Browse)

| Feature | Status | Notes |
| :--- | :--- | :--- |
| Real SAF Folder Picker, persisted URI grants, revoke, breadcrumbs, list | Implemented | No `MANAGE_EXTERNAL_STORAGE` requested |
| Real SAF Create Folder (root & nested), Rename, Copy, Move, Delete w/ confirm, Share, Open With | Implemented | Cleans up incomplete copy if stream write or move-source-delete fails |
| MediaStore folder Include / Exclude switches | Implemented | Persisted in `media_folders.is_excluded` |

## F. Search, Storage, Settings & Diagnostics

| Feature | Status | Notes |
| :--- | :--- | :--- |
| Debounced Global SQL Search (Videos, Audio, Photos, Folders, Playlists + recent queries) | Implemented | 220 ms debounce + generation cancellation token |
| Real Storage Breakdown (Device `StatFs`, Indexed SUM, SQLite DB, Thumb Cache, Temp Files) | Implemented | Independent Clear Thumbnail Cache & Clear Temp Files actions |
| Potential Duplicate Detection (`display_name` + `size_bytes`) | Implemented | Settings → Find duplicates; copies can be opened and deleted |
| Real Persisted Settings (zero dead controls) | Implemented | Theme, Accent Color, Default Tab, Animations, Haptics, Auto-scan, Thumb Quality, Scan Notifications |
| Device Diagnostics screen (full hardware/OS/runtime/HDR/codecs/audio outputs) | Implemented | Updated with battery opt, notifications, network/Wi-Fi, Oplus flag |

## G. Cloud, Casting & Sharing

| Feature | Status | Notes |
| :--- | :--- | :--- |
| Native Android Sharesheet (`ACTION_SEND` / `ACTION_SEND_MULTIPLE` with `content://` + `ClipData`) | Implemented | Used across Videos, Music, Photos, PhotoViewer, Browse |
| Native Open With (`ACTION_VIEW` + `FLAG_GRANT_READ_URI_PERMISSION`) | Implemented | Used across Home, Videos, Music, Photos, PhotoViewer, Browse, Search |
| Google Drive OAuth, browsing & resumable uploads | Not Started | Build checks real `BuildConfig.GOOGLE_OAUTH_CLIENT_ID`; shows honest missing-config message |
| YouTube OAuth & private-by-default uploads | Not Started | DB enforces `privacy_status = 'private'` default; no fake connected UI |
| YouTube video downloading | Blocked | Explicitly prohibited by YouTube API Terms |
| Google Cast / DLNA / External Display | Not Started | Honestly reported as `Unavailable` until SDK integration |
