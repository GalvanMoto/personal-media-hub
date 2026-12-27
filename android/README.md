# Personal Media Hub — Android Module Layout

Android-only native Gradle configuration (no iOS project).

```text
android/
├── app/                 # Thin FlutterActivity shell + Pigeon registration + Manifest
└── native/
    ├── device/          # IMPLEMENTED (Phase 1): Real hardware/ColorOS/HDR/codec/storage diagnostics
    ├── media/           # Media3 player: PlaybackService, PlaybackClient, FFmpeg sound decoding
    ├── storage/         # CONTRACT ONLY: MediaStore incremental scan & SAF contracts
    ├── casting/         # CONTRACT ONLY: Cast / DLNA / LAN HTTP server contracts
    ├── background/      # CONTRACT ONLY: MediaLibraryService & resumable upload worker contracts
    └── sharing/         # CONTRACT ONLY: Sharesheet content:// URI sharing contracts
```
