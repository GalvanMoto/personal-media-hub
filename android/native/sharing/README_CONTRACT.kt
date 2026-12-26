package dev.personal.mediahub.sharing

/**
 * Phase 1 architectural contract ONLY.
 * Phase 6 will implement Android Sharesheet (`ACTION_SEND` / `ACTION_SEND_MULTIPLE`)
 * using `content://` URIs, preserved filenames/MIME types, and temporary read grants.
 */
interface SharingContract {
    val moduleName: String
}
