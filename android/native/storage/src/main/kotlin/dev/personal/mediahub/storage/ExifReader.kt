package dev.personal.mediahub.storage

import android.content.Context
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import androidx.exifinterface.media.ExifInterface
import java.text.SimpleDateFormat
import java.util.Locale

data class ExifSnapshot(
    val cameraMake: String?,
    val cameraModel: String?,
    val takenAtMs: Long?,
    val iso: Int?,
    val aperture: Double?,
    val shutterSpeed: String?,
    val focalLengthMm: Double?,
    val orientationDeg: Int?,
    val colorSpace: String?,
    val gpsLatitude: Double?,
    val gpsLongitude: Double?,
)

/**
 * Reads real EXIF metadata directly from Android content:// URIs.
 * Requests unredacted GPS via MediaStore.setRequireOriginal only when available.
 */
class ExifReader(private val context: Context) {
    fun read(contentUriString: String): ExifSnapshot? {
        val rawUri = runCatching { Uri.parse(contentUriString) }.getOrNull() ?: return null
        val uri = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            runCatching { MediaStore.setRequireOriginal(rawUri) }.getOrDefault(rawUri)
        } else {
            rawUri
        }

        val stream = runCatching { context.contentResolver.openInputStream(uri) }.getOrNull()
            ?: runCatching { context.contentResolver.openInputStream(rawUri) }.getOrNull()
            ?: return null

        return stream.use { input ->
            runCatching {
                val exif = ExifInterface(input)
                val latLong = exif.latLong
                val orientationDeg = when (
                    exif.getAttributeInt(
                        ExifInterface.TAG_ORIENTATION,
                        ExifInterface.ORIENTATION_NORMAL,
                    )
                ) {
                    ExifInterface.ORIENTATION_ROTATE_90 -> 90
                    ExifInterface.ORIENTATION_ROTATE_180 -> 180
                    ExifInterface.ORIENTATION_ROTATE_270 -> 270
                    else -> 0
                }
                val colorSpaceAttr = exif.getAttributeInt(ExifInterface.TAG_COLOR_SPACE, -1)
                val colorSpace = when (colorSpaceAttr) {
                    1 -> "sRGB"
                    65535 -> "Uncalibrated"
                    else -> null
                }
                val apertureRaw = exif.getAttributeDouble(ExifInterface.TAG_F_NUMBER, -1.0)
                val focalRaw = exif.getAttributeDouble(ExifInterface.TAG_FOCAL_LENGTH, -1.0)
                val isoRaw = exif.getAttributeInt(ExifInterface.TAG_PHOTOGRAPHIC_SENSITIVITY, -1)
                val exposureRaw = exif.getAttributeDouble(ExifInterface.TAG_EXPOSURE_TIME, -1.0)
                val shutter = if (exposureRaw > 0) {
                    if (exposureRaw < 1.0) "1/${Math.round(1.0 / exposureRaw)}s"
                    else "${String.format(Locale.US, "%.2f", exposureRaw)}s"
                } else {
                    null
                }
                val dateStr = exif.getAttribute(ExifInterface.TAG_DATETIME_ORIGINAL)
                    ?: exif.getAttribute(ExifInterface.TAG_DATETIME)
                val takenAtMs = dateStr?.let {
                    runCatching {
                        SimpleDateFormat("yyyy:MM:dd HH:mm:ss", Locale.US).parse(it)?.time
                    }.getOrNull()
                }

                ExifSnapshot(
                    cameraMake = exif.getAttribute(ExifInterface.TAG_MAKE)?.trim()?.takeIf { it.isNotEmpty() },
                    cameraModel = exif.getAttribute(ExifInterface.TAG_MODEL)?.trim()?.takeIf { it.isNotEmpty() },
                    takenAtMs = takenAtMs,
                    iso = if (isoRaw > 0) isoRaw else null,
                    aperture = if (apertureRaw > 0) apertureRaw else null,
                    shutterSpeed = shutter,
                    focalLengthMm = if (focalRaw > 0) focalRaw else null,
                    orientationDeg = orientationDeg,
                    colorSpace = colorSpace,
                    gpsLatitude = latLong?.getOrNull(0),
                    gpsLongitude = latLong?.getOrNull(1),
                )
            }.getOrNull()
        }
    }
}
