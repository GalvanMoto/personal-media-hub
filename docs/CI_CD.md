# Remote CI/CD & Physical-Device Workflow

> **Why Remote Linux CI?** The development MacBook has **< 5 GiB free disk**. GitHub Actions (`ubuntu-latest`) handles Flutter SDK, Java 17, Android SDK, Gradle, code generation (`pigeon`, `build_runner`), static analysis, unit tests, ELF 16 KB alignment checks, and `arm64-v8a` APK compilation — leaving zero SDK/NDK bloat on the Mac.

---

## 1. Workflows Configured

### 1. Debug APK — [`.github/workflows/android-debug.yml`](../.github/workflows/android-debug.yml)
- **Triggers:** `push` (`main`, `develop`), `pull_request` (`main`, `develop`), manual `workflow_dispatch`.
- **Toolchain:** Temurin Java 17 (Gradle cache enabled) + Flutter `3.50.4` (`stable`, cached via `subosito/flutter-action@v2`).
- **Gradle Wrapper Strategy:** Binary `gradle-wrapper.jar` is gitignored; CI bootstraps `gradlew` + `gradle/wrapper/*` from the exact pinned Flutter SDK template before building.
- **Parallel jobs**, all starting with [`.github/actions/prepare`](../.github/actions/prepare/action.yml) (Flutter, packages, generated code):
  - **Checks, one machine per suite:** analysis and core tests, flow tests, layout tests, and pictures of the main screens uploaded as `screens-b<run_number>`.
  - **Kotlin tests & debug APK:** Kotlin unit tests, `arm64-v8a` debug APK, ELF 16 KB alignment check, artifact `personal-media-hub-debug-arm64-b<run_number>` (14-day retention).
- **An APK can exist when the checks failed.** Install one only after every job is green.
- **Reused between runs:** Gradle downloads and compiled output (`org.gradle.caching`), and generated Pigeon/Drift/Freezed code while the files it is made from and the package versions are unchanged.

### 2. Release Preparation — [`.github/workflows/android-release-prep.yml`](../.github/workflows/android-release-prep.yml)
- **Trigger:** Manual `workflow_dispatch` only.
- **Security Guarantee:** Zero keystores, passwords, or OAuth secrets exist in Git.
- **Behavior:**
  - Checks presence of CI secrets (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`) without printing values.
  - When configured: decodes keystore to `$RUNNER_TEMP/release.jks` → builds signed release APK → deletes keystore in `if: always()` cleanup step.
  - When absent (current Phase 1 state): emits a warning and builds an **unsigned release dry-run APK** to verify R8 shrinking and release compilation readiness.

---

## 2. Physical-Device Workflow (Realme / OPPO ColorOS)

```mermaid
flowchart LR
    A["Push Code\nto GitHub"] --> B["GitHub Actions\n(ubuntu-latest)"]
    B --> C["Analyze + Test +\nBuild arm64 Debug APK"]
    C --> D["gh run download\nAPK (~30-60 MB)"]
    D --> E["adb install -r\non Realme / OPPO"]
    E --> F["Launch & Collect\nadb logcat + Diagnostics"]
    F --> G["Fix & Push\nNext Iteration"]
```

### Copy-Paste ADB & `gh` Commands

#### 1. Trigger / Monitor CI & Download Debug APK
```bash
git push
gh run watch
rm -rf ./build-artifacts
gh run download --dir ./build-artifacts --pattern "*debug*"
ls -lh ./build-artifacts/**/*.apk
```

#### 2. Detect Connected Phone (USB Debugging)
```bash
adb devices -l
adb shell getprop ro.product.manufacturer
adb shell getprop ro.product.model
adb shell getprop ro.build.version.release
adb shell getprop ro.build.version.sdk
adb shell getprop ro.product.cpu.abi
```

#### 3. Wireless Debugging (Android 11+ / API 30+, same Wi-Fi)
```bash
# Phone: Settings -> Developer options -> Wireless debugging -> Pair with pairing code
adb pair <phone-ip>:<pair-port> <6-digit-code>
adb connect <phone-ip>:<connect-port>
adb devices -l
```

#### 4. Install / Reinstall Debug APK
```bash
# Note debug builds use applicationIdSuffix ".debug"
adb install -r ./build-artifacts/*/personal-media-hub-*-arm64-debug.apk
```

#### 5. Launch App
```bash
adb shell monkey -p dev.personal.mediahub.debug -c android.intent.category.LAUNCHER 1
```

#### 6. Collect Logs
```bash
adb logcat -c
adb logcat -v time | grep -E "dev.personal.mediahub|flutter|AndroidRuntime|MediaCodec"
```

#### 7. Inspect Memory & Frame Timing (Optional)
```bash
adb shell dumpsys meminfo dev.personal.mediahub.debug
adb shell dumpsys gfxinfo dev.personal.mediahub.debug
```

#### 8. Uninstall App
```bash
adb uninstall dev.personal.mediahub.debug
```

---

## 3. Emulator Policy
- Emulators are **not mandatory** and **not installed** on the MacBook or CI pipeline.
- CI validates static analysis, code generation, unit/widget tests, APK packaging, and ELF alignment.
- **Actual media playback, HDR rendering, ColorOS background behavior, codec decoding, and casting must always be validated on the physical Realme/OPPO smartphone.**
