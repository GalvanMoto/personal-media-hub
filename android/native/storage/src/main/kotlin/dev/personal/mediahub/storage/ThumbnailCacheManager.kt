package dev.personal.mediahub.storage

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.ImageDecoder
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Build
import android.util.Size
import java.io.File
import java.io.FileOutputStream
import java.security.MessageDigest

/**
 * Disk-cached real thumbnail & downsampled photo preview generator.
 * Stores generated caches exclusively under `context.cacheDir` so app cache size
 * stays transparent and safely clearable without ever touching user media.
 */
class ThumbnailCacheManager(private val context: Context) {
    private val thumbDir = File(context.cacheDir, "pmh_thumbnails").apply { mkdirs() }
    private val previewDir = File(context.cacheDir, "pmh_previews").apply { mkdirs() }

    /** The thumbnail if it was made before. Never makes one, so it is quick for many files. */
    fun existingThumbnail(contentUri: String, mediaType: String, widthPx: Int, heightPx: Int): String? =
        thumbnailFile(contentUri, mediaType, widthPx, heightPx)
            .takeIf { it.length() > 0L }
            ?.absolutePath

    private fun thumbnailFile(contentUri: String, mediaType: String, w: Int, h: Int): File =
        File(thumbDir, "${sha256("$contentUri|$mediaType|$w|$h")}.jpg")

    fun getOrCreateThumbnail(
        contentUriString: String,
        mediaType: String,
        widthPx: Int,
        heightPx: Int,
    ): String? {
        val safeW = widthPx.coerceIn(64, 1024)
        val safeH = heightPx.coerceIn(64, 1024)
        val target = thumbnailFile(contentUriString, mediaType, safeW, safeH)
        if (target.exists() && target.length() > 0L) return target.absolutePath

        val uri = runCatching { Uri.parse(contentUriString) }.getOrNull() ?: return null
        val bitmap = when (mediaType) {
            "audio" -> decodeAudioArtwork(uri, safeW, safeH)
            "video" -> decodeThumbnail(uri, safeW, safeH, isVideo = true)
                ?.let { replaceBlackFrame(it, uri, safeW, safeH) }
            else -> decodeThumbnail(uri, safeW, safeH, isVideo = false)
        } ?: return null

        return writeJpeg(bitmap, target, quality = 82)
    }

    fun getOrCreateImagePreview(contentUriString: String, maxEdgePx: Int): String? {
        val safeEdge = maxEdgePx.coerceIn(512, 4096)
        val key = sha256("preview|$contentUriString|$safeEdge")
        val target = File(previewDir, "$key.jpg")
        if (target.exists() && target.length() > 0L) return target.absolutePath

        val uri = runCatching { Uri.parse(contentUriString) }.getOrNull() ?: return null
        val bitmap = runCatching {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                val source = ImageDecoder.createSource(context.contentResolver, uri)
                ImageDecoder.decodeBitmap(source) { decoder, info, _ ->
                    val w = info.size.width
                    val h = info.size.height
                    val longest = maxOf(w, h)
                    if (longest > safeEdge) {
                        val scale = safeEdge.toFloat() / longest.toFloat()
                        decoder.setTargetSize(
                            (w * scale).toInt().coerceAtLeast(1),
                            (h * scale).toInt().coerceAtLeast(1),
                        )
                    }
                    decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
                }
            } else {
                decodeDownsampledLegacy(uri, safeEdge)
            }
        }.getOrNull() ?: return null

        return writeJpeg(bitmap, target, quality = 90)
    }

    fun getCacheSizeBytes(): Long = folderSize(thumbDir) + folderSize(previewDir)

    fun clearCache() {
        thumbDir.listFiles()?.forEach { runCatching { it.deleteRecursively() } }
        previewDir.listFiles()?.forEach { runCatching { it.deleteRecursively() } }
    }

    private fun decodeThumbnail(uri: Uri, w: Int, h: Int, isVideo: Boolean): Bitmap? {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val loaded = runCatching {
                context.contentResolver.loadThumbnail(uri, Size(w, h), null)
            }.getOrNull()
            if (loaded != null) return loaded
        }

        if (isVideo) {
            return runCatching {
                val retriever = MediaMetadataRetriever()
                try {
                    retriever.setDataSource(context, uri)
                    retriever.frameAtTime
                } finally {
                    retriever.release()
                }
            }.getOrNull()
        }
        return runCatching { decodeDownsampledLegacy(uri, maxOf(w, h)) }.getOrNull()
    }

    /** Films often open on black, so later frames are tried before settling for one. */
    private fun replaceBlackFrame(first: Bitmap, uri: Uri, w: Int, h: Int): Bitmap {
        if (!isBlack(first)) return first
        val better = runCatching {
            val retriever = MediaMetadataRetriever()
            try {
                retriever.setDataSource(context, uri)
                val durationMs = retriever
                    .extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)
                    ?.toLongOrNull() ?: 0L
                fallbackFramePositions.firstNotNullOfOrNull { position ->
                    val frame = frameAt(retriever, (durationMs * 1000 * position).toLong(), w, h)
                    if (frame != null && isBlack(frame)) {
                        frame.recycle()
                        null
                    } else {
                        frame
                    }
                }
            } finally {
                retriever.release()
            }
        }.getOrNull() ?: return first
        first.recycle()
        return better
    }

    private fun frameAt(retriever: MediaMetadataRetriever, timeUs: Long, w: Int, h: Int): Bitmap? {
        val option = MediaMetadataRetriever.OPTION_CLOSEST_SYNC
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            retriever.getScaledFrameAtTime(timeUs, option, w, h)
        } else {
            retriever.getFrameAtTime(timeUs, option)
        }
    }

    private fun isBlack(bitmap: Bitmap): Boolean = runCatching {
        val readable = if (bitmap.config == Bitmap.Config.HARDWARE) {
            bitmap.copy(Bitmap.Config.ARGB_8888, false)
        } else {
            bitmap
        }
        val sample = Bitmap.createScaledBitmap(readable, 16, 16, true)
        val pixels = IntArray(16 * 16)
        sample.getPixels(pixels, 0, 16, 0, 0, 16, 16)
        if (sample !== readable) sample.recycle()
        if (readable !== bitmap) readable.recycle()
        isNearlyBlack(pixels)
    }.getOrDefault(false)

    private fun decodeAudioArtwork(uri: Uri, w: Int, h: Int): Bitmap? {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val loaded = runCatching {
                context.contentResolver.loadThumbnail(uri, Size(w, h), null)
            }.getOrNull()
            if (loaded != null) return loaded
        }
        return runCatching {
            val retriever = MediaMetadataRetriever()
            try {
                retriever.setDataSource(context, uri)
                val bytes = retriever.embeddedPicture ?: return null
                BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
            } finally {
                retriever.release()
            }
        }.getOrNull()
    }

    private fun decodeDownsampledLegacy(uri: Uri, maxEdge: Int): Bitmap? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        context.contentResolver.openInputStream(uri)?.use {
            BitmapFactory.decodeStream(it, null, bounds)
        }
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
        var sample = 1
        while (maxOf(bounds.outWidth / sample, bounds.outHeight / sample) > maxEdge) {
            sample *= 2
        }
        val opts = BitmapFactory.Options().apply { inSampleSize = sample }
        return context.contentResolver.openInputStream(uri)?.use {
            BitmapFactory.decodeStream(it, null, opts)
        }
    }

    private fun writeJpeg(bitmap: Bitmap, target: File, quality: Int): String? {
        // Written elsewhere first, so a half-written picture can never be read.
        var partial: File? = null
        return runCatching {
            val file = File.createTempFile("writing", ".tmp", target.parentFile)
            partial = file
            FileOutputStream(file).use { out ->
                bitmap.compress(Bitmap.CompressFormat.JPEG, quality, out)
            }
            bitmap.recycle()
            file.renameTo(target)
            if (target.exists() && target.length() > 0L) target.absolutePath else null
        }.getOrElse {
            runCatching { bitmap.recycle() }
            runCatching { partial?.delete() }
            null
        }
    }

    private fun folderSize(dir: File): Long {
        if (!dir.exists()) return 0L
        return dir.walkTopDown().filter { it.isFile }.sumOf { it.length() }
    }

    private fun sha256(value: String): String {
        val digest = MessageDigest.getInstance("SHA-256").digest(value.toByteArray())
        return digest.joinToString("") { "%02x".format(it) }.take(32)
    }
}
