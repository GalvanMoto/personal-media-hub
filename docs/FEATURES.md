# Feature Status Tracker — Personal Media Hub

Allowed statuses (per master spec):
- `Not Started`
- `In Progress`
- `Implemented`
- `Device Verified`
- `Limited by Device`
- `Blocked by Licensing/API`

> **Status Note (Phase 1 Complete — awaiting physical device install):** Foundation items implemented in code are marked `Implemented` (never `Device Verified` until tested on your physical Realme/OPPO phone). Media player, gallery, cloud, and casting modules remain `Not Started` intentionally.

---

## 0. Phase 1 & Phase 2 — Foundation & Application Shell

| Feature | Status | Target Phase | Notes |
| :--- | :--- | :--- | :--- |
| Android-only Flutter project + modular `android/native/` layout | Implemented | P1 | `pubspec.yaml`, `minSdk 26`, `targetSdk 36`, no iOS |
| AMOLED Black (default), Dark Charcoal & Light theme system | Implemented | P2 | Fully token-driven across all widgets; persisted in Drift |
| 19+ reusable design system components (`MiniPlayer`, `VideoCard`, etc.) | Implemented | P2 | Reduced-motion & 48dp touch-target aware |
| 5-tab responsive navigation shell (`Home`/`Videos`/`Music`/`Photos`/`Browse`) | Implemented | P2 | GoRouter 18 stateful shell, `PopScope` back-to-Home, `PageStorageKey` |
| Home Dashboard (real `StatFs` storage + real unlinked service status) | Implemented | P2 | Empty by default; isolated **UI Preview Data** toggle |
| Video Library UI (grid/list, sort, filter sheet, multi-select) | Implemented | P2 | Preview data only; MediaStore + Media3 arrive in P3 |
| Music Library UI + persistent `MiniPlayer` + `QueueBottomSheet` | Implemented | P2 | UI-only session state; `MediaLibraryService` arrives in P3 |
| Photos Gallery UI + Hero `PhotoViewerScreen` (`InteractiveViewer`) | Implemented | P2 | Preview data only; EXIF + lossless optimizer arrive in P4 |
| Browse File Manager UI (roots, breadcrumbs, sort, action sheets) | Implemented | P2 | Mutations honestly marked Phase 4 (no fake FS writes) |
| Global Search UI (categories, suggestions, persisted recent searches) | Implemented | P2 | Wired to empty/preview repos; FTS5 indexing arrives in P3 |
| Settings Hub (8 sections + real SQLite persistence + temp cache clear) | Implemented | P2 | Includes live Device Diagnostics & open-source licenses |
| Repository contracts + isolated preview layer (`lib/core/preview/`) | Implemented | P2 | Strictly separated from production empty/Drift repos |
| Drift SQLite foundation (11 UUID entities, WAL, FK, migrations) | Implemented | P1 | Unchanged `schemaVersion = 1`; expanded preferences & tests |
| Live native Kotlin `DeviceDiagnosticsProvider` via Pigeon | Device Verified | P1 | Verified on **OPPO `CPH2651` / Android 17 (API 37) / ColorOS `V17.0.0`** |
| GitHub Actions Debug APK & Release Prep CI workflows | Implemented | P1 | `arm64-v8a` split + Pigeon + build_runner + analyze + test + 16 KB ELF check |
| Physical Realme/OPPO device validation (Phase 2 UI Shell) | Device Verified | P2 | Verified on **OPPO `CPH2651`** (`8XPBAEZ5AQSSHAUC`): AMOLED/Charcoal/Light, 5 tabs, Preview, Diagnostics |

## A. Home Dashboard

| Feature | Status | Target Phase | Notes |
| :--- | :--- | :--- | :--- |
| Continue Watching | Not Started | P3 | Backed by `playback_state` |
| Recently Played | Not Started | P3 | Backed by `playback_history` |
| Recently Added | Not Started | P3 | MediaStore incremental scan |
| Video / Music / Photos Quick Hubs | Not Started | P2–P3 | |
| Favorites & Playlists sections | Not Started | P3 | |
| Downloads / Offline Media section | Not Started | P3 | Queries `Download`/app offline folders |
| Connected Devices / Recent Cast | Not Started | P6 | Backed by `cast_devices` |
| Cloud Media summary (Drive/YouTube) | Not Started | P5 | Shows only when connected |
| Quick Actions & Quick Folder access | Not Started | P2–P4 | |
| Global media search (FTS5) | Not Started | P3 | Instant indexed search |
| Storage usage breakdown | Not Started | P4 | Via `StorageStatsManager` / MediaStore sums |
| Customizable dashboard layout | Not Started | P2 | Persisted in `app_settings` |

## B. Video Player

| Feature | Status | Target Phase | Notes |
| :--- | :--- | :--- | :--- |
| Native `SurfaceView` player (Media3) | Not Started | P3 | Required for zero-copy HDR |
| Play / Pause / Seek / Custom seek intervals | Not Started | P3 | |
| Double-tap seek & gesture seek/volume/brightness | Not Started | P3 | |
| Playback speed (0.25× – 4×) | Not Started | P3 | Pitch-preserving where audio track allows |
| Frame stepping | Not Started | P3 | Forward precise; backward limited by GOP/engine |
| Resume position / Auto-play next / Loop | Not Started | P3 | |
| A-B Repeat & Sleep timer | Not Started | P3 | |
| Lock controls / Zoom & fit / Portrait & landscape / Fullscreen | Not Started | P3 | |
| Picture-in-Picture (PiP) | Not Started | P7 | API 26+; auto-enter API 31+ |
| Multi-audio tracks & audio delay | Not Started | P3 | |
| Subtitle picker & external SRT/ASS/SSA/WebVTT | Not Started | P3 | Complex ASS fidelity requires `libass` (`extended` flavor) |
| Subtitle delay / font / size / color / position | Not Started | P3 | Plain text cues configurable; ASS overrides respect script |
| Hardware / Software decoder toggle | Not Started | P3 | Runtime `MediaCodec` + optional LibVLC/FFmpeg fallback |
| Live playback diagnostics overlay | Not Started | P3 | Codec, FPS, drops, HDR mode, audio path |
| HDR10 / HDR10+ / HLG / Dolby Vision | Not Started | P7 | Hardware & display capability dependent |
| AC3 / E-AC3 / Atmos / DTS / TrueHD passthrough | Not Started | P7 | Requires HDMI/eARC AVR sink; SW decode has patent/GPL constraints |
| LibVLC / optional FFmpeg secondary engine | Not Started | P3/P7 | `extended` flavor |

## C. Audio Player

| Feature | Status | Target Phase | Notes |
| :--- | :--- | :--- | :--- |
| Library (Albums, Artists, Genres, Folders) | Not Started | P3 | Paginated Drift queries |
| Queue management, Playlists, Favorites, History | Not Started | P3 | |
| Shuffle, Repeat, Sleep timer | Not Started | P3 | |
| Gapless playback | Not Started | P3 | Native Media3 timeline |
| Crossfade | Not Started | P3 | Dual-player ramp coordinator (experimental toggle) |
| Equalizer, Bass boost, Virtualizer | Not Started | P7 | Runtime OEM support check required |
| Background playback, Notification, Lock screen | Not Started | P3 | `MediaLibraryService` |
| Bluetooth headset & headphone unplug handling | Not Started | P3 | `ACTION_AUDIO_BECOMING_NOISY` |
| FLAC & lossless audio formats | Not Started | P3 | |
| Embedded artwork & Lyrics (LRC / embedded) | Not Started | P3 | |
| Audio metadata editing | Not Started | P3 | Uses SAF/MediaStore write requests on API 30+ |
| Android Auto audio browsing | Not Started | P7 | Audio-only; requires Dev Mode for sideloaded testing |

## D. Image & Photo Manager

| Feature | Status | Target Phase | Notes |
| :--- | :--- | :--- | :--- |
| Grid & list layouts, Albums, Folders, Favorites, Search | Not Started | P4 | |
| Zoom & pan viewer, Slideshow | Not Started | P4 | |
| Image metadata & EXIF inspection | Not Started | P4 | Optional GPS redaction on share |
| Rotation, Crop, Basic editing | Not Started | P4 | Non-destructive (never silently overwrite) |
| Duplicate detection (exact & near perceptual) | Not Started | P4 | Lazy background hashing |
| Multi-select, Bulk ops, Sharing | Not Started | P4 | |
| JPEG, PNG, WebP, GIF support | Not Started | P4 | |
| HEIC/HEIF, AVIF, RAW support | Not Started | P4 | Device/OS decoder dependent (AVIF native API 31+) |
| Lossless optimization (PNG, WebP, JPEG Huffman, metadata strip) | Not Started | P4 | Before/after preview + savings + restore original |

## E. Google Drive Integration

| Feature | Status | Target Phase | Notes |
| :--- | :--- | :--- | :--- |
| OAuth 2.0 Connect / Disconnect | Not Started | P5 | Keystore + Tink DataStore; minimum `drive.file` scope |
| Browse folders (app-created / Picker-selected) | Not Started | P5 | Full-Drive scan needs restricted scope (not enabled by default) |
| Upload / Download images, Create folder, Rename, Delete w/ confirm | Not Started | P5 | Optimize → compare → upload workflow |
| Search files & Storage quota display | Not Started | P5 | |
| Multi-file resumable upload queue, retry, background | Not Started | P5 | WorkManager + `sessionUri` persistence |

## F. YouTube Integration

| Feature | Status | Target Phase | Notes |
| :--- | :--- | :--- | :--- |
| Connect / Disconnect YouTube account | Not Started | P5 | OAuth 2.0 (`youtube.upload` + optional manage scope) |
| Upload single / multiple local videos (resumable) | Not Started | P5 | Dedicated June 2026 bucket: 100 `videos.insert`/day |
| **Private-by-default privacy guard** | Not Started | P5 | Enforced in Dart model, UI, and Kotlin payload |
| Title, Description, Tags, Thumbnail, Playlist | Not Started | P5 | |
| Queue, progress, retry, upload history, status | Not Started | P5 | |
| Open in YouTube, edit metadata, explicit privacy change confirm | Not Started | P5 | Confirm dialog before `private` → `unlisted`/`public` |
| YouTube video downloading | Blocked by Licensing/API | — | Explicitly prohibited by YouTube API policies |

## G. Screen Casting & Device Connectivity

| Feature | Status | Target Phase | Notes |
| :--- | :--- | :--- | :--- |
| Google Cast discovery, connect, playback/volume/queue | Not Started | P6 | Requires embedded LAN HTTP Range server |
| DLNA / UPnP (`jUPnP 4.x`) discovery & cast | Not Started | P6 | Cast video/audio/images to compatible TVs |
| Receiver codec compatibility pre-check | Not Started | P6 | Honest notice for MKV/DTS/ASS on Default Receiver |
| Full phone screen mirroring | Not Started | P6 | Delegates to official `Settings.ACTION_CAST_SETTINGS` |
| Wired external display (USB-C / HDMI Alt Mode) | Not Started | P6 | `DisplayManager` + `Presentation`; DRM/HDCP applies |

## H. Android Sharing System

| Feature | Status | Target Phase | Notes |
| :--- | :--- | :--- | :--- |
| Native Sharesheet (`ACTION_SEND` / `ACTION_SEND_MULTIPLE`) | Not Started | P6 | WhatsApp, Telegram, Gmail, Bluetooth, Quick Share, etc. |
| `content://` URIs + MIME preservation + temp permissions | Not Started | P6 | Never exposes raw filesystem paths |
| Copy / Save / Open with / Share link (cloud items) | Not Started | P6 | |

## I. File Manager

| Feature | Status | Target Phase | Notes |
| :--- | :--- | :--- | :--- |
| Browse internal storage, SD card, SAF directories | Not Started | P4 | No broad `MANAGE_EXTERNAL_STORAGE` by default |
| Create folder, Rename, Move, Copy, Delete w/ confirm | Not Started | P4 | |
| Multi-select, Info sheet, Sort/filter, Search | Not Started | P4 | |

## J. Additional Features

| Feature | Status | Target Phase | Notes |
| :--- | :--- | :--- | :--- |
| Dark mode & AMOLED black theme + custom accents | Not Started | P2 | |
| Desktop mode / external display / floating window | Not Started | P7 | Freeform depends on Android OEM/user setting |
| Home screen Now Playing widget | Not Started | P7 | Glance / AppWidgetProvider |
| Backup/restore app settings (excludes OAuth tokens) | Not Started | P7 | JSON export via SAF |
| Playlist import/export (M3U/M3U8) | Not Started | P3 | |
| External keyboard shortcuts & Accessibility (TalkBack) | Not Started | P7 | |
