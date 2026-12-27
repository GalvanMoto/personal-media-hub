# Codec, HDR, Audio & Licensing Compatibility Matrix

> **Policy:** Never assume universal codec, HDR, or Dolby/DTS compatibility. Never illegally bundle proprietary Dolby/DTS SDK binaries. All capabilities are verified at runtime via Android's `MediaCodecList`, `Display.HdrCapabilities`, and `AudioTrack.isDirectPlaybackSupported()`.
>
> **Phase 1 Engine Decision:** **AndroidX Media3 (`1.11.x`) is the sole primary playback engine for initial implementation (Phase 3).** It is actively maintained by Google, Apache-2.0 licensed, offers best-in-class `MediaCodec` HDR/passthrough integration, native `MediaLibraryService` (audio/Android Auto), and `media3-cast`. **LibVLC (`3.6.x`, LGPL-2.1+, actively maintained by VideoLAN; 4.x still evolving)** is reserved behind `PlaybackEngine` as a future optional fallback *only after* physical Realme/OPPO device validation identifies concrete format gaps (e.g., AVI/VOB/VC-1/interlaced MTS). Do NOT implement both engines simultaneously.

---

## 1. Engine Support Legend

- **Current build:** Media3 `1.11.1` + `MediaCodec` + `nextlib-media3ext` `1.11.1-0.19.0` for sound. No `dav1d` yet, no LibVLC, one build without flavors.
- **M3 (`standard`)**: AndroidX Media3 (`1.11.x`) + `MediaCodec` + `media3-decoder-av1` (`dav1d`).
- **M3 + FFmpeg (`extended` option)**: Media3 + `nextlib-media3ext` (GPL-3.0, **personal non-distributed sideload only** unless app is open-sourced & patents addressed).
- **VLC (`extended` flavor)**: `libvlc-android` (`3.6.x`, LGPL-2.1+ dynamic link).
- **HW**: Depends on device SoC hardware decoder (`MediaCodec`).
- **PT**: Passthrough only to compatible HDMI/eARC AV receiver/soundbar.

---

## 2. Container Formats

| Container | Media3 (`standard`) | LibVLC (`extended`) | Google Cast (Default Receiver) | Notes |
| :--- | :--- | :--- | :--- | :--- |
| MP4 / M4V | Full | Full | Full | Recommended container for local + Cast |
| MKV (Matroska) | Good (tracks vary) | Full | **Unsupported** | Cast Default Receiver rejects MKV |
| MOV | Good | Full | Limited (codec-dependent) | |
| WebM | Full | Full | Full | VP8/VP9/Opus/Vorbis |
| TS / MTS / M2TS | Partial (MPEG-TS ok) | Full | MP2T only (**no HEVC in MP2T**) | Interlaced camcorder MTS works best via VLC |
| FLV | Limited / legacy | Full | Unsupported | Use `extended` flavor for older FLV |
| AVI | Limited | Full | Unsupported | Requires `extended` flavor for reliable Xvid/DivX/AVI |
| MPEG / MPG / VOB | Limited | Full | Unsupported | DVD VOB menus/MPEG-2 need `extended` flavor |
| 3GP | Good | Full | Limited | |
| OGV | Limited | Full | Limited | |

---

## 3. Video Codecs

| Codec | Media3 (`standard`) | LibVLC (`extended`) | Hardware / Software Notes |
| :--- | :--- | :--- | :--- |
| H.264 / AVC | HW (+ SW system) | HW / SW | Universal on API 26+ (10-bit Hi10P often SW-only) |
| H.265 / HEVC | HW | HW / SW | Hardware ubiquitous on modern SoCs; check 10-bit Main10 |
| AV1 | HW (modern SoCs) + **SW (`dav1d`)** | HW / SW (`dav1d`) | `dav1d` keeps software 1080p smooth; 4K10 SW drains battery |
| VP8 / VP9 | HW / SW | HW / SW | VP9 Profile 2 (HDR) depends on SoC |
| MPEG-2 | Device HW dependent | SW (FFmpeg) | Common in VOB / ATSC TS |
| MPEG-4 (DivX/Xvid) | Device HW dependent | SW (FFmpeg) | Route to LibVLC on fallback |
| VC-1 | Rarely HW on Android | SW (FFmpeg) | Route to LibVLC on fallback |

---

## 4. Audio Codecs

| Codec | Media3 (`standard`) | LibVLC / FFmpeg (`extended`) | Notes / Licensing |
| :--- | :--- | :--- | :--- |
| MP3 / AAC / LC-AAC / HE-AAC | Full (HW/SW) | Full | Standard on Android |
| FLAC | Full | Full | Lossless up to high sample rates (device DAC resamples unless USB-DAC) |
| WAV / PCM | Full | Full | |
| Opus / Vorbis | Full | Full | |
| ALAC | Device/extractor dependent | Full (SW) | Verify on physical device; Media3 support varies |
| AC3 (Dolby Digital) | **Device OEM / PT only** | SW or PT | **Patented** — absent on many stock phones without vendor Dolby decoder |
| E-AC3 (Dolby Digital Plus) | **Device OEM / PT only** | SW or PT | `ENCODING_E_AC3_JOC` (API 28+) carries Atmos metadata for PT |
| Dolby TrueHD | **PT only (API 24+)** | SW (lossless PCM) or PT | Rare on phones; mainly Android TV / Shield HDMI → AVR |
| DTS | **Device OEM / PT only** | SW or PT | **Patented** |
| DTS-HD | **PT only (API 23+)** | Core/SW or PT | HDMI/eARC AVR required for bitstream |

---

## 5. Subtitles

| Format | Media3 (`standard`) | Media3 + `libass-android` | LibVLC (`extended`) | Notes |
| :--- | :--- | :--- | :--- | :--- |
| SRT (`.srt`) | Full | Full | Full | Customizable font/size/color/position |
| WebVTT (`.vtt`) | Full | Full | Full | |
| SSA / ASS (`.ssa`/`.ass`) | Basic text extraction | **Full styling/positioning/fonts** | **Full (`libass`)** | Media3 built-in strips complex `\pos`, `\org`, vector drawings, karaoke |
| Embedded PGS / VobSub (bitmap) | Partial (Media3 PGS) | Same | Full | Font/color customization does not apply to bitmap subs |
| External subtitle sync/delay | Full | Full | Full | Audio/subtitle offset controls in ms |

---

## 6. HDR & Advanced Audio Compatibility Strategy

### HDR Formats
| Format | Android API / Requirements | Media3 Support | Playback Reality |
| :--- | :--- | :--- | :--- |
| **HDR10 (ST 2084 / BT.2020)** | API 24+, hardware decoder + HDR display | Yes (`SurfaceView` **required**) | Common on modern OLED phones; breaks if rendered via `SurfaceTexture` |
| **HLG** | API 24+, hardware decoder + HDR display | Yes | Supported broadly on HDR-capable panels |
| **HDR10+ (Dynamic metadata)** | API 29+, SoC + panel HDR10+ certification | Yes (MP4/MKV/WebM dynamic metadata passthrough) | Silently falls back to HDR10 static on non-HDR10+ panels |
| **Dolby Vision (Profiles 5, 7, 8, 10, 20)** | API 24+ (Media3 1.x improved Profile 10/20 MP4 parsing), licensed SoC + display | Yes (passes to `MediaCodec`) | **Strictly hardware-licensed.** Profile 5 on SDR/non-DV screens shows **green/purple tint** without DV decoder or tone-mapping fallback! Detect via `MediaCodecList` and warn user |

### Runtime Capability Probe (`CapabilityHostApi` in Kotlin)
Before playback and in **Settings → Codec & HDR Diagnostics**, query and display:
1. **Video decoders:** `MediaCodecList(REGULAR_CODECS)` filtered by mime type, hardware vs software (`isHardwareAccelerated`, API 29+), max resolution/FPS, HDR profiles.
2. **Display HDR types:** `display.hdrCapabilities.supportedHdrTypes` (`HDR_TYPE_DOLBY_VISION`, `HDR_TYPE_HDR10`, `HDR_TYPE_HLG`, `HDR_TYPE_HDR10_PLUS`).
3. **Audio direct passthrough (API 29+):** `AudioTrack.isDirectPlaybackSupported(AudioFormat, AudioAttributes)` for:
   - `ENCODING_AC3`
   - `ENCODING_E_AC3`
   - `ENCODING_E_AC3_JOC` (API 28+, Atmos over DD+)
   - `ENCODING_DTS`
   - `ENCODING_DTS_HD` (API 23+)
   - `ENCODING_DOLBY_TRUEHD` (API 24+)
4. **Audio FX support:** check instantiation/availability of `Equalizer`, `BassBoost`, `Virtualizer` per active `audioSessionId`.

---

## 7. Image Formats

| Format | Decode / View | Lossless Optimization Strategy | Notes |
| :--- | :--- | :--- | :--- |
| JPEG / JPG | Universal | `jpegtran` lossless Huffman + optional EXIF/metadata strip & lossless rotation | Cannot reduce pixels losslessly beyond entropy coding; disclose clearly if lossy re-encode is offered |
| PNG | Universal | Lossless PNG chunk/DEFLATE recompression (`oxipng`) + optional metadata strip | Preserves exact pixels & alpha |
| WebP | Universal | API 30+ built-in `Bitmap.CompressFormat.WEBP_LOSSLESS` (zero extra deps!) | Compare byte size vs original — save **only** if smaller |
| GIF | Universal | Preserve animated frames; never flatten to static PNG | |
| HEIC / HEIF | API 28+ (HW dependent) | Convert only if user opts in; disclose lossy vs lossless | |
| AVIF | API 31+ native decode | View/metadata; encoding depends on OS/library | |
| RAW (DNG/CR2/NEF/ARW) | Embedded JPEG preview / OS DNG support | Read-only preview; never auto-compress RAW | |

---

## 8. Patent & Copyleft Risk Summary

1. **Software patents (AC3, E-AC3, DTS, TrueHD, HEVC, Dolby Vision):** Open-source decoders (FFmpeg) bypass system decoders technically, **not legally**, in patent-enforced jurisdictions. For commercial/Play Store distribution, patent licenses (Via Licensing / Dolby / DTS) apply.
2. **GPL-3.0 copyleft (`nextlib-media3ext`):** Using GPL-3.0 libraries obligates source disclosure under GPL-3.0 if distributed. Keep strictly isolated from `standard` flavor.
3. **LGPL-2.1+ (`libvlc`, `libass`):** Permitted for dynamic linking (`.so` replacement + license attribution notice + offer/link to library source).
4. **Dolby Vision / Atmos trademarks:** Do not display official Dolby logos or claim universal Dolby certification.
