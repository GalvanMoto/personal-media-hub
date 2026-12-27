# Known Limitations & Honest Engineering Constraints

Every constraint below is a real hardware, OS, DRM, licensing, or API boundary — never hidden or faked in UI.

---

## 1. Development Environment
- **Local disk space (4.4 GiB free):** Local Flutter SDK + Android API 36 + NDK + Gradle caches cannot fit on the MacBook internal SSD right now. Remote GitHub Actions CI builds (or external SSD) are required until ≥ 20–25 GB is freed.
- **No physical device attached yet:** All features remain `Not Started` / unverified on hardware until USB or wireless ADB connects a phone.

## 2. Video Codecs, HDR & Audio
- **Player (2026-12-27):** Subtitles stored as pictures (PGS, VobSub) are listed but cannot be shown, and separate subtitle files are not loaded. Starting a video ends the music queue. HDR has not been checked on a device.
- **Personal build only:** The APK contains `nextlib-media3ext` (GPL-3.0) and decoders for patented formats. Do not give it to others without meeting the GPL and checking the patents.
- **No universal Dolby / DTS compatibility:** Many Android phones lack vendor Dolby (AC3/E-AC3/Atmos/TrueHD/Dolby Vision) and DTS/DTS-HD hardware decoders. Software fallback introduces patent-licensing issues and cannot replicate licensed Dolby Vision display processing.
- **Dolby Vision Profile 5 on SDR/non-DV screens:** Without a licensed Dolby Vision decoder or specialized tone-mapper, Profile 5 displays incorrect green/purple colors. The app will detect and warn rather than silently playing corrupted video.
- **HDR via `SurfaceTexture`:** Flutter's `Texture` widget breaks HDR10/HDR10+/Dolby Vision metadata. Video playback must use a native `SurfaceView`.
- **Dolby Atmos / DTS-HD / TrueHD passthrough:** Works only when connected to a compatible external HDMI/eARC AV receiver or soundbar (common on Android TV / Shield, rare on phones).
- **Frame stepping backward:** Precise backward frame stepping requires decoding from the preceding GOP keyframe; smooth forward stepping is engine/decoder dependent.
- **ASS/SSA complex subtitles:** Stock Media3 handles basic cues only; full karaoke, positioning, vector drawings, and embedded fonts require `libass` (`libass-android` or LibVLC in `extended` flavor).
- **Audio Equalizer / Bass Boost / Virtualizer:** Many OEMs disable or ignore `android.media.audiofx` effects on Bluetooth, USB-DAC, or direct compressed offload/passthrough audio paths.
- **4K AV1 software decoding:** On devices lacking AV1 hardware decode, `dav1d` software decode handles 1080p well but 4K/10-bit may drop frames and heat/drain battery quickly.
- **GPL & patent licensing:** `nextlib-media3ext` (FFmpeg audio) is GPL-3.0; proprietary audio/video patents apply to redistribution. The two-flavor split is not built, so every build contains it.

## 3. Image Optimization
- **Lossy formats (JPEG, lossy WebP, HEIC):** True zero-quality-loss byte reduction is mathematically limited to lossless entropy re-coding (e.g., `jpegtran` Huffman) or metadata stripping. Whenever lossy compression is considered, the app discloses that pixel quality changes cannot be zero-loss guaranteed.
- **Larger optimized outputs:** Sometimes lossless PNG/WebP recompression produces a file larger than the original — the optimizer keeps the original and reports 0% savings.
- **RAW editing:** RAW files (DNG/CR2/NEF/ARW) are preview-only; full raw-development pipelines are out of scope.

## 4. Google Drive & YouTube APIs
- **Drive `drive.file` scope boundary:** Cannot browse arbitrary pre-existing Drive files/folders that were neither created by the app nor selected via picker. Full-Drive browsing requires sensitive/restricted scopes (`drive.readonly`/`drive`).
- **7-day refresh token expiry in Testing mode:** While the Google Cloud OAuth consent screen stays in `External → Testing` mode, Google revokes refresh tokens every 7 days, requiring periodic re-sign-in.
- **YouTube custom thumbnails:** Requires a phone-verified YouTube channel; API returns `403` otherwise.
- **YouTube quota buckets:** Default June 2026 quota allows 100 `videos.insert` calls/day (isolated bucket), 100 `search.list` calls/day, and 10,000 units/day general pool.
- **YouTube downloads:** Explicitly prohibited by YouTube Terms of Service & Data API policies — **never implemented**.
- **Android 15/16 background upload time limits:** `foregroundServiceType="dataSync"` is capped by OS (6 hours per 24-hour window); massive uploads may pause and require user resume.

## 5. Casting, Mirroring & External Displays
- **Google Cast Default Receiver format limits:** Does **not** natively play MKV, DTS, AC3, AVI, VOB, or embedded ASS/SSA subtitles. Direct casting warns the user when incompatible; full on-device real-time transcoding is not implemented in v1 (high CPU/battery/thermal cost).
- **Local network isolation:** Hotel/corporate Wi-Fi with AP client isolation blocks phone-to-TV Cast/DLNA HTTP streaming.
- **Screen mirroring vs media casting:** Third-party Android apps have no unrestricted Miracast API. Full phone screen mirroring launches Android's system Cast settings panel.
- **DRM & HDCP:** Protected media or `FLAG_SECURE` surfaces cannot be mirrored/captured onto unencrypted external displays.
- **Wired HDMI Alt Mode:** Only phones supporting USB-C DisplayPort Alt Mode can output wired video to TVs/monitors (many budget/mid-range phones and some Pixels/OEMs vary).

## 6. Android OS & Platform Features
- **Android Auto:** Strictly **audio-only** (Android forbids video playback UI on head units). Testing a sideloaded APK requires enabling Developer Mode → "Unknown sources" inside Android Auto settings.
- **Floating window / freeform:** Depends on OEM/developer-option freeform support; PiP (`PictureInPictureParams`) is the universally supported floating playback mode on API 26+.
- **16 KB page size:** Native `.so` libraries from third parties (especially older `libvlc`/FFmpeg/SQLite binaries) must be verified for 16 KB ELF alignment before running on 16 KB Android 15+ devices.
- **Audio metadata editing on Scoped Storage:** Editing tags directly on API 30+ files requires `MediaStore.createWriteRequest` user confirmation or SAF write access; some OEM players cache old tags until MediaStore rescans.
