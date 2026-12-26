# API & Google Cloud Configuration Guide

> **Security Rule:** NEVER commit real OAuth Client IDs tied to private projects, API keys, keystore files, `.jks`, `keystore.properties`, or `google-services.json` (if used) to a public repository. Keep configuration in local ignored files or GitHub Actions Secrets.

---

## 1. Identifiers (Placeholders — Finalize Before Phase 2 Scaffold)

| Key | Placeholder | Where Used |
| :--- | :--- | :--- |
| Android `applicationId` | `dev.personal.mediahub` | `android/app/build.gradle.kts`, Google Cloud OAuth Android client |
| Debug suffix | `.debug` (`dev.personal.mediahub.debug`) | Separate OAuth Android client SHA-1 for debug builds |
| App name | `Personal Media Hub` | Manifest, OAuth consent screen |
| Cast Receiver ID | `CastMediaControlIntent.DEFAULT_MEDIA_RECEIVER_APPLICATION_ID` (`CC1AD845`) | `CastOptionsProvider` (free, no registration needed for Default Receiver!) |

---

## 2. Google Cloud Project Setup (Required for Phase 5)

1. Go to [Google Cloud Console](https://console.cloud.google.com/) and create a personal project (e.g., `personal-media-hub`).
2. **Enable APIs** under *APIs & Services → Library*:
   - **Google Drive API** (`drive.googleapis.com`)
   - **YouTube Data API v3** (`youtube.googleapis.com`)
3. **Configure OAuth Consent Screen** (*Google Auth platform / OAuth consent screen*):
   - User Type: **External** (unless using a Google Workspace account for Internal).
   - Publishing Status: **Testing** (add your personal Gmail under **Test users**; note 7-day refresh token expiry while in Testing).
   - Add Scopes (minimal):
     - `https://www.googleapis.com/auth/drive.file` (non-sensitive)
     - `https://www.googleapis.com/auth/youtube.upload`
     - *(Optional, only if managing videos/playlists/privacy)* `https://www.googleapis.com/auth/youtube`
4. **Create OAuth 2.0 Client ID (Android — NO client secret):**
   - Application type: **Android**
   - Package name: `dev.personal.mediahub` (and a second client for `dev.personal.mediahub.debug` if using `applicationIdSuffix`)
   - SHA-1 certificate fingerprint:
     ```bash
     # Debug keystore SHA-1 (local or CI keystore)
     keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android -keypass android | grep SHA1

     # Release keystore SHA-1
     keytool -list -v -keystore /path/to/release.jks -alias <alias> | grep SHA1
     ```
5. **Copy Client ID** (public Android OAuth client identifier) into gitignored `android/local.properties` or GitHub Actions secret `GOOGLE_OAUTH_ANDROID_CLIENT_ID` — injected via Gradle `BuildConfig` / manifest placeholder.

---

## 3. GitHub Actions Secrets (For Cloud CI Builds)

| Secret Name | Purpose | Required When |
| :--- | :--- | :--- |
| `ANDROID_KEYSTORE_BASE64` | Base64-encoded release `.jks` (optional; debug builds work without it) | Phase 8 release signing |
| `ANDROID_KEYSTORE_PASSWORD` | Release keystore password | Phase 8 |
| `ANDROID_KEY_ALIAS` | Release key alias | Phase 8 |
| `ANDROID_KEY_PASSWORD` | Release key password | Phase 8 |
| `GOOGLE_OAUTH_CLIENT_ID` | Android OAuth client identifier (if injected at build time) | Phase 5 |

---

## 4. Network Security Configuration (`network_security_config.xml`)

- **Default:** `cleartextTrafficPermitted="false"` globally (all Google API traffic is HTTPS TLS 1.2+).
- **Scoped LAN exception for Cast / DLNA only:** allow cleartext HTTP **only** to private RFC 1918 IPv4 ranges (`192.168.0.0/16`, `10.0.0.0/8`, `172.16.0.0/12`) — or bind via local HTTPS where receiver supports it — while serving ephemeral token-protected URLs. Note Android `domain-config` matches hostnames/IP literals; handle LAN server sockets cleanly in Kotlin and avoid blanket `usesCleartextTraffic="true"`.

---

## 5. Quotas & Limits Reference

- **Google Drive API v3:** Check current project quotas in Cloud Console; resumable uploads use chunk multiples of 256 KiB.
- **YouTube Data API v3 (June 2026 structure):**
  - `videos.insert`: **100 calls/day** isolated bucket (1 unit/call).
  - `search.list`: **100 calls/day** isolated bucket (1 unit/call).
  - General endpoints: **10,000 units/day** shared pool.
  - Custom video thumbnails require a **phone-verified YouTube channel**.
