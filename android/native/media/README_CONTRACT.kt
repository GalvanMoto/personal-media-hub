package dev.personal.mediahub.media

/**
 * Phase 1 architectural contract ONLY (no playback engine implementation yet).
 *
 * Planned Phase 3 primary implementation: `Media3PlaybackEngine` (AndroidX Media3 / ExoPlayer).
 * Planned optional future fallback: `LibVlcPlaybackEngine` (LGPL-2.1+ secondary engine).
 */
interface PlaybackEngine {
    val engineId: String
    fun release()
}
