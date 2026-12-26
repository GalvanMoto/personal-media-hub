# Personal Media Hub

Android-only personal media hub built with **Flutter (Dart)** and **native Android (Kotlin)** for local video/audio/photo playback, lossless image optimization, Google Drive image backup, private-by-default YouTube uploads, casting (Google Cast & DLNA/UPnP), Android Sharesheet sharing, and built-in file management.

> **Current Stage:** Phase 2 — Premium UI/UX & Complete Application Shell (Complete — pending CI APK verification & physical phone review; Media3 playback engine NOT started yet).
> **Target Device:** Realme / OPPO Android smartphone (ColorOS / realme UI — exact model & Android version TBD).
> **Android Target:** `minSdk 26` (Android 8.0) · `targetSdk 36` / `compileSdk 36` (Android 16) · **Android ONLY (no iOS, no emulator required).**

---

## Documentation Index (10 Core Deliverables + Companion Guides)

| Document | Purpose |
| :--- | :--- |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | Flutter + Kotlin modular architecture, Riverpod/GoRouter/Drift/Pigeon, Media3-first + LibVLC abstraction, casting, dependencies & licenses |
| [docs/DEVICE_COMPATIBILITY.md](docs/DEVICE_COMPATIBILITY.md) | Realme/OPPO ColorOS behavior, Android API 26–36 matrix, Device Diagnostics module, physical device validation log |
| [docs/CODEC_COMPATIBILITY.md](docs/CODEC_COMPATIBILITY.md) | Containers, codecs, subtitles, HDR10/HDR10+/HLG/Dolby Vision, Atmos/DTS passthrough, engine licensing & maintenance |
| [docs/DATABASE_SCHEMA.md](docs/DATABASE_SCHEMA.md) | Drift/SQLite schema (11 UUID-based entities, WAL mode, indexes, migrations, transactions, local-first security) |
| [docs/DEVELOPMENT_PLAN.md](docs/DEVELOPMENT_PLAN.md) | 8-phase roadmap, exit criteria, technical risks & mitigations |
| [docs/CI_CD.md](docs/CI_CD.md) | GitHub Actions Debug & Release-prep workflows, caching, secrets, and full ADB / wireless debugging commands |
| [docs/PERMISSIONS.md](docs/PERMISSIONS.md) | Least-privilege API 26–36 permissions matrix, SAF vs MediaStore, ColorOS guidance |
| [docs/GOOGLE_INTEGRATIONS.md](docs/GOOGLE_INTEGRATIONS.md) | OAuth 2.0 (Keystore + Tink DataStore), Drive `drive.file` resumable upload, YouTube private-by-default & June 2026 quota buckets |
| [docs/FEATURES.md](docs/FEATURES.md) | Master feature tracker using honest statuses |
| [docs/API_CONFIGURATION.md](docs/API_CONFIGURATION.md) | Google Cloud Console setup, SHA-1 signing, CI secrets, network security config |
| [docs/KNOWN_LIMITATIONS.md](docs/KNOWN_LIMITATIONS.md) | Hardware, ColorOS, HDR/Dolby, licensing, mirroring, and API constraints |
| [docs/CHANGELOG.md](docs/CHANGELOG.md) | Versioned history |

---

## Project Layout

```text
├── docs/                          # Architecture, compatibility, schema, CI/CD, and planning docs
├── .github/workflows/
│   ├── android-debug.yml          # Cloud CI: Pigeon, build_runner, analyze, test, arm64 debug APK
│   └── android-release-prep.yml   # Manual release readiness check & dry-run
├── pigeons/
│   └── device_diagnostics_api.dart
├── lib/
│   ├── app/                       # Bootstrap, ProviderScope, responsive NavigationBar/Rail shell
│   ├── core/                      # Constants, theme, router, Drift DB, DI, errors, logging, Dio, Pigeon bridge
│   ├── features/                  # home, videos, audio, photos, file_manager, casting, youtube, google_drive, sharing, settings
│   └── shared/                    # Freezed models, repositories, reusable UI primitives
├── android/
│   ├── app/                       # Thin FlutterFragmentActivity shell + Manifest + resources
│   └── native/
│       ├── device/                # Real Kotlin Gradle library: DeviceDiagnosticsProvider
│       ├── media/                 # PlaybackEngine contract (Media3 primary; LibVLC later)
│       ├── storage/               # MediaIndexContract
│       ├── casting/               # CastControllerContract
│       ├── background/            # BackgroundTaskContract
│       └── sharing/               # SharingContract
└── test/                          # Drift DB & theme/widget unit tests
```

---

## Quick Start (Zero Local SDK Install Needed)

The MacBook has **~4.6 GiB free disk**, so builds run in **GitHub Actions** (`ubuntu-latest`):

```bash
# 1. Monitor CI build after push
gh run watch

# 2. Download arm64-v8a debug APK artifact
rm -rf ./build-artifacts && gh run download --dir ./build-artifacts --pattern "*debug*"

# 3. Verify phone & install
adb devices -l
adb install -r ./build-artifacts/*/personal-media-hub-*-arm64-debug.apk

# 4. Launch & view logs
adb shell monkey -p dev.personal.mediahub.debug -c android.intent.category.LAUNCHER 1
adb logcat -v time | grep -E "dev.personal.mediahub|flutter|AndroidRuntime"
```

See [docs/CI_CD.md](docs/CI_CD.md) for wireless debugging, uninstall, memory profiling, and release preparation details.

---

## What Works Right Now (Phase 2 UI Shell + Phase 1 Foundation)
- Android-only Flutter app compiling via remote Linux CI (`arm64-v8a` debug APK).
- **Three complete themes:** **AMOLED Black (`#000000`, default)**, **Dark Charcoal**, and **Light** — persisted locally in Drift SQLite.
- **5-destination responsive shell** (`Home`, `Videos`, `Music`, `Photos`, `Browse`) with `AppBottomNavigation` / `NavigationRail`, preserved scroll positions, Android back-to-Home behavior, and shared persistent **`MiniPlayer`**.
- **Complete UI screens:** Home Dashboard, Video Library (grid/list, sort, filter sheet, multi-select), Music Library (songs/albums/artists/genres/playlists/favorites + Queue sheet), Photos (timeline/albums/folders + Hero `InteractiveViewer` photo viewer), Browse (roots/breadcrumbs/sort/actions), Global Search (categories + persisted recent searches), and full Settings hub (`General`, `Video`, `Audio`, `Library`, `Cloud`, `Casting`, `Storage`, `Device Diagnostics`, `About`).
- **Honest data boundaries:** Local media libraries default to empty until Phase 3 MediaStore indexing; an isolated **UI Preview Data** toggle exists strictly for layout inspection (never mixed with real media). Connected services (Google Drive, YouTube, Casting) always display real unlinked status, and Storage Overview reads real Android `StatFs` telemetry.
- **Real native Kotlin `DeviceDiagnosticsProvider`** over **Pigeon** reading actual device model, Android API, ColorOS version (where exposed), display resolution/refresh/HDR caps, hardware decoders, audio outputs, storage, and permission statuses.
