package dev.personal.mediahub.storage

/**
 * Phase 1 architectural contract ONLY.
 * Phase 3/4 will convert this module into a Gradle Android Library handling
 * MediaStore incremental scanning (`GENERATION_MODIFIED`), SAF tree grants,
 * thumbnail caching, EXIF inspection, and lossless image optimization.
 */
interface MediaIndexContract {
    val moduleName: String
}
