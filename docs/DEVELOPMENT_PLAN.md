# Development Plan & Roadmap — Personal Media Hub

> **Rule:** Never build everything in one step. Each phase produces a working, verifiable build tested on a physical Android device (once connected) before advancing.

---

## Pre-Phase Gate (Environment Resolution — Action Required Before Phase 2 Code)

Current MacBook disk has **4.4 GiB free**. Before writing/building the Flutter project:
1. **Choose build strategy:**
   - **Recommended:** Private/personal GitHub repository + GitHub Actions `ubuntu-latest` CI workflow building `arm64-v8a` APKs → `gh run download` → `adb install -r`.
   - **Alternative A:** Attach an external SSD (≥ 30 GB free) and place Flutter/Android SDK/Gradle caches there.
   - **Alternative B:** Manually free ≥ 20–25 GB locally and point `ANDROID_HOME=/opt/homebrew/share/android-commandlinetools`.
2. **Confirm initial flavor:** Start with `standard` (Media3 + `dav1d`, Apache-2.0/BSD clean) and add `extended` (LibVLC / `libass` / optional FFmpeg audio) in Phase 3/7.
3. **Prepare physical Android test phone:** Enable Developer Options + USB Debugging (or Wireless Debugging) so Phase 2+ builds install directly on hardware.

---

## Phase Overview

```mermaid
flowchart LR
    P1["Phase 1\nResearch &\nArchitecture"] --> P2["Phase 2\nDesign System\n& App Shell"]
    P2 --> P3["Phase 3\nCore Media\nPlayer"]
    P3 --> P4["Phase 4\nImage Manager\n& File Manager"]
    P4 --> P5["Phase 5\nGoogle Drive\n& YouTube"]
    P5 --> P6["Phase 6\nCasting &\nSharing"]
    P6 --> P7["Phase 7\nAdvanced Audio,\nHDR, PiP, Auto"]
    P7 --> P8["Phase 8\nPhysical Device\nValidation"]
```

---

## Phase-by-Phase Execution Plan

### Phase 1 — Architecture, Environment & Project Foundation *(IMPLEMENTED — Pending Physical Device Check)*
- [x] Audit macOS host, disk space (~4.6 GiB free), SDKs, caches, Java, `adb`, `gh` auth, connected devices.
- [x] Establish Android-only Flutter project (`minSdk 26`, `targetSdk 36`, Riverpod 3, GoRouter 18, Drift 2.35 + `drift_flutter`, Freezed 4, Dio, Pigeon, UUID, Logger).
- [x] Create modular `android/native/{device,media,storage,casting,background,sharing}` structure with implemented `:native:device` (`DeviceDiagnosticsProvider.kt`) + contracts for remaining modules.
- [x] Build initial dark-first + true AMOLED black design system, responsive `NavigationBar`/`NavigationRail` shell, and real persistent theme + Device Diagnostics screens (zero dummy buttons/players).
- [x] Define & implement Drift SQLite `schemaVersion = 1` (11 UUID entities, WAL, FK, indexes, transaction DAO) + unit tests.
- [x] Configure GitHub Actions CI workflows (`android-debug.yml` + `android-release-prep.yml` with zero committed signing keys).
- [x] Deliver all 10 required docs (`ARCHITECTURE.md`, `DEVICE_COMPATIBILITY.md`, `CODEC_COMPATIBILITY.md`, `DATABASE_SCHEMA.md`, `DEVELOPMENT_PLAN.md`, `CI_CD.md`, `PERMISSIONS.md`, `GOOGLE_INTEGRATIONS.md`, `FEATURES.md`, `README.md`).

### Phase 2 — Premium UI/UX and Complete Application Shell *(IMPLEMENTED — Pending CI & Physical Device Review)*
- [x] Expanded theme system: **AMOLED Black (default)**, **Dark Charcoal**, and **Light** themes with complete `AppSurfacePalette` ink/semantic tokens and reduced-motion helper (`AppMotion.effective`).
- [x] Created 19+ reusable components (`MediaHubLogo`, `ArtworkSurface`, `PreviewModeBanner`, `AppBottomNavigation`, `AppHeader`, `MediaCard`, `VideoCard`, `AlbumCard`, `ArtistCard`, `SongTile`, `FolderTile`, `SearchField`, `AppFilterChip`, `SortBottomSheet`, `MediaActionSheet`, `SelectionToolbar`, `MiniPlayer`, `StorageIndicator`, `ConnectionStatusTile`, `LoadingSkeleton`).
- [x] Built 5-destination responsive shell (`Home`, `Videos`, `Music`, `Photos`, `Browse`) with Settings pushed from Home, preserved scroll states, Android `PopScope` back-to-Home, and shared persistent `MiniPlayer` + `QueueBottomSheet`.
- [x] Implemented `HomeScreen`, `VideosScreen`, `MusicScreen`, `PhotosScreen` + `PhotoViewerScreen`, `BrowseScreen`, `GlobalSearchScreen`, and complete Settings Hub (8 sections + real temp cache clear + open-source licenses + live Device Diagnostics).
- [x] Built repository interfaces (`MediaRepository`, `VideoRepository`, `AudioRepository`, `PhotoRepository`, `PlaylistRepository`, `PlaybackRepository`, `CloudAccountRepository`) with honest empty defaults and strictly isolated `lib/core/preview/` layout fixtures (zero fake cloud connections or storage stats).
- [x] Persisted real preferences & recent searches inside Drift `app_settings` (`schemaVersion = 1` unchanged).
- [x] Added widget & repository unit tests (`test/phase2_ui_test.dart`, updated `test/foundation_database_test.dart` and `test/theme_and_widgets_test.dart`).

### Phase 3 — Core Media Player & Library Indexing
**Deliverables:**
- Kotlin `MediaStore` incremental scanner (`GENERATION_MODIFIED` on API 30+, `DATE_MODIFIED` fallback) + SAF folder grants + disk LRU thumbnail cache + FTS5 sync.
- Video Library (folders, Continue Watching, Recently Added, Favorites, sort/filter, paginated grids).
- Full-screen native **`SurfaceView`** video player (Media3 `ExoPlayer` primary) + custom Flutter/native overlay controls:
  - Play/pause, seek/double-tap, gestures (brightness, volume, seek), speed 0.25×–4×, loop, A-B repeat, sleep timer, lock controls, zoom/fit, rotation, resume position, auto-play next, frame stepping.
  - Subtitle picker + external SRT/ASS/SSA/WebVTT loader + delay/font/size/color/position styling + multi-audio track picker + audio delay + decoder toggle (HW/SW) + live playback diagnostics overlay.
- Music Library (albums, artists, genres, folders, favorites, playlists CRUD + reorder + M3U import/export) + `MediaLibraryService` background audio playback, gapless, crossfade toggle, lock-screen & Bluetooth controls, headphone unplug pause, lyrics viewer, embedded art & audio tag editing (SAF/MediaStore safe), mini-player & Now Playing screen.
- Optional `extended` flavor evaluation (LibVLC fallback + `libass-android` ASS/SSA upgrade).
**Exit Criteria:** Real videos (MP4/MKV/WebM/HDR where device supports) and lossless FLAC/MP3/AAC audio play smoothly on physical device, resume accurately, survive rotation/backgrounding/Bluetooth events.

### Phase 4 — Image Manager, Optimizer & File Manager
**Deliverables:**
- Gallery grid/list, albums, folders, favorites, search, EXIF reader, zoom/pan viewer, slideshow, multi-select bulk actions.
- Basic editing (crop, rotate — lossless JPEG where applicable, never overwrites originals).
- Lossless image optimization pipeline:
  - `WEBP_LOSSLESS` (API 30+), lossless PNG optimizer (`oxipng`/native), lossless JPEG Huffman/EXIF strip (`jpegtran`).
  - Before/after comparison preview, original vs optimized byte savings, format/quality honesty notice for lossy inputs, restore-original support.
- Duplicate detection (lazy exact hash + perceptual dHash groups).
- Built-in File Manager (internal storage, SD card where available, user-selected SAF directories): browse, create folder, rename, move, copy, delete (confirmation!), info sheet, sort/filter/search.
**Exit Criteria:** Optimize real camera photos without overwriting originals, inspect exact savings/EXIF, detect duplicates, complete SAF/MediaStore file ops cleanly on physical device.

### Phase 5 — Google Integrations (Drive & YouTube)
**Deliverables:**
- Android Keystore + Jetpack DataStore + Google Tink encrypted credential store (zero `EncryptedSharedPreferences`).
- Google OAuth 2.0 flow (per-module incremental scopes: Drive `drive.file`, YouTube `youtube.upload` + optional management scopes). Clear account connect/disconnect & token revocation.
- Persistent WorkManager resumable upload queue (persists `sessionUri`, exponential backoff, Wi-Fi-only option, retry failed, cancel, progress notifications, background execution limits handled honestly).
- **Google Drive module:** browse app/picker-authorized folders, upload images (integrated optimize → preview → upload flow), download images, create folders, rename, delete w/ confirmation, search, multi-file queue, storage quota display.
- **YouTube module:** single/multi video upload, title/description/tags/thumbnail/playlist, **strictly enforced `private` default privacy** (model + UI + Kotlin guard), explicit confirmation dialog before changing to `unlisted`/`public`, upload history, status check, open in YouTube app, edit metadata.
**Exit Criteria:** End-to-end resumable upload of a real image to Drive (optimized) and a real test video to YouTube as **PRIVATE**, verifying interrupted-network recovery and clean disconnect.

### Phase 6 — Casting, Sharing & Connectivity
**Deliverables:**
- Embedded Kotlin LAN HTTP `Range` server (Wi-Fi IPv4 bound, ephemeral port, CSPRNG token auth, scoped RFC 1918 cleartext config, auto-shutdown).
- Google Cast (`media3-cast` + Default Media Receiver) discovery, connect/disconnect, cast video/audio/images, remote transport/volume/queue, compatibility pre-check warnings.
- DLNA / UPnP (`jUPnP 4.x`) Android service, `WifiManager.MulticastLock`, SSDP discovery, `AVTransport` + `RenderingControl`.
- System screen mirroring launcher (`Settings.ACTION_CAST_SETTINGS`) + wired external display (`DisplayManager` / `Presentation`) handling.
- Universal Android Sharesheet (`ACTION_SEND` / `ACTION_SEND_MULTIPLE`) with `content://` URIs, preserved filenames/MIME types, temporary read permissions, Copy / Save / Open With.
**Exit Criteria:** Verify Sharesheet with WhatsApp/Telegram/Gmail/Quick Share on device; verify Cast and/or DLNA on available TV/receiver (document untested receiver hardware honestly if unavailable).

### Phase 7 — Advanced Capabilities & Optimization
**Deliverables:**
- Full runtime HDR/Dolby/DTS capability inspector UI (display HDR caps, `MediaCodecList` decoders, `AudioTrack.isDirectPlaybackSupported`).
- Audio passthrough toggle (HDMI/eARC sinks) & AudioFX (`Equalizer`, `BassBoost`, `Virtualizer`) with graceful hardware-unsupported fallback.
- Android Picture-in-Picture (`PictureInPictureParams`, auto-enter on API 31+, playback RemoteActions).
- Android Auto (`MediaLibraryService` audio tree + `automotive_app_desc.xml`, tested via Developer Mode "Unknown sources").
- Floating window / split-screen / desktop-mode / external keyboard shortcuts & accessibility (TalkBack, content descriptions, contrast, large font scaling).
- Home screen widget (Now Playing) + settings backup/restore (JSON, excluding OAuth tokens!) + AMOLED/custom themes.
**Exit Criteria:** Profile memory/jank/battery with Android Studio profiler/Perfetto/`adb shell dumpsys meminfo` & `gfxinfo`, verify zero leaks on long playback sessions.

### Phase 8 — Final Physical Device Validation & Release Hardening
**Deliverables:**
- Full matrix testing on physical Android phone: storage permissions (granted/partial/denied/revoked mid-session), codec playback suite, network drop/resume on Drive/YouTube uploads, airplane-mode offline UX, low-memory kill recovery, battery drain during 1 hr local 1080p/4K & background FLAC playback.
- R8/ProGuard shrinking check, APK size breakdown per ABI, ELF 16 KB page-size verification script (`readelf -l` across every `.so` in the APK).
- Update `FEATURES.md`, `KNOWN_LIMITATIONS.md`, `CHANGELOG.md`, and `ANDROID_DEVICE_COMPATIBILITY.md` with exact device model, Android version, and test results.

---

## Key Technical Risks & Mitigations

| Risk | Severity | Mitigation |
| :--- | :--- | :--- |
| MacBook SSD has only **4.4 GiB free** | **Critical** | Use GitHub Actions cloud APK builds + `gh run download` + `adb install`; zero local SDK/NDK bloat |
| `SurfaceTexture` breaks HDR10/DV & raises power draw | **High** | Use native `SurfaceView` via dedicated Activity or Hybrid Composition `PlatformView` |
| Proprietary codec licensing (Dolby/DTS/HEVC) & GPL copyleft (`nextlib`) | **High** | Default `standard` flavor stays Apache-2.0/BSD clean; isolate optional LibVLC/GPL extensions in `extended` flavor; never bundle proprietary Dolby SDK blobs |
| Older prebuilt `.so` binaries failing Android 15/16 **16 KB page size** check | **High** | Automated CI check inspecting `PT_LOAD` alignment (`0x4000`) on all packaged `.so` libraries |
| OAuth refresh token 7-day expiry in Google Cloud "Testing" mode | **Medium** | Document in `GOOGLE_INTEGRATIONS.md` + graceful re-auth UX; keep Drive scope strictly `drive.file` |
| Chromecast rejects `.local` mDNS, MKV, DTS, embedded ASS | **Medium** | Bind HTTP server to IPv4 LAN address; pre-check receiver capabilities & surface honest compatibility notice |
| Android OEM aggressive background killing during uploads/audio | **Medium** | Proper `foregroundServiceType` (`mediaPlayback`, `dataSync`) + resumable WorkManager persistence + OEM battery-optimization guidance link |
| Scoped Storage & `READ_MEDIA_VISUAL_USER_SELECTED` partial access (API 34+) | **Medium** | Support partial selection cleanly + re-selection button + SAF directory grants |
| `AudioFX` / Dolby Atmos / DTS passthrough unavailable on speaker/BT | **Low–Med** | Gate every UI toggle behind real runtime capability queries |
