# Changelog — Personal Media Hub

All notable changes are recorded here (Keep a Changelog format).

## [Unreleased]

### HDR photos (2026-12-27)
- Photos with an HDR gain map (Ultra HDR, which OPPO's camera calls ProXDR) glow brighter than normal white when opened full screen, as in the phone's own gallery. A button turns it off and on. Needs Android 14 and an HDR screen; other phones show the photo as before.
- The gallery and the editor's preview stay in normal brightness.
- Edited copies keep the glow, except where something was blurred, hidden or drawn over.

### Photo editor (2026-12-27)
- "Edit" in the photo viewer opens an editor with 35 filters in five groups (Vintage, Film, Color, Mood, Black & white), each with a strength, and sliders for light, contrast, color, warmth, tint, fade, dark corners and grain. Hold the photo to see the original; every step can be undone.
- "Auto" evens out light and colour from the photo's own histogram. It is a calculation, not AI.
- Smart crops suggest the best cut, a close-up and the usual shapes for posts and stories. They keep what stands out on a third of the picture and never cut a face. Faces are found on the phone by Android's own detector, which only sees upright faces from the front.
- The crop can also be dragged, kept to a shape, turned and mirrored.
- Adjust also has highlights, shadows, vibrance and sharpness. Colors changes the hue, strength and light of eight colours one at a time. Crop can straighten by up to 30 degrees.
- Effects: four light leaks, dust, a printed date (from the file's date) and white, black, instant and film frames.
- Blur softens everything except a circle or a line, which can be dragged and pinched. It starts on a face if one is found. It does not follow the outline of a person.
- Text and emoji can be dragged, pinched, turned, recoloured and restyled. Draw has a pen, a marker, an eraser and "Hide", which covers faces or number plates with large blocks.
- Steps that were undone can be redone.
- Saving makes a new full-size JPEG next to the original, which is never changed. When and with what camera it was taken is kept, where it was taken is not. Needs Android 10.
- The sparkle button opens the photo in the phone's own editor, where tools such as OPPO's AI Eraser are. Other apps cannot use those tools directly. An unsaved edit is saved as a copy first.

### Real shapes, speed and several devices (2026-12-27)
- Photos and Videos show every picture in its own shape instead of cropping it to a square. Rows always fill the width. Pinching works as before, in five sizes. Only very long pictures are still cropped a little.
- Pictures and videos stored on their side are now measured the way they are shown. The next scan reads all files once more for this.
- Faster: a scan saves files in batches of 250 instead of asking the database about each one, the next page of a gallery loads four screens ahead, pictures just outside the screen are prepared, and tiles that fly past in a fast scroll are not loaded.
- "Play on" in both players sends the sound to several devices at once: the phone, wired or USB headphones, and one Bluetooth device. Copies are kept in step with the main device by measuring what is heard; Bluetooth devices that report their delay wrongly can still be slightly off. Android gives apps one classic Bluetooth device at a time, so for two Bluetooth headphones the sheet opens Android's own audio sharing, which needs LE Audio.
- A zoomed photo can no longer be dragged off into black space, and swiping goes on to the last photo instead of ending where the gallery had loaded to.
- After a scan, a small picture of every photo and video is made in the background, so normal scrolling shows pictures instead of empty tiles. Very fast repeated flicks can still show grey tiles until the scroll slows down. Where they are is looked up for a whole page at once, before it is scrolled to.
- `tool/build_phone_apk.sh` builds and signs the release APK on this Mac; add `--install` to put it on a connected phone. It needs Flutter 3.50.4 in `~/development/flutter` and the Android SDK from Homebrew. Every build uses the Mac's own debug key, so it installs over the last one and keeps the library.
- GitHub also builds an unsigned release APK, which runs much faster than the debug one.

### Gallery (2026-12-27)
- Pinch anywhere in Photos or Videos to change the tile size, in five steps. The tiles follow the fingers, what is under them stays there, and the size is remembered for each screen.
- Photos and videos are square tiles from edge to edge, without rounded corners. Large video tiles show the name; the list view and "More" (hold a video) have the rest.
- Thumbnails suit the size they are shown at: small pictures for small tiles, sharp ones for large tiles.
- Photo viewer: tapping hides everything but the photo, including Android's bars. Pull down to go back, up quickly for details. Double-tap zooms smoothly, more detail loads while zoomed in, and swiping past the side of a zoomed photo goes on to the next.
- Video player: spread two fingers to fill the screen, pinch to see the whole picture.
- Home no longer says that the library is up to date. The card shows only when something needs doing. "Scan now" is in Settings, Scanning and folders.
- Smoother and lighter: only tiles on screen are built, at most four thumbnails are read at once and the newest first, photos beside the open one load ahead, full-size photos leave memory when swiped away, and the app asks for the display's highest refresh rate.
- Fixed: opening the app again over a permission prompt started a second copy, and the two locked each other out of the database, so the scan failed.

### Player (2026-12-27)
- Videos and music play inside the app instead of opening another one. "Open in another app" stays in both players.
- Sound the phone has no decoder for (Dolby Digital, Dolby Digital Plus, TrueHD, DTS) is decoded with FFmpeg. Picture and all other sound use the phone's own decoders.
- Video: double-tap a side to skip 10 seconds, timeline, sound and subtitle tracks, speed, fit or fill, rotate. It turns to suit the video, and pauses when the app leaves the screen.
- A video continues where it was left, with a button to start over. So does audio longer than 20 minutes. Finished files start from the beginning.
- Music: playing a song lines up the rest of its list. It carries on in the background with lock-screen and headset controls, a mini player above the navigation (swipe it away to stop), and a full player with shuffle, repeat, favorites and the queue.
- Files that cannot be played say why.
- The bottom bar and the narrow side bar show icons only. Screen readers still announce the names.

### Redesign for ColorOS 17 (2026-12-27)
- New look: floating frosted navigation, solid cards with a soft contour edge, rounder corners, large titles that shrink while scrolling, press feedback with a little rebound, the phone's own system font.
- "Match phone" is the new default theme: black at night, light by day, with the accent taken from the wallpaper (Android 12+).
- Responsive: bottom bar on phones, side rail from 720 dp, labelled sidebar from 1200 dp; grids and settings gain columns with width. `test/layout_test.dart` checks every page at five sizes and three text sizes.
- First run asks for videos, music and photos with one button, then scans. Refused access leads to Android settings.
- Albums, artists and genres open their exact songs (genres used to open an empty list). Playlists can be opened, filled, emptied, renamed and deleted.
- Hidden folders are now hidden everywhere: totals, recent files, music lists, favorites, playlists, search and duplicates.
- Android back leaves selection, then the open album or folder, then returns to Home.
- One delete confirmation instead of two on Android 11+; one is now asked on older versions. Every action reports its result.
- The photo viewer swipes between photos, zooms on double-tap and can delete. Duplicates can be compared and deleted.
- Removed from Home: the "Continue Watching" filler card, the connections list and the diagnostics button (the last two are in Settings). Removed the Language setting, which did nothing.

### Glass and motion, after the ColorOS 17 Photos app (2026-12-27)
- Tabs: slide a finger along the bar and the marker follows, stretches with speed and springs into place; the page opens on release. The bar gives under a touch and leans towards the finger, and icons fill in as the marker arrives. Works on the side navigation too.
- Search has its own round glass button beside the tabs on phones at least 400 dp wide. Narrower phones and side navigation keep it at the top of Home.
- Glass lets the colours behind it glow through, with light along the top edge.
- Content runs on beneath the title bar and softens gradually instead of stopping at a line.
- Every list stretches past its ends and springs back.
- Pages slide in over the previous one, which drifts aside and dims, and follow the finger during Android's back gesture. Tabs fade into each other. Thumbnails fade in.
- Android's back gesture now reaches the app while the finger moves (`MainActivity` is a `FlutterActivity`), not only once it lifts.
  On the ColorOS 17 test phone the page still moves only when the finger lifts: the system sends the app the start and end of the swipe but almost none of the movement between, even with both "Swipe animations (beta)" settings on. It animates whole screens itself, not pages inside an app.
- All of it stops when Animations is off in the app or in Android.

### Fixes from testing on the OPPO (2026-12-27)
- Videos and photos are listed by file name. OPPO's camera stores the title "Oplus_0" in its recordings, so most videos had the same name.
- A video whose default thumbnail is black now gets a later frame.
- "Pick songs" in an empty playlist, and the new "Add songs" in a playlist's menu, open the song list ready for picking and add straight to that playlist.
- Music allowed while the first scan was already running is no longer missed. A change during a scan now starts one more scan after it.
- Selected rows use a light tint of the accent. With some wallpapers they turned a dark red that looked like an error.

### Library scan fixes (2026-12-27)
- A batch that fails to save no longer marks the scan as complete; the next scan retries those files.
- Files hidden from incremental scans (e.g. after widening photo/video access) are detected and trigger one full rescan of that media type. Widening access in system settings now starts a scan on return when auto-scan is on.
- Cancelling a scan no longer leaves the app stuck on "scanning".
- Music scanning no longer requests folder columns that do not exist on Android 8–9.
- Repaired the Android build for Pigeon 31 (`@asyncCallback`, one shared `FlutterError` class).
- Added `test/media_sync_test.dart`, `AudioColumnsTest.kt`, and a CI step for Kotlin unit tests.

### Phase 2 — Production UI, Real Data & Android System Integration (2026-12-27)
- **Removed all mock/preview/placeholder code:** deleted `lib/core/preview/`, `media_repositories.dart`, `media_models.dart`, `mini_player.dart`, `queue_sheet.dart`, and dead Video/Audio/Casting settings subscreens.
- **Added 3 modular Kotlin libraries** (`:native:permissions`, `:native:notifications`, `:native:storage`) wired via new Pigeon contract `pigeons/system_api.dart` and 4 live `EventChannel` streams (`media_scan_events`, `media_change_events`, `permission_events`, `connectivity_events`).
- **Centralized `PermissionManager`** supporting API 26–37, granular media permissions, API 34+ `READ_MEDIA_VISUAL_USER_SELECTED` partial access, contextual requests, revocation detection, and automatic refresh on resume + `PermissionsScreen`.
- **Real `MediaStoreIndexer` + `MediaStoreObserver`:** batched 100-row cursor scans, cancellation, `GENERATION_MODIFIED` incremental cursors, 1500 ms debounced `ContentObserver` (no polling), real disk-cached thumbnails/downsampled previews (`ThumbnailCacheManager`), and `ExifInterface` reader (`ExifReader`).
- **Drift SQLite `schemaVersion = 2`:** added `media_metadata.album_id`, `idx_media_files_title`, `idx_media_files_size_bytes`, and `MediaLibraryDao` (transactional batch upserts, tombstone reconciliation, SQL aggregates, paginated queries, favorites, playlists, duplicate detection, search).
- **Real notifications (`AppNotificationManager`):** channels `pmh_media_scan`, `pmh_uploads`, `pmh_playback`; ongoing progress/complete/error/cancel notifications for MediaStore scans gated on `POST_NOTIFICATIONS`.
- **Rebuilt all screens on 100% real data:** `HomeScreen`, `VideosScreen`, `MusicScreen`, `PhotosScreen` + `PhotoViewerScreen` (real zoom/pan + EXIF persistence), `BrowseScreen` (SAF trees, create folder, copy, move, rename, delete, share, open with, MediaStore folder toggles), `GlobalSearchScreen` (220 ms debounced SQL search), `SettingsScreen` (live accent colors + persisted operational settings only), `StorageSettingsScreen` (separates StatFs, indexed SUM, SQLite DB, thumbnail cache, temp files), `DuplicatesScreen`, `CloudSettingsScreen` (`BuildConfig.GOOGLE_OAUTH_CLIENT_ID`), `ColorOsGuidanceScreen`, and expanded `DeviceDiagnosticsScreen`.
- **Updated CI workflows & tests:** added `pigeons/system_api.dart` codegen to GitHub Actions, expanded `test/foundation_database_test.dart`, `test/theme_and_widgets_test.dart`, and replaced `test/phase2_ui_test.dart` with zero-mock-data test suites.

### Phase 2 (Initial UI Shell) — Premium UI/UX Application Shell (2026-12-27)
- Upgraded design system to **AMOLED Black (default)**, **Dark Charcoal**, and **Light** themes with complete ink/surface/semantic palette extensions (`AppSurfacePalette`), reduced-motion helper (`AppMotion.effective`), and 48dp touch targets.
- Added full reusable component library (`MediaHubLogo`, `ArtworkSurface`, `PreviewModeBanner`, `AppBottomNavigation`, `AppHeader`, `MediaCard`, `VideoCard`, `AlbumCard`, `ArtistCard`, `SongTile`, `FolderTile`, `SearchField`, `AppFilterChip`, `SortBottomSheet`, `MediaActionSheet`, `SelectionToolbar`, `MiniPlayer`, `StorageIndicator`, `ConnectionStatusTile`, `LoadingSkeleton`).
- Built clean repository contracts (`MediaRepository`, `VideoRepository`, `AudioRepository`, `PhotoRepository`, `PlaylistRepository`, `PlaybackRepository`, `CloudAccountRepository`) with honest empty production defaults and strictly isolated `lib/core/preview/` layout fixtures (never mixed with real media, never fakes Google/YouTube connections or storage telemetry).
- Rebuilt app shell around 5 primary destinations (`Home`, `Videos`, `Music`, `Photos`, `Browse`) with Settings pushed from Home header, preserved tab scroll states (`PageStorageKey`), Android `PopScope` back-to-Home navigation, responsive `NavigationRail` on wide screens, and shared persistent `MiniPlayer` + `QueueBottomSheet` (UI-only session state).
- Implemented complete screens: `HomeScreen`, `VideosScreen` (grid/list, sort, filter sheet, multi-select), `MusicScreen` (overview/songs/albums/artists/genres/playlists/favorites), `PhotosScreen` + `PhotoViewerScreen` (Hero + `InteractiveViewer` zoom/pan + info sheet), `BrowseScreen` (roots, breadcrumbs, sort, honest Phase 4 mutation badges), `GlobalSearchScreen` (categories + persisted recent searches), and full Settings Hub (`General`, `Video`, `Audio`, `Library`, `Cloud`, `Casting`, `Storage`, `Device Diagnostics`, `About`).
- Extended `AppPreferences` & `DriftSettingsRepository` to persist real preferences (theme, default tab, animations, preview toggle, video/audio/library/casting defaults, recent searches) inside existing `app_settings` table (`schemaVersion = 1` unchanged).
- Added comprehensive Phase 2 widget & repository tests (`test/phase2_ui_test.dart`, expanded `test/foundation_database_test.dart` and `test/theme_and_widgets_test.dart`).

### Phase 1 — Architecture, Environment & Project Foundation (2026-12-27)
- Audited repo, git config, `gh` auth (`GalvanMoto`), and local macOS environment (~4.6 GiB free disk; Flutter not installed locally; Android-only remote CI workflow selected).
- Created Android-only Flutter project (`pubspec.yaml`, `analysis_options.yaml`, `.gitignore`, `lib/{app,core,features,shared}`, `pigeons/device_diagnostics_api.dart`).
- Created modular Android Gradle setup (`android/app` + `:native:device` library module implementing real `DeviceDiagnosticsProvider.kt` + architectural contracts in `android/native/{media,storage,casting,background,sharing}`).
- Built initial dark-first & AMOLED black design system, GoRouter 18 responsive shell, and real persistent theme switch + native Device Diagnostics screens (zero dummy players or fake actions).
- Implemented Drift SQLite foundation (`schemaVersion = 1`, 11 UUID-based entities, WAL, FK, indexes, `FoundationDao`, unit tests).
- Configured GitHub Actions workflows: `android-debug.yml` (arm64-v8a debug APK + Pigeon + `build_runner` + analyze + test + 16 KB ELF check) and `android-release-prep.yml` (manual secret-checked dry-run).
- Delivered/updated complete documentation suite: `ARCHITECTURE.md`, `DEVICE_COMPATIBILITY.md`, `CODEC_COMPATIBILITY.md`, `DATABASE_SCHEMA.md`, `DEVELOPMENT_PLAN.md`, `CI_CD.md`, `PERMISSIONS.md`, `GOOGLE_INTEGRATIONS.md`, `FEATURES.md`, `README.md`.
