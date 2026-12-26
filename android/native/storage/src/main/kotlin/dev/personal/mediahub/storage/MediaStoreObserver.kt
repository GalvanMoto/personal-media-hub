package dev.personal.mediahub.storage

import android.content.Context
import android.database.ContentObserver
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore

/**
 * Real-time debounced MediaStore change observer using Android ContentObserver.
 * Coalesces bursts of file creations/edits/deletes over 1.5s before alerting Flutter.
 * Zero fake polling timers.
 */
class MediaStoreObserver(
    private val context: Context,
    private val onDebouncedChange: (Set<String>) -> Unit,
) {
    private val handler = Handler(Looper.getMainLooper())
    private val pendingTypes = linkedSetOf<String>()
    private var registered = false

    private val dispatchRunnable = Runnable {
        if (pendingTypes.isEmpty()) return@Runnable
        val snapshot = pendingTypes.toSet()
        pendingTypes.clear()
        onDebouncedChange(snapshot)
    }

    private val videoObserver = createObserver("video")
    private val audioObserver = createObserver("audio")
    private val imageObserver = createObserver("image")

    fun start() {
        if (registered) return
        val cr = context.contentResolver
        cr.registerContentObserver(MediaStore.Video.Media.EXTERNAL_CONTENT_URI, true, videoObserver)
        cr.registerContentObserver(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, true, audioObserver)
        cr.registerContentObserver(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, true, imageObserver)
        registered = true
    }

    fun stop() {
        if (!registered) return
        handler.removeCallbacks(dispatchRunnable)
        pendingTypes.clear()
        val cr = context.contentResolver
        runCatching { cr.unregisterContentObserver(videoObserver) }
        runCatching { cr.unregisterContentObserver(audioObserver) }
        runCatching { cr.unregisterContentObserver(imageObserver) }
        registered = false
    }

    private fun createObserver(type: String): ContentObserver = object : ContentObserver(handler) {
        override fun onChange(selfChange: Boolean, uri: Uri?) {
            pendingTypes.add(type)
            handler.removeCallbacks(dispatchRunnable)
            handler.postDelayed(dispatchRunnable, 1500L)
        }
    }
}
