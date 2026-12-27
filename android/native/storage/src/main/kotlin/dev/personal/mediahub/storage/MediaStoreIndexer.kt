package dev.personal.mediahub.storage

import android.content.ContentUris
import android.content.Context
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

interface ScanEventListener {
    fun onEvent(payload: Map<String, Any?>)
}

/**
 * Real Android MediaStore indexer supporting Videos, Audio, and Images.
 * Streams bounded batches (never loads the entire media library into memory),
 * reports real cursor progress, supports incremental GENERATION_MODIFIED cursors,
 * and allows clean cancellation.
 */
class MediaStoreIndexer(
    private val context: Context,
    private val listener: ScanEventListener,
    private val onProgressNotify: (scanned: Int, total: Int, label: String) -> Unit,
    private val onCompleteNotify: (videos: Int, audio: Int, images: Int) -> Unit,
    private val onErrorNotify: (message: String) -> Unit,
) {
    private val executor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())
    private val cancelFlag = AtomicBoolean(false)
    private val running = AtomicBoolean(false)

    companion object {
        private const val BATCH_SIZE = 250

        /** Address and type of every photo and video that may be read, newest first. */
        fun newestPictures(
            context: Context,
            images: Boolean,
            videos: Boolean,
        ): List<Pair<String, String>> {
            val found = ArrayList<Triple<Long, String, String>>()
            fun collect(uri: Uri, type: String) {
                context.contentResolver.query(
                    uri,
                    arrayOf(MediaStore.MediaColumns._ID, MediaStore.MediaColumns.DATE_MODIFIED),
                    null,
                    null,
                    null,
                )?.use { cursor ->
                    while (cursor.moveToNext()) {
                        val address = ContentUris.withAppendedId(uri, cursor.getLong(0)).toString()
                        found.add(Triple(cursor.getLong(1), address, type))
                    }
                }
            }
            if (images) runCatching { collect(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, "image") }
            if (videos) runCatching { collect(MediaStore.Video.Media.EXTERNAL_CONTENT_URI, "video") }
            return found.sortedByDescending { it.first }.map { it.second to it.third }
        }
    }

    fun startScan(
        canReadVideo: Boolean,
        canReadAudio: Boolean,
        canReadImages: Boolean,
        notifyProgress: Boolean,
        lastVideoGen: Long?,
        lastAudioGen: Long?,
        lastImageGen: Long?,
    ) {
        if (!running.compareAndSet(false, true)) return
        cancelFlag.set(false)

        executor.execute {
            try {
                val startedAt = System.currentTimeMillis()
                val videoTotal = if (canReadVideo) countRows(MediaStore.Video.Media.EXTERNAL_CONTENT_URI) else 0
                val audioTotal = if (canReadAudio) countRows(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, isMusicOnly = true) else 0
                val imageTotal = if (canReadImages) countRows(MediaStore.Images.Media.EXTERNAL_CONTENT_URI) else 0
                val grandTotal = videoTotal + audioTotal + imageTotal

                emit(
                    mapOf(
                        "type" to "started",
                        "total" to grandTotal,
                        "startedAtMs" to startedAt,
                    ),
                )
                if (notifyProgress) onProgressNotify(0, grandTotal, "Starting scan…")

                var scannedTotal = 0
                var videoCount = 0
                var audioCount = 0
                var imageCount = 0
                var maxVideoGen = lastVideoGen ?: 0L
                var maxAudioGen = lastAudioGen ?: 0L
                var maxImageGen = lastImageGen ?: 0L

                val presentVideoUris = ArrayList<String>()
                val presentAudioUris = ArrayList<String>()
                val presentImageUris = ArrayList<String>()

                if (canReadVideo && !cancelFlag.get()) {
                    val res = scanVideos(
                        notifyProgress = notifyProgress,
                        baseScanned = scannedTotal,
                        grandTotal = grandTotal,
                        lastGen = lastVideoGen,
                        presentUris = presentVideoUris,
                    )
                    videoCount = res.count
                    maxVideoGen = maxOf(maxVideoGen, res.maxGen)
                    scannedTotal += res.scanned
                }

                if (canReadAudio && !cancelFlag.get()) {
                    val res = scanAudio(
                        notifyProgress = notifyProgress,
                        baseScanned = scannedTotal,
                        grandTotal = grandTotal,
                        lastGen = lastAudioGen,
                        presentUris = presentAudioUris,
                    )
                    audioCount = res.count
                    maxAudioGen = maxOf(maxAudioGen, res.maxGen)
                    scannedTotal += res.scanned
                }

                if (canReadImages && !cancelFlag.get()) {
                    val res = scanImages(
                        notifyProgress = notifyProgress,
                        baseScanned = scannedTotal,
                        grandTotal = grandTotal,
                        lastGen = lastImageGen,
                        presentUris = presentImageUris,
                    )
                    imageCount = res.count
                    maxImageGen = maxOf(maxImageGen, res.maxGen)
                    scannedTotal += res.scanned
                }

                if (cancelFlag.get()) {
                    finish(mapOf("type" to "cancelled"))
                } else {
                    if (notifyProgress) onCompleteNotify(videoCount, audioCount, imageCount)
                    finish(
                        mapOf(
                            "type" to "completed",
                            "completedAtMs" to System.currentTimeMillis(),
                            "videos" to videoCount,
                            "audio" to audioCount,
                            "images" to imageCount,
                            "maxVideoGen" to maxVideoGen,
                            "maxAudioGen" to maxAudioGen,
                            "maxImageGen" to maxImageGen,
                            "canReconcileVideo" to canReadVideo,
                            "canReconcileAudio" to canReadAudio,
                            "canReconcileImages" to canReadImages,
                            "presentVideoUris" to presentVideoUris,
                            "presentAudioUris" to presentAudioUris,
                            "presentImageUris" to presentImageUris,
                        ),
                    )
                }
            } catch (e: SecurityException) {
                val msg = e.message ?: "Media permission was revoked during scan."
                finish(mapOf("type" to "error", "message" to msg))
                if (notifyProgress) onErrorNotify(msg)
            } catch (e: Throwable) {
                val msg = e.message ?: "Unexpected MediaStore indexing failure."
                finish(mapOf("type" to "error", "message" to msg))
                if (notifyProgress) onErrorNotify(msg)
            }
        }
    }

    fun cancel() {
        cancelFlag.set(true)
    }

    fun shutdown() {
        cancelFlag.set(true)
        executor.shutdownNow()
    }

    private data class ScanResult(val count: Int, val scanned: Int, val maxGen: Long)

    private fun countRows(uri: Uri, isMusicOnly: Boolean = false): Int {
        val selection = if (isMusicOnly) "${MediaStore.Audio.Media.IS_MUSIC} != 0" else null
        return runCatching {
            context.contentResolver.query(uri, arrayOf(MediaStore.MediaColumns._ID), selection, null, null)?.use {
                it.count
            } ?: 0
        }.getOrDefault(0)
    }

    private fun scanVideos(
        notifyProgress: Boolean,
        baseScanned: Int,
        grandTotal: Int,
        lastGen: Long?,
        presentUris: MutableList<String>,
    ): ScanResult {
        val projection = buildList {
            add(MediaStore.Video.Media._ID)
            add(MediaStore.Video.Media.DISPLAY_NAME)
            add(MediaStore.Video.Media.MIME_TYPE)
            add(MediaStore.Video.Media.SIZE)
            add(MediaStore.Video.Media.DURATION)
            add(MediaStore.Video.Media.WIDTH)
            add(MediaStore.Video.Media.HEIGHT)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                add(MediaStore.MediaColumns.ORIENTATION)
            }
            add(MediaStore.Video.Media.DATE_ADDED)
            add(MediaStore.Video.Media.DATE_MODIFIED)
            add(MediaStore.Video.Media.BUCKET_ID)
            add(MediaStore.Video.Media.BUCKET_DISPLAY_NAME)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                add(MediaStore.Video.Media.RELATIVE_PATH)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                add(MediaStore.Video.Media.GENERATION_MODIFIED)
            }
        }.toTypedArray()

        val uri = MediaStore.Video.Media.EXTERNAL_CONTENT_URI
        var maxGen = lastGen ?: 0L
        var totalSeen = 0
        val batch = ArrayList<Map<String, Any?>>(BATCH_SIZE)

        context.contentResolver.query(
            uri,
            projection,
            null,
            null,
            "${MediaStore.Video.Media.DATE_MODIFIED} DESC",
        )?.use { cursor ->
            val idIdx = cursor.getColumnIndexOrThrow(MediaStore.Video.Media._ID)
            val nameIdx = cursor.getColumnIndex(MediaStore.Video.Media.DISPLAY_NAME)
            val mimeIdx = cursor.getColumnIndex(MediaStore.Video.Media.MIME_TYPE)
            val sizeIdx = cursor.getColumnIndex(MediaStore.Video.Media.SIZE)
            val durIdx = cursor.getColumnIndex(MediaStore.Video.Media.DURATION)
            val wIdx = cursor.getColumnIndex(MediaStore.Video.Media.WIDTH)
            val hIdx = cursor.getColumnIndex(MediaStore.Video.Media.HEIGHT)
            val turnIdx = cursor.getColumnIndex("orientation")
            val addedIdx = cursor.getColumnIndex(MediaStore.Video.Media.DATE_ADDED)
            val modIdx = cursor.getColumnIndex(MediaStore.Video.Media.DATE_MODIFIED)
            val bucketIdIdx = cursor.getColumnIndex(MediaStore.Video.Media.BUCKET_ID)
            val bucketNameIdx = cursor.getColumnIndex(MediaStore.Video.Media.BUCKET_DISPLAY_NAME)
            val relPathIdx = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                cursor.getColumnIndex(MediaStore.Video.Media.RELATIVE_PATH)
            } else {
                -1
            }
            val genIdx = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                cursor.getColumnIndex(MediaStore.Video.Media.GENERATION_MODIFIED)
            } else {
                -1
            }

            while (cursor.moveToNext() && !cancelFlag.get()) {
                val id = cursor.getLong(idIdx)
                val contentUri = ContentUris.withAppendedId(uri, id).toString()
                presentUris.add(contentUri)
                totalSeen++

                val gen = if (genIdx >= 0 && !cursor.isNull(genIdx)) cursor.getLong(genIdx) else 0L
                if (gen > maxGen) maxGen = gen
                if (lastGen != null && genIdx >= 0 && gen <= lastGen && gen > 0L) {
                    continue
                }

                val size = shownSize(
                    cursor.safeNullableInt(wIdx),
                    cursor.safeNullableInt(hIdx),
                    cursor.safeNullableInt(turnIdx),
                )
                val displayName = cursor.safeString(nameIdx) ?: "video_$id"
                val title = titleFromFileName(displayName)
                val bucketName = cursor.safeString(bucketNameIdx) ?: "Videos"
                val relPath = cursor.safeString(relPathIdx) ?: bucketName
                val bucketId = cursor.safeString(bucketIdIdx) ?: bucketName

                batch.add(
                    mapOf(
                        "mediaType" to "video",
                        "contentUri" to contentUri,
                        "mediaStoreId" to id,
                        "displayName" to displayName,
                        "title" to title,
                        "mimeType" to (cursor.safeString(mimeIdx) ?: "video/*"),
                        "sizeBytes" to cursor.safeLong(sizeIdx),
                        "durationMs" to cursor.safeNullableLong(durIdx),
                        "widthPx" to size.first,
                        "heightPx" to size.second,
                        "dateAddedMs" to cursor.safeLong(addedIdx) * 1000L,
                        "dateModifiedMs" to cursor.safeLong(modIdx) * 1000L,
                        "generationModified" to (if (gen > 0L) gen else null),
                        "folderUri" to "mediastore://video/$bucketId",
                        "folderName" to bucketName,
                        "relativePath" to relPath,
                    ),
                )

                if (batch.size >= BATCH_SIZE) {
                    emitBatch(batch, baseScanned + totalSeen, grandTotal, "Videos", notifyProgress)
                    batch.clear()
                }
            }
        }

        if (batch.isNotEmpty() && !cancelFlag.get()) {
            emitBatch(batch, baseScanned + totalSeen, grandTotal, "Videos", notifyProgress)
        }
        return ScanResult(count = presentUris.size, scanned = totalSeen, maxGen = maxGen)
    }

    private fun scanAudio(
        notifyProgress: Boolean,
        baseScanned: Int,
        grandTotal: Int,
        lastGen: Long?,
        presentUris: MutableList<String>,
    ): ScanResult {
        val projection = audioProjection(Build.VERSION.SDK_INT)

        val uri = MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
        var maxGen = lastGen ?: 0L
        var totalSeen = 0
        val batch = ArrayList<Map<String, Any?>>(BATCH_SIZE)

        context.contentResolver.query(
            uri,
            projection,
            "${MediaStore.Audio.Media.IS_MUSIC} != 0",
            null,
            "${MediaStore.Audio.Media.DATE_MODIFIED} DESC",
        )?.use { cursor ->
            val idIdx = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media._ID)
            val nameIdx = cursor.getColumnIndex(MediaStore.Audio.Media.DISPLAY_NAME)
            val titleIdx = cursor.getColumnIndex(MediaStore.Audio.Media.TITLE)
            val mimeIdx = cursor.getColumnIndex(MediaStore.Audio.Media.MIME_TYPE)
            val sizeIdx = cursor.getColumnIndex(MediaStore.Audio.Media.SIZE)
            val durIdx = cursor.getColumnIndex(MediaStore.Audio.Media.DURATION)
            val artistIdx = cursor.getColumnIndex(MediaStore.Audio.Media.ARTIST)
            val albumIdx = cursor.getColumnIndex(MediaStore.Audio.Media.ALBUM)
            val albumIdIdx = cursor.getColumnIndex(MediaStore.Audio.Media.ALBUM_ID)
            val yearIdx = cursor.getColumnIndex(MediaStore.Audio.Media.YEAR)
            val trackIdx = cursor.getColumnIndex(MediaStore.Audio.Media.TRACK)
            val addedIdx = cursor.getColumnIndex(MediaStore.Audio.Media.DATE_ADDED)
            val modIdx = cursor.getColumnIndex(MediaStore.Audio.Media.DATE_MODIFIED)
            val bucketIdIdx = cursor.getColumnIndex(MediaStore.Audio.Media.BUCKET_ID)
            val bucketNameIdx = cursor.getColumnIndex(MediaStore.Audio.Media.BUCKET_DISPLAY_NAME)
            val relPathIdx = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                cursor.getColumnIndex(MediaStore.Audio.Media.RELATIVE_PATH)
            } else {
                -1
            }
            @Suppress("DEPRECATION")
            val dataIdx = cursor.getColumnIndex(MediaStore.Audio.Media.DATA)
            val genreIdx = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                cursor.getColumnIndex(MediaStore.Audio.Media.GENRE)
            } else {
                -1
            }
            val genIdx = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                cursor.getColumnIndex(MediaStore.Audio.Media.GENERATION_MODIFIED)
            } else {
                -1
            }

            while (cursor.moveToNext() && !cancelFlag.get()) {
                val id = cursor.getLong(idIdx)
                val contentUri = ContentUris.withAppendedId(uri, id).toString()
                presentUris.add(contentUri)
                totalSeen++

                val gen = if (genIdx >= 0 && !cursor.isNull(genIdx)) cursor.getLong(genIdx) else 0L
                if (gen > maxGen) maxGen = gen
                if (lastGen != null && genIdx >= 0 && gen <= lastGen && gen > 0L) {
                    continue
                }

                val displayName = cursor.safeString(nameIdx) ?: "audio_$id"
                val title = cursor.safeString(titleIdx)?.takeIf { it.isNotBlank() }
                    ?: displayName.substringBeforeLast('.')
                val artistRaw = cursor.safeString(artistIdx)
                val artist = artistRaw?.takeIf { it.isNotBlank() && it != "<unknown>" }
                val albumRaw = cursor.safeString(albumIdx)
                val album = albumRaw?.takeIf { it.isNotBlank() && it != "<unknown>" }
                val albumId = cursor.safeNullableLong(albumIdIdx)
                val legacyFolder = cursor.safeString(dataIdx)?.let(::legacyAudioFolder)
                val bucketName = cursor.safeString(bucketNameIdx) ?: legacyFolder?.name ?: "Music"
                val relPath = cursor.safeString(relPathIdx) ?: bucketName
                val bucketId = cursor.safeString(bucketIdIdx) ?: legacyFolder?.bucketId ?: bucketName

                batch.add(
                    mapOf(
                        "mediaType" to "audio",
                        "contentUri" to contentUri,
                        "mediaStoreId" to id,
                        "displayName" to displayName,
                        "title" to title,
                        "mimeType" to (cursor.safeString(mimeIdx) ?: "audio/*"),
                        "sizeBytes" to cursor.safeLong(sizeIdx),
                        "durationMs" to cursor.safeNullableLong(durIdx),
                        "dateAddedMs" to cursor.safeLong(addedIdx) * 1000L,
                        "dateModifiedMs" to cursor.safeLong(modIdx) * 1000L,
                        "generationModified" to (if (gen > 0L) gen else null),
                        "folderUri" to "mediastore://audio/$bucketId",
                        "folderName" to bucketName,
                        "relativePath" to relPath,
                        "artist" to artist,
                        "album" to album,
                        "albumId" to albumId,
                        "genre" to cursor.safeString(genreIdx)?.takeIf { it.isNotBlank() },
                        "releaseYear" to cursor.safeNullableInt(yearIdx)?.takeIf { it > 0 },
                        "trackNumber" to cursor.safeNullableInt(trackIdx)?.takeIf { it > 0 },
                    ),
                )

                if (batch.size >= BATCH_SIZE) {
                    emitBatch(batch, baseScanned + totalSeen, grandTotal, "Audio", notifyProgress)
                    batch.clear()
                }
            }
        }

        if (batch.isNotEmpty() && !cancelFlag.get()) {
            emitBatch(batch, baseScanned + totalSeen, grandTotal, "Audio", notifyProgress)
        }
        return ScanResult(count = presentUris.size, scanned = totalSeen, maxGen = maxGen)
    }

    private fun scanImages(
        notifyProgress: Boolean,
        baseScanned: Int,
        grandTotal: Int,
        lastGen: Long?,
        presentUris: MutableList<String>,
    ): ScanResult {
        val projection = buildList {
            add(MediaStore.Images.Media._ID)
            add(MediaStore.Images.Media.DISPLAY_NAME)
            add(MediaStore.Images.Media.MIME_TYPE)
            add(MediaStore.Images.Media.SIZE)
            add(MediaStore.Images.Media.WIDTH)
            add(MediaStore.Images.Media.HEIGHT)
            add(MediaStore.Images.Media.ORIENTATION)
            add(MediaStore.Images.Media.DATE_ADDED)
            add(MediaStore.Images.Media.DATE_MODIFIED)
            add(MediaStore.Images.Media.BUCKET_ID)
            add(MediaStore.Images.Media.BUCKET_DISPLAY_NAME)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                add(MediaStore.Images.Media.RELATIVE_PATH)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                add(MediaStore.Images.Media.GENERATION_MODIFIED)
            }
        }.toTypedArray()

        val uri = MediaStore.Images.Media.EXTERNAL_CONTENT_URI
        var maxGen = lastGen ?: 0L
        var totalSeen = 0
        val batch = ArrayList<Map<String, Any?>>(BATCH_SIZE)

        context.contentResolver.query(
            uri,
            projection,
            null,
            null,
            "${MediaStore.Images.Media.DATE_MODIFIED} DESC",
        )?.use { cursor ->
            val idIdx = cursor.getColumnIndexOrThrow(MediaStore.Images.Media._ID)
            val nameIdx = cursor.getColumnIndex(MediaStore.Images.Media.DISPLAY_NAME)
            val mimeIdx = cursor.getColumnIndex(MediaStore.Images.Media.MIME_TYPE)
            val sizeIdx = cursor.getColumnIndex(MediaStore.Images.Media.SIZE)
            val wIdx = cursor.getColumnIndex(MediaStore.Images.Media.WIDTH)
            val hIdx = cursor.getColumnIndex(MediaStore.Images.Media.HEIGHT)
            val turnIdx = cursor.getColumnIndex(MediaStore.Images.Media.ORIENTATION)
            val addedIdx = cursor.getColumnIndex(MediaStore.Images.Media.DATE_ADDED)
            val modIdx = cursor.getColumnIndex(MediaStore.Images.Media.DATE_MODIFIED)
            val bucketIdIdx = cursor.getColumnIndex(MediaStore.Images.Media.BUCKET_ID)
            val bucketNameIdx = cursor.getColumnIndex(MediaStore.Images.Media.BUCKET_DISPLAY_NAME)
            val relPathIdx = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                cursor.getColumnIndex(MediaStore.Images.Media.RELATIVE_PATH)
            } else {
                -1
            }
            val genIdx = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                cursor.getColumnIndex(MediaStore.Images.Media.GENERATION_MODIFIED)
            } else {
                -1
            }

            while (cursor.moveToNext() && !cancelFlag.get()) {
                val id = cursor.getLong(idIdx)
                val contentUri = ContentUris.withAppendedId(uri, id).toString()
                presentUris.add(contentUri)
                totalSeen++

                val gen = if (genIdx >= 0 && !cursor.isNull(genIdx)) cursor.getLong(genIdx) else 0L
                if (gen > maxGen) maxGen = gen
                if (lastGen != null && genIdx >= 0 && gen <= lastGen && gen > 0L) {
                    continue
                }

                val size = shownSize(
                    cursor.safeNullableInt(wIdx),
                    cursor.safeNullableInt(hIdx),
                    cursor.safeNullableInt(turnIdx),
                )
                val displayName = cursor.safeString(nameIdx) ?: "image_$id"
                val title = titleFromFileName(displayName)
                val bucketName = cursor.safeString(bucketNameIdx) ?: "Photos"
                val relPath = cursor.safeString(relPathIdx) ?: bucketName
                val bucketId = cursor.safeString(bucketIdIdx) ?: bucketName

                batch.add(
                    mapOf(
                        "mediaType" to "image",
                        "contentUri" to contentUri,
                        "mediaStoreId" to id,
                        "displayName" to displayName,
                        "title" to title,
                        "mimeType" to (cursor.safeString(mimeIdx) ?: "image/*"),
                        "sizeBytes" to cursor.safeLong(sizeIdx),
                        "widthPx" to size.first,
                        "heightPx" to size.second,
                        "dateAddedMs" to cursor.safeLong(addedIdx) * 1000L,
                        "dateModifiedMs" to cursor.safeLong(modIdx) * 1000L,
                        "generationModified" to (if (gen > 0L) gen else null),
                        "folderUri" to "mediastore://image/$bucketId",
                        "folderName" to bucketName,
                        "relativePath" to relPath,
                    ),
                )

                if (batch.size >= BATCH_SIZE) {
                    emitBatch(batch, baseScanned + totalSeen, grandTotal, "Photos", notifyProgress)
                    batch.clear()
                }
            }
        }

        if (batch.isNotEmpty() && !cancelFlag.get()) {
            emitBatch(batch, baseScanned + totalSeen, grandTotal, "Photos", notifyProgress)
        }
        return ScanResult(count = presentUris.size, scanned = totalSeen, maxGen = maxGen)
    }

    private fun emitBatch(
        batch: List<Map<String, Any?>>,
        scanned: Int,
        total: Int,
        label: String,
        notifyProgress: Boolean,
    ) {
        val snapshot = ArrayList(batch)
        emit(
            mapOf(
                "type" to "batch",
                "items" to snapshot,
                "scanned" to scanned,
                "total" to total,
                "phase" to label,
            ),
        )
        if (notifyProgress) onProgressNotify(scanned, total, label)
    }

    /** Accepts new scans before announcing the end, so an immediate rescan is never dropped. */
    private fun finish(payload: Map<String, Any?>) {
        running.set(false)
        emit(payload)
    }

    private fun emit(payload: Map<String, Any?>) {
        mainHandler.post { listener.onEvent(payload) }
    }

    private fun android.database.Cursor.safeString(idx: Int): String? =
        if (idx >= 0 && !isNull(idx)) getString(idx) else null

    private fun android.database.Cursor.safeLong(idx: Int): Long =
        if (idx >= 0 && !isNull(idx)) getLong(idx) else 0L

    private fun android.database.Cursor.safeNullableLong(idx: Int): Long? =
        if (idx >= 0 && !isNull(idx)) getLong(idx) else null

    private fun android.database.Cursor.safeNullableInt(idx: Int): Int? =
        if (idx >= 0 && !isNull(idx)) getInt(idx) else null
}
