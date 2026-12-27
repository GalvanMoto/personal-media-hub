# Android Permissions Matrix — Personal Media Hub

> **Principle of Least Privilege:** Request **zero** unnecessary permissions, **never** request `MANAGE_EXTERNAL_STORAGE` by default, use **Storage Access Framework (SAF)** for custom folders and SD cards, and handle denied / partial-access states gracefully on every screen.

---

## 1. Runtime & Manifest Permissions

| Permission | API Scope | Required? | Purpose | Denied / Partial UX Fallback |
| :--- | :--- | :--- | :--- | :--- |
| `READ_MEDIA_VIDEO` | API 33+ | Runtime (Video hub) | Index & play local videos via `MediaStore` | Show permission-rationale empty state + "Open via File Picker (SAF)" button |
| `READ_MEDIA_AUDIO` | API 33+ | Runtime (Music hub) | Index & play local music via `MediaStore` | Empty state + SAF audio picker |
| `READ_MEDIA_IMAGES` | API 33+ | Runtime (Photos hub) | Index & manage photos via `MediaStore` | Empty state + partial access or Photo Picker |
| `READ_MEDIA_VISUAL_USER_SELECTED` | API 34+ | Runtime (partial) | Allows user to grant only selected photos/videos | Display "Partial access active — Manage selection" chip |
| `READ_EXTERNAL_STORAGE` (`maxSdkVersion="32"`) | API 26–32 | Runtime | Legacy read access pre-Android 13 | Empty state + SAF picker |
| `WRITE_EXTERNAL_STORAGE` (`maxSdkVersion="28"`) | API 26–28 | Runtime | Legacy write/edit pre-Scoped Storage | Read-only mode; SAF fallback |
| `ACCESS_MEDIA_LOCATION` | API 29+ | Optional Runtime | Read original GPS EXIF tags when viewing photo details | GPS fields hidden cleanly; all other features work |
| `POST_NOTIFICATIONS` | API 33+ | Runtime (on play/upload) | Media playback notification, upload progress & failures | Playback/uploads still work; show in-app status banner |
| `INTERNET` | All | Normal | Google Drive, YouTube, Cast, DLNA | Local features stay 100% offline-functional |
| `ACCESS_NETWORK_STATE` / `ACCESS_WIFI_STATE` | All | Normal | Offline detection, Wi-Fi-only upload toggle, LAN IPv4 lookup for Cast/DLNA | Clear offline indicator |
| `CHANGE_WIFI_MULTICAST_STATE` | All | Normal | `WifiManager.MulticastLock` during active DLNA SSDP discovery only | Cast-only fallback |
| `NEARBY_WIFI_DEVICES` (`neverForLocation`) | API 33+ | Optional Runtime | Local network discovery without coarse location where applicable | Disable DLNA scan with explanation |
| `FOREGROUND_SERVICE` | API 28+ | Normal | Background audio & resumable uploads | — |
| `FOREGROUND_SERVICE_MEDIA_PLAYBACK` | API 34+ | Normal | `MediaLibraryService` background music / Android Auto | — |
| `FOREGROUND_SERVICE_DATA_SYNC` | API 34+ | Normal | WorkManager Drive/YouTube uploads (respect API 35/36 6h/24h quota!) | Defer/resume upload on next app launch |
| `WAKE_LOCK` | All | Normal | Keep CPU awake during screen-off audio playback & active casts | — |
| `BLUETOOTH_CONNECT` | API 31+ | Optional Runtime | Read connected Bluetooth headset name / routing details | Basic media button events still work without it |
| `MODIFY_AUDIO_SETTINGS` | All | Normal | Audio focus / routing / AudioFX integration | — |

---

## 2. Permissions Explicitly **NOT** Requested

- **`MANAGE_EXTERNAL_STORAGE`:** Avoided — use `MediaStore` + SAF (`ACTION_OPEN_DOCUMENT_TREE` with persisted URI permissions) for SD card and arbitrary folders. (If user requests non-media file browsing across root folders in a future `extended` setting, evaluate explicitly first.)
- **`READ_CONTACTS` / `ACCESS_FINE_LOCATION` / `CAMERA` / `RECORD_AUDIO` / `READ_PHONE_STATE`:** Not needed for this app's requirements.
- **`REQUEST_INSTALL_PACKAGES`:** Not needed.
- **`WRITE_SETTINGS`:** Brightness gesture adjusts **window-level brightness** (`window.attributes.screenBrightness`), **not** global system brightness — zero special permission required!

---

## 3. Sharing & URI Security
- Never expose `file://` or raw `/storage/emulated/0/...` paths across app boundaries (`FileUriExposedException` since API 24).
- Always share via `MediaStore` `content://` URIs or `androidx.core.content.FileProvider` with:
  - `Intent.FLAG_GRANT_READ_URI_PERMISSION`
  - `ClipData` attached on `ACTION_SEND` / `ACTION_SEND_MULTIPLE` for Android Sharesheet thumbnail previews & proper grant propagation
  - Exact preserved `DISPLAY_NAME` and verified MIME type.
- Deletions and metadata edits on API 30+ use `MediaStore.createDeleteRequest` / `MediaStore.createWriteRequest` (system confirmation dialogs) or SAF document operations with explicit in-app confirmation.

---

## 4. Centralized `PermissionManager` Implementation (`:native:permissions`)
- Implemented in `android/native/permissions/src/main/kotlin/dev/personal/mediahub/permissions/PermissionManager.kt` and exposed to Flutter via Pigeon (`pigeons/system_api.dart`).
- Tracks 7 explicit states per permission: `granted`, `denied`, `permanentlyDenied`, `limitedAccess`, `restricted`, `notRequested`, `notApplicable`.
- Stores per-key request history in `pmh_permission_history` `SharedPreferences` to distinguish `notRequested` vs `denied` vs `permanentlyDenied` (combined with `shouldShowRequestPermissionRationale`).
- On Android 14+ (API 34+), requests `READ_MEDIA_VIDEO`/`READ_MEDIA_IMAGES` alongside `READ_MEDIA_VISUAL_USER_SELECTED` and accurately surfaces `limitedAccess` banners in Videos, Photos, and Permissions screens.
- Auto-refreshes via `EventChannel('dev.personal.mediahub/permission_events')` and `MainActivity.onResume()` / `AppLifecycleState.resumed`.
- Manifest currently declares **only** actively used permissions (`INTERNET`, `ACCESS_NETWORK_STATE`, `ACCESS_WIFI_STATE`, granular media permissions, `ACCESS_MEDIA_LOCATION`, `POST_NOTIFICATIONS`, `BLUETOOTH_CONNECT`, `NEARBY_WIFI_DEVICES` with `neverForLocation`). The player module (`android/native/media`) adds `WAKE_LOCK`, `FOREGROUND_SERVICE` and `FOREGROUND_SERVICE_MEDIA_PLAYBACK`, so music carries on in the background.

## 5. Realme / OPPO ColorOS Notes
- On **ColorOS / realme UI**, granting Android runtime permissions alone does not stop the proprietary battery/process manager from freezing background audio or uploads. See [DEVICE_COMPATIBILITY.md](DEVICE_COMPATIBILITY.md) and the in-app **ColorOS / Battery Guide** screen (Settings → ColorOS / OPPO Background Guide) for the optional manual checklist (**Allow background activity**, **Lock in Recents**, keep notifications enabled). The app never attempts to bypass OS or OEM restrictions.
