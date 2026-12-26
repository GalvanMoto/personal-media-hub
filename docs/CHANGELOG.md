# Changelog — Personal Media Hub

All notable changes are recorded here (Keep a Changelog format).

## [Unreleased]

### Phase 1 — Architecture, Environment & Project Foundation (2026-12-27)
- Audited repo, git config, `gh` auth (`GalvanMoto`), and local macOS environment (~4.6 GiB free disk; Flutter not installed locally; Android-only remote CI workflow selected).
- Created Android-only Flutter project (`pubspec.yaml`, `analysis_options.yaml`, `.gitignore`, `lib/{app,core,features,shared}`, `pigeons/device_diagnostics_api.dart`).
- Created modular Android Gradle setup (`android/app` + `:native:device` library module implementing real `DeviceDiagnosticsProvider.kt` + architectural contracts in `android/native/{media,storage,casting,background,sharing}`).
- Built initial dark-first & AMOLED black design system, GoRouter 18 responsive shell, and real persistent theme switch + native Device Diagnostics screens (zero dummy players or fake actions).
- Implemented Drift SQLite foundation (`schemaVersion = 1`, 11 UUID-based entities, WAL, FK, indexes, `FoundationDao`, unit tests).
- Configured GitHub Actions workflows: `android-debug.yml` (arm64-v8a debug APK + Pigeon + `build_runner` + analyze + test + 16 KB ELF check) and `android-release-prep.yml` (manual secret-checked dry-run).
- Delivered/updated complete documentation suite: `ARCHITECTURE.md`, `DEVICE_COMPATIBILITY.md`, `CODEC_COMPATIBILITY.md`, `DATABASE_SCHEMA.md`, `DEVELOPMENT_PLAN.md`, `CI_CD.md`, `PERMISSIONS.md`, `GOOGLE_INTEGRATIONS.md`, `FEATURES.md`, `README.md`.
