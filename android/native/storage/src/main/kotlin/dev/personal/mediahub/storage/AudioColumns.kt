package dev.personal.mediahub.storage

import android.os.Build
import android.provider.MediaStore

/**
 * Audio columns that exist on the given Android version. Asking MediaStore for an
 * unknown column fails the whole query, and audio has no folder (bucket) columns
 * before Android 10, so the folder is derived from the file path there.
 */
@Suppress("DEPRECATION")
internal fun audioProjection(sdkInt: Int): Array<String> = buildList {
    add(MediaStore.Audio.Media._ID)
    add(MediaStore.Audio.Media.DISPLAY_NAME)
    add(MediaStore.Audio.Media.TITLE)
    add(MediaStore.Audio.Media.MIME_TYPE)
    add(MediaStore.Audio.Media.SIZE)
    add(MediaStore.Audio.Media.DURATION)
    add(MediaStore.Audio.Media.ARTIST)
    add(MediaStore.Audio.Media.ALBUM)
    add(MediaStore.Audio.Media.ALBUM_ID)
    add(MediaStore.Audio.Media.YEAR)
    add(MediaStore.Audio.Media.TRACK)
    add(MediaStore.Audio.Media.DATE_ADDED)
    add(MediaStore.Audio.Media.DATE_MODIFIED)
    if (sdkInt >= Build.VERSION_CODES.Q) {
        add(MediaStore.Audio.Media.BUCKET_ID)
        add(MediaStore.Audio.Media.BUCKET_DISPLAY_NAME)
        add(MediaStore.Audio.Media.RELATIVE_PATH)
    } else {
        add(MediaStore.Audio.Media.DATA)
    }
    if (sdkInt >= Build.VERSION_CODES.R) {
        add(MediaStore.Audio.Media.GENRE)
        add(MediaStore.Audio.Media.GENERATION_MODIFIED)
    }
}.toTypedArray()

internal data class LegacyAudioFolder(val bucketId: String, val name: String)

/** Mirrors how MediaStore builds bucket IDs: the hash of the lowercased parent path. */
internal fun legacyAudioFolder(path: String): LegacyAudioFolder? {
    val parent = path.substringBeforeLast('/', missingDelimiterValue = "")
    val name = parent.substringAfterLast('/')
    if (name.isEmpty()) return null
    return LegacyAudioFolder(bucketId = parent.lowercase().hashCode().toString(), name = name)
}
