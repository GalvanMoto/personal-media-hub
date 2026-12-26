# Device Compatibility & ColorOS Engineering Guide

> **Primary Validation Target:** Realme / OPPO smartphone running **ColorOS / realme UI** (exact model, Android version, and API level **not yet provided**).
> **Core Rule:** Detect real capabilities at runtime using Android APIs (`Build`, `Display.HdrCapabilities`, `MediaCodecList`, `AudioManager`, `StatFs`, `ContextCompat.checkSelfPermission`). Never hardcode assumptions from manufacturer branding alone.

---

## 1. Current Host & Target Device Status

| Item | Value |
| :--- | :--- |
| Host MacBook | macOS 27.2.1 (`arm64`, 16 GB RAM), **4.6 GiB free disk** |
| Local Flutter / Dart | Not installed (kept off Mac intentionally; built via GitHub Actions Linux CI) |
| Local `adb` / Java | `adb 37.0.1` · OpenJDK 17 · Homebrew Android CLI tools (API 34, 524 MB) |
| Target Phone | Realme / OPPO (ColorOS / realme UI) — **model & Android version TBD** |
| Phone Attached? | Not currently connected via ADB |
| Android Floor / Target | `minSdk 26` (Android 8.0) · `targetSdk 36` / `compileSdk 36` (Android 16) |

---

## 2. Realme / OPPO ColorOS Compatibility Analysis

ColorOS and realme UI include aggressive proprietary background/battery managers (e.g., **Athena / Oplus Battery Manager**) beyond stock AOSP Doze.

| Area | ColorOS / realme UI Behavior | Engineering Strategy |
| :--- | :--- | :--- |
| **Background Audio Playback** | Swiping the app from Recents or locking the screen can freeze/kill even standard media services if battery restrictions apply | Use Media3 `MediaLibraryService` with explicit `foregroundServiceType="mediaPlayback"` and active `MediaSession` notification (Phase 3); provide in-app ColorOS setup guide |
| **Foreground Service Restrictions (Android 14–16)** | Missing or mismatched `foregroundServiceType` triggers `MissingForegroundServiceTypeException` / process kill | Declare exact types in Manifest (`mediaPlayback` for audio, `dataSync` for uploads) and respect Android 15/16 `dataSync` 6h/24h runtime quota |
| **Notification Permissions (`POST_NOTIFICATIONS`)** | Android 13+ denies notifications by default; ColorOS may also hide lock-screen controls if notifications are muted | Request `POST_NOTIFICATIONS` contextually before first background playback or upload; handle denied state gracefully with in-app status banner |
| **Battery Optimization & Auto-Launch** | Programmatic `ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` only whitelists AOSP Doze; ColorOS's deeper freezer frequently ignores it | Never nag on launch; expose an optional Diagnostics/Help card guiding the user through: **App Info → Battery usage → Allow background activity**, **Auto launch ON**, **Pause app activity if unused OFF**, and **Lock app in Recents** |
| **Background Cloud Uploads** | ColorOS may suspend `WorkManager` jobs when screen is off or battery saver activates | Persist resumable `sessionUri` in SQLite (`upload_tasks`); resume cleanly on next wake/app launch; honor Wi-Fi-only toggle |
| **Storage Permissions** | API 26–32 uses `READ_EXTERNAL_STORAGE`; API 33+ uses `READ_MEDIA_{VIDEO,AUDIO,IMAGES}`; API 34+ supports `READ_MEDIA_VISUAL_USER_SELECTED` (partial) | Detect exact SDK level dynamically; handle partial access cleanly; support SAF (`ACTION_OPEN_DOCUMENT_TREE`) without requesting `MANAGE_EXTERNAL_STORAGE` |
| **Codec Discovery** | Varies heavily across Snapdragon vs MediaTek Dimensity chipsets even inside the same Realme/OPPO product line | Enumerate `MediaCodecList(REGULAR_CODECS)` and distinguish hardware (`isHardwareAccelerated` on API 29+) vs software codecs |
| **HDR Capability Detection** | AMOLED panels vary between SDR, HDR10, HLG, HDR10+, and Dolby Vision | Query `display.hdrCapabilities.supportedHdrTypes`; render video strictly via native **`SurfaceView`** (never `SurfaceTexture`) |
| **External Display Support** | Wired USB-C DisplayPort Alt Mode is **absent on many budget/mid-range Realme/OPPO USB 2.0 phones** | Query `DisplayManager.getDisplays()` dynamically; offer wireless Cast/DLNA and system Cast settings (`Settings.ACTION_CAST_SETTINGS`) as primary paths |
| **16 KB Memory Page Size** | Required for Android 15/16 devices using 16 KB kernel pages | CI inspects `LOAD` ELF alignment on packaged `lib/arm64-v8a/*.so` files; `useLegacyPackaging = false` enabled in Gradle |

---

## 3. Android API Compatibility Matrix (`minSdk 26` → `targetSdk 36`)

| API | Android | Behavior Changes Handled |
| :--- | :--- | :--- |
| 26–28 | 8.0–9.0 | Native PiP (`PictureInPictureParams`), Notification Channels, `AudioFocusRequest`, legacy storage permissions; `ENCODING_E_AC3_JOC` starts API 28 |
| 29 | 10 | Scoped Storage begins; `AudioTrack.isDirectPlaybackSupported()`, `MediaCodecInfo.isHardwareAccelerated()`, HDR10+ display constant |
| 30–32 | 11–12L | `MediaStore.GENERATION_MODIFIED`, `createWriteRequest`/`createDeleteRequest`, `WEBP_LOSSLESS`, PiP auto-enter (API 31+), native AVIF decode (API 31+), `TYPE_HDMI_EARC` (API 31+) |
| 33 | 13 | Granular `READ_MEDIA_*` + `POST_NOTIFICATIONS` + `NEARBY_WIFI_DEVICES` |
| 34 | 14 | `READ_MEDIA_VISUAL_USER_SELECTED` partial access + mandatory `foregroundServiceType` |
| 35–36 | 15–16 | 16 KB ELF page-size compliance, edge-to-edge enforcement, `dataSync` foreground service time limits |

---

## 4. Device Diagnostics Module (IMPLEMENTED in Phase 1)

Native Kotlin library module: `android/native/device/` (`dev.personal.mediahub.device.DeviceDiagnosticsProvider`)
Pigeon bridge: `pigeons/device_diagnostics_api.dart` → `lib/core/platform/device_diagnostics_service.dart`
UI consumer: **Settings & Diagnostics** tab (`FoundationSettingsScreen`) + summary on **Home** (`HomeFoundationScreen`).

Currently reports **real live data** from Android APIs:
- Manufacturer, brand, model, device codename
- Android version, API level, security patch level
- ColorOS / realme UI version (safe reflection on `ro.build.version.oplusrom` / `opporom` / `rom.different.version`; returns `Not detected` if unavailable or restricted)
- Supported CPU ABIs (`Build.SUPPORTED_ABIS`)
- Display physical resolution & refresh rate (`Display.mode`)
- Supported HDR profiles (`Dolby Vision`, `HDR10`, `HLG`, `HDR10+`)
- Hardware video & audio decoders (`MediaCodecList`)
- Connected audio output routes (`AudioManager.getDevices(GET_DEVICES_OUTPUTS)`)
- Internal storage free / total bytes (`StatFs`)
- Runtime permission grant statuses

**Planned Phase 7 additions:** `AudioTrack.isDirectPlaybackSupported()` passthrough matrix (AC3/E-AC3/Atmos/DTS/TrueHD), external `DisplayManager` display inspection, and `AudioFX` capability probing.

---

## 5. Physical Device Validation Log *(To Populate After First APK Install)*

| Device Model | ColorOS / realme UI | Android (API) | ABI | Display / HDR | HW Decoders | Notes |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| *Pending physical device install* | — | — | — | — | — | Copy output from Settings → Device Diagnostics |
