package dev.personal.mediahub.background

/**
 * Phase 1 architectural contract ONLY.
 * Phase 3/5 will implement Media3 `MediaLibraryService` (background audio + Android Auto)
 * and WorkManager resumable upload runners (Google Drive / YouTube) here.
 */
interface BackgroundTaskContract {
    val componentName: String
}
