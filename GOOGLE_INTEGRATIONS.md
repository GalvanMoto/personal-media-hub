# Google Integrations Architecture (Drive & YouTube)

> **Privacy Guarantee:** Local playback works with **zero Google account**. Google OAuth is strictly opt-in per module (Drive / YouTube), uses minimum scopes, stores tokens inside **Android Keystore + Google Tink + Jetpack DataStore**, and provides one-tap disconnect + token revocation.

---

## 1. OAuth 2.0 & Secure Token Architecture

### Authentication Flow
- Use **Google Identity / AppAuth Android** (`Authorization Code Flow + PKCE`) or Android **Credential Manager / Google Sign-In authorization API (`AuthorizationClient`)** for incremental per-module scopes — **never** embed an OAuth `client_secret` inside the Android APK (installed Android OAuth clients are public clients identified by `package name + SHA-1 signing certificate`!).
- **Incremental Scopes:**
  - Request Drive scope **only** when user taps **Connect Google Drive**.
  - Request YouTube scope **only** when user taps **Connect YouTube**.
- **Token Storage (NO `EncryptedSharedPreferences`!):**
  - `androidx.security:security-crypto` (`EncryptedSharedPreferences`) is **deprecated** due to synchronous main-thread I/O and OEM `AEADBadTagException` corruption bugs.
  - Use **`androidx.datastore:datastore` + Google Tink (`datastore-tink` / `AeadSerializer`)** with a master key wrapped in **Android Keystore** (TEE/StrongBox when available) and a safe `CorruptionException` handler that cleanly prompts re-auth rather than crash-looping.
- **Disconnect Flow:**
  1. Cancel queued/active Drive or YouTube WorkManager jobs for that account.
  2. Call Google OAuth token revocation endpoint (`https://oauth2.googleapis.com/revoke`).
  3. Zero/delete Tink DataStore entry and cached session URIs (local media files remain untouched).

### Important Personal-App OAuth Mode Note
- **Testing mode:** Up to 100 listed test users, no Google verification required — **HOWEVER, Google expires refresh tokens after 7 days** in External + Testing mode! Show a clear, non-annoying "Session expired — reconnect Google account" banner when `invalid_grant` occurs.
- **In Production mode:** Using **only non-sensitive scopes** (`drive.file`) avoids restricted-scope verification/CASA audits. Adding sensitive/restricted scopes (`drive.readonly`, `drive`, `youtube*`) triggers Google OAuth verification (and YouTube API Compliance Audit for broad public distribution).

---

## 2. Google Drive API v3 Integration

### Scope Strategy
| Scope | Classification | Capability | Recommendation |
| :--- | :--- | :--- | :--- |
| `https://www.googleapis.com/auth/drive.file` | **Non-sensitive** | Create/read/write/delete **only** files & folders created by this app or explicitly selected by user | **DEFAULT — avoids sensitive/restricted review & CASA audit** |
| `https://www.googleapis.com/auth/drive.readonly` | Sensitive | Read arbitrary pre-existing Drive files/folders | Optional opt-in only if user explicitly needs full-Drive read browsing |
| `https://www.googleapis.com/auth/drive` | **Restricted** | Full Drive access | **Avoid** (requires strict verification; paid CASA audit if backend-connected) |

### Image Optimize → Preview → Upload Pipeline
```mermaid
flowchart LR
    A["1. Select Local\nImage(s)"] --> B["2. Analyze Format,\nDimensions, EXIF & Size"]
    B --> C["3. Offer Lossless\nOptimization\n(PNG / WEBP_LOSSLESS /\njpegtran + opt. strip)"]
    C --> D["4. Before / After\nPreview & Savings\n(Original Never Overwritten)"]
    D --> E["5. Resumable Upload\n(uploadType=resumable)\nChunks: 8 MiB Wi-Fi / 2 MiB Cell"]
    E --> F["6. Save drive_file_id\n& Link in drive_items"]
```

### Resumable Upload Protocol
1. `POST https://www.googleapis.com/upload/drive/v3/files?uploadType=resumable` with JSON metadata (`name`, `parents`, `mimeType`).
2. Persist returned `Location` (`resumable_session_uri`) in `upload_tasks` table immediately.
3. Upload chunks via `PUT <sessionUri>` with `Content-Range: bytes START-END/TOTAL` (**chunk sizes must be multiples of 256 KiB**).
4. On retry / process restart: send `PUT <sessionUri>` with `Content-Range: bytes */TOTAL` to query exact committed byte offset from `308 Resume Incomplete` `Range` header — resume cleanly without re-uploading!
5. Clear `resumable_session_uri` upon HTTP `200`/`201` completion or session expiry (`404` → transparently restart job from byte 0).
6. Run inside **WorkManager** (`NetworkType.CONNECTED` or user-selected `UNMETERED`), keeping Android 15/16 `dataSync` foreground-service 6-hour/24h limits in mind (gracefully pause & reschedule on timeout).

### Supported Drive Operations
- Browse folders (created by app or opened via picker), create folder, rename, delete (with explicit confirmation), search (`q=...` with proper query escaping), download image (save via MediaStore/SAF, never clobber existing filenames), storage quota via `about.get?fields=storageQuota`.

---

## 3. YouTube Data API v3 Integration

### Scope Strategy
| Scope | Purpose |
| :--- | :--- |
| `https://www.googleapis.com/auth/youtube.upload` | Primary minimum scope for uploading videos & thumbnails |
| `https://www.googleapis.com/auth/youtube` | Optional incremental scope — required **only** to list uploaded videos/playlists, edit metadata, or change privacy status |

### Mandatory Privacy Safety Guard (**PRIVATE Always**)
Enforced in **three independent layers**:
1. **Domain Model (Dart / Freezed):** `YouTubePrivacyStatus` defaults strictly to `YouTubePrivacyStatus.private`. No constructor/serialization fallback ever resolves to `public` or `unlisted`.
2. **UI Layer:** Upload sheet displays a prominent privacy badge (`PRIVATE — Only you can view`) before upload. Changing a video from `private` to `unlisted` or `public` (either before upload or later in history management) requires an **explicit confirmation dialog** explaining visibility.
3. **Native Uploader Payload Guard (Kotlin):** Rejects/aborts any `videos.insert` request lacking an explicit `status.privacyStatus` field, and asserts `privacyStatus == "private"` unless a transient confirmation flag accompanies the user-approved job record.

### Quota Structure (June 2026 Isolated Buckets)
> Older guides cite `1,600 units` per upload out of a 10,000-unit daily pool (~6 uploads/day). **As of June 2026**, Google separates key endpoints into isolated buckets:

| Endpoint / Bucket | Daily Default Quota | Cost |
| :--- | :--- | :--- |
| **`videos.insert` bucket** | **100 calls / day** | 1 unit / call |
| **`search.list` bucket** | **100 calls / day** | 1 unit / call |
| **General pool** (playlists, `videos.list`, `videos.update`, `thumbnails.set`, etc.) | **10,000 units / day** | Per-endpoint cost |

*Track approximate daily calls locally in `app_settings` and display quota warnings clearly when approaching limits or receiving HTTP `403 quotaExceeded`.*

### Resumable Video Upload Flow
1. `POST https://www.googleapis.com/upload/youtube/v3/videos?uploadType=resumable&part=snippet,status`
   - JSON body includes `snippet` (`title`, `description`, `tags`, `categoryId`) and `status.privacyStatus` (**default `"private"`**).
2. Store returned `Location` (`resumable_session_uri`) in `upload_tasks`.
3. Stream video file in **chunked `PUT`** requests directly from `ContentResolver.openInputStream(contentUri)` (never load multi-GB videos into RAM!). Multiples of 256 KiB (e.g., 8 MiB on Wi-Fi).
4. Optional post-upload actions on HTTP `200`/`201`:
   - `thumbnails.set` (if custom thumbnail chosen — note YouTube requires verified phone channel for custom thumbnails!).
   - `playlistItems.insert` (if target playlist selected).
   - Store `video_id`, `privacy_status`, and timestamp in `youtube_uploads`.
5. Support "Open in YouTube" via `https://youtu.be/<videoId>` (`ACTION_VIEW` intent).

### Unverified OAuth App & Policy Notes
- YouTube historically forced unverified API projects to lock uploads to private; Google later relaxed universal locking, **but** unverified apps remain capped at 100 test users in Testing mode and still require OAuth verification + YouTube API Compliance Audit for public production apps. Since Personal Media Hub is a **personal app defaulting strictly to PRIVATE**, Testing mode works out of the box (accounting for 7-day token expiry).
- **Prohibited:** Unauthorized downloading of YouTube videos is explicitly out of scope and marked `Blocked by Licensing/API` in [FEATURES.md](FEATURES.md).
