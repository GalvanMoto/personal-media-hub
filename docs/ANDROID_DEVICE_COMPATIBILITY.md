# Android Device Compatibility (Superseded by DEVICE_COMPATIBILITY.md)

> **Primary document:** Please use **[DEVICE_COMPATIBILITY.md](DEVICE_COMPATIBILITY.md)** for ColorOS / realme UI behavior, Android API 26–36 compatibility, and the implemented `DeviceDiagnosticsProvider` module, and **[CI_CD.md](CI_CD.md)** for ADB & remote Linux CI workflows. This file is preserved so earlier links stay valid.

---

## 1. Local Host Machine Audit (2026-12-27)

| Component | Detected Value | Status |
| :--- | :--- | :--- |
| Host OS | macOS 27.2.1 (`Build 26B131`), `arm64`, 16 GB RAM | OK |
| Free Disk (`/System/Volumes/Data`) | **4.4 GiB free** / 228 GiB (98% used) | **BLOCKER for local SDK/NDK/Flutter install** |
| Flutter / Dart | Not installed | Use GitHub Actions CI or external SSD |
| Android Studio | Not installed | Optional (not required) |
| Java | OpenJDK 17 (`/opt/homebrew/opt/openjdk@17/bin/java`) | OK (`JAVA_HOME` configured) |
| `adb` | v1.0.41 / 37.0.1-15733141 (`/opt/homebrew/bin/adb`) | Ready |
| `sdkmanager` | `/opt/homebrew/bin/sdkmanager` | Ready |
| Homebrew Android CLI Tools | `/opt/homebrew/share/android-commandlinetools` (524 MB: `android-34`, `build-tools;34.0.0`, `platform-tools`, `cmdline-tools/latest`, `licenses`) | Note: **`ANDROID_HOME` currently points to missing `/Users/galvan/Library/Android/sdk`** |
| `~/.gradle` | 1.8 GB (`1.4G caches`, `434M wrapper`) | Reusable if building locally |
| `~/.android` | 3.5 MB | Exists |
| `git` / `gh` | `git 2.54.0` · `gh 2.100.0` | Ready for remote CI APK downloads |
| Physical Android Device | **None currently attached** | Connect before Phase 2/3 install |

---

## 2. Target Android API Version Matrix

| Decision | Value | Rationale |
| :--- | :--- | :--- |
| **`minSdk`** | **API 26 (Android 8.0 Oreo)** | Flutter's floor is API 24; API 26 adds native **Picture-in-Picture (`PictureInPictureParams`)**, Notification Channels, `AudioFocusRequest`, Adaptive Icons, and native `java.time` without legacy desugaring bloat. |
| **`targetSdk` / `compileSdk`** | **API 36 (Android 16)** | Meets current Play/Android security & edge-to-edge standards, modern Media3 requirements, and 16 KB page-size testing. |
| **ABI Focus (Dev)** | **`arm64-v8a`** | Matches modern physical Android phones; cuts build time & APK size dramatically vs fat multi-ABI builds. (Add `armeabi-v7a` only if testing on older 32-bit device.) |

### API-Level Feature Compatibility Matrix

| API Range | Android Version | Key Behavior Differences Handled in Code |
| :--- | :--- | :--- |
| API 26–28 | Android 8.0–9.0 | Legacy `READ_EXTERNAL_STORAGE` (+ `WRITE_EXTERNAL_STORAGE` on 26–28); `AudioManager` HDMI plug intent fallback; no `WEBP_LOSSLESS` constant; `ENCODING_E_AC3_JOC` starts API 28 |
| API 29 | Android 10 | Scoped Storage begins; `AudioTrack.isDirectPlaybackSupported()` available; `MediaCodecInfo.isHardwareAccelerated()` available |
| API 30–32 | Android 11–12L | `MediaStore.GENERATION_MODIFIED` incremental scan; `MediaStore.createWriteRequest`/`createDeleteRequest`; `Bitmap.CompressFormat.WEBP_LOSSLESS`; PiP auto-enter (`setAutoEnterEnabled`) API 31+; native AVIF decode API 31+; Nearby/Wi-Fi restrictions tightened |
| API 33 | Android 13 | Granular `READ_MEDIA_VIDEO`, `READ_MEDIA_AUDIO`, `READ_MEDIA_IMAGES` + `POST_NOTIFICATIONS` + `NEARBY_WIFI_DEVICES` |
| API 34 | Android 14 | `READ_MEDIA_VISUAL_USER_SELECTED` partial photo/video access; **mandatory `foregroundServiceType`** (`mediaPlayback`, `dataSync`) |
| API 35–36 | Android 15–16 | **16 KB ELF memory page size alignment mandatory** for all 64-bit `.so` native libs; enforced edge-to-edge insets; stricter background `dataSync` foreground service timeouts (max 6 hrs/24h for `dataSync`) |

---

## 3. 16 KB Memory Page Size Compliance

Modern Android 15+ devices ship with 16 KB kernel memory pages. Any native `.so` library aligned to 4 KB will **crash on launch** on 16 KB devices.

**CI Verification Gate (every build):**
```bash
# Unpack APK lib/arm64-v8a/*.so and verify LOAD segments >= 0x4000 (16384 bytes)
unzip -q app-arm64-v8a-debug.apk 'lib/arm64-v8a/*.so' -d /tmp/so_check
for so in /tmp/so_check/lib/arm64-v8a/*.so; do
  echo "=== $so ==="
  llvm-readelf -l "$so" | grep LOAD | awk '{print $NF}'
done
```
Libraries to scrutinize: `libflutter.so`, `libsqlite3.so` (`sqlite3_flutter_libs`), `libvlc.so` / `libc++_shared.so` (`extended` flavor), `libass.so`, and any custom NDK binaries (compile with NDK r27+ & `-Wl,-z,max-page-size=16384`).

---

## 4. Physical Android Device Development Setup

### Option A — USB Debugging
1. On phone: **Settings → About phone → tap Build number 7×** to unlock Developer Options.
2. **Settings → System → Developer options → enable USB debugging**.
3. Connect USB data cable; accept RSA fingerprint prompt ("Always allow from this computer").
4. Verify on Mac:
   ```bash
   adb devices -l
   adb shell getprop ro.product.manufacturer
   adb shell getprop ro.product.model
   adb shell getprop ro.build.version.release
   adb shell getprop ro.build.version.sdk
   adb shell getprop ro.product.cpu.abi
   ```

### Option B — Wireless Debugging (Android 11+ / API 30+, same Wi-Fi)
1. **Settings → Developer options → Wireless debugging → Pair device with pairing code**.
2. Pair and connect:
   ```bash
   adb pair <phone-ip>:<pair-port> <6-digit-code>
   adb connect <phone-ip>:<connect-port>
   adb devices -l
   ```

### Standard Build → Install → Inspect Loop (CI + Local ADB)
```bash
# 1. Push commit & watch CI build
git push
gh run watch

# 2. Download arm64-v8a APK artifact
rm -rf ./build-artifacts && gh run download -n app-arm64-v8a-debug -D ./build-artifacts

# 3. Install & launch
adb install -r ./build-artifacts/app-arm64-v8a-debug.apk
adb shell monkey -p dev.personal.mediahub -c android.intent.category.LAUNCHER 1

# 4. Inspect logs & performance
adb logcat -v time | grep -E "PersonalMediaHub|Media3|ExoPlayer|AndroidRuntime|flutter"
adb shell dumpsys meminfo dev.personal.mediahub
adb shell dumpsys gfxinfo dev.personal.mediahub
```

---

## 5. Verified Device Matrix *(Populated During Phase 2–8 Testing)*

| Device Model | Android Version (API) | ABI | Page Size | HDR Caps | Passthrough Caps | Notes |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| *Pending physical device connection* | — | — | — | — | — | Run diagnostic probe once connected |
