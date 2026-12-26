# Personal Media Hub — Android Module Layout

Android-only native Gradle configuration (no iOS project).

```text
android/
├── app/                 # Thin FlutterFragmentActivity shell + Pigeon registration + Manifest
└── native/
    ├── device/          # IMPLEMENTED (Phase 1): Real hardware/ColorOS/HDR/codec/storage diagnostics
    ├── media/           # CONTRACT ONLY: PlaybackEngine interface (Media3 primary; LibVLC deferred)
    ├── storage/         # CONTRACT ONLY: MediaStore incremental scan & SAF contracts
    ├── casting/         # CONTRACT ONLY: Cast / DLNA / LAN HTTP server contracts
    ├── background/      # CONTRACT ONLY: MediaLibraryService & resumable upload worker contracts
    └── sharing/         # CONTRACT ONLY: Sharesheet content:// URI sharing contracts
```
