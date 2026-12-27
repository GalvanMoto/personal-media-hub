package dev.personal.mediahub.storage

import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.ColorMatrixColorFilter
import android.graphics.ColorSpace
import android.graphics.Gainmap
import android.graphics.ImageDecoder
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.PorterDuff
import android.graphics.PorterDuffColorFilter
import android.graphics.RadialGradient
import android.graphics.Rect
import android.graphics.Shader
import android.media.FaceDetector
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import androidx.annotation.RequiresApi
import androidx.exifinterface.media.ExifInterface
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.ln
import kotlin.math.pow
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlin.random.Random

/** What to do to a photo. The crop is in fractions of the turned and mirrored photo. */
class PhotoEditSpec(
    val matrix: List<Double>,
    val cropLeft: Double,
    val cropTop: Double,
    val cropWidth: Double,
    val cropHeight: Double,
    val turns: Int,
    val mirrored: Boolean,
    val vignette: Double,
    val grain: Double,
    val straighten: Double = 0.0,
    val tone: List<Double> = emptyList(),
    /** Left, top, right and bottom margin as fractions of the photo's shortest side. */
    val frame: List<Double> = listOf(0.0, 0.0, 0.0, 0.0),
    val frameColor: Int = 0,
    val ontoPhoto: ByteArray? = null,
    val overPhoto: ByteArray? = null,
)

/** Left, top, width and height as fractions of the photo. */
data class FaceBox(val left: Double, val top: Double, val width: Double, val height: Double)

/** Whole pixels to keep from a turned photo of [width] by [height]: left, top, width, height. */
fun cropPixels(width: Int, height: Int, spec: PhotoEditSpec): IntArray {
    val left = (spec.cropLeft * width).roundToInt().coerceIn(0, width - 1)
    val top = (spec.cropTop * height).roundToInt().coerceIn(0, height - 1)
    val w = (spec.cropWidth * width).roundToInt().coerceIn(1, width - left)
    val h = (spec.cropHeight * height).roundToInt().coerceIn(1, height - top)
    return intArrayOf(left, top, w, h)
}

private val gainMapMarks = listOf("hdrgm:Version", "urn:iso:std:iso:ts:21496").map { it.toByteArray() }

/** Whether the first [length] bytes of a photo say that it has an HDR gain map. */
fun hasGainMapMark(head: ByteArray, length: Int): Boolean = gainMapMarks.any { mark ->
    (0..length - mark.size).any { at -> mark.indices.all { head[at + it] == mark[it] } }
}

/** The number, 0 to 255, that means "no brighter than normal" in a gain map. */
fun neutralGain(ratioMin: Float, ratioMax: Float, gamma: Float): Int {
    val low = ln(ratioMin)
    val high = ln(ratioMax)
    if (high <= low) return 0
    val part = ((0f - low) / (high - low)).coerceIn(0f, 1f)
    return (part.pow(gamma) * 255).roundToInt()
}

/** How much a photo has to grow to fill its frame when turned by [degrees]. */
fun coverScale(width: Int, height: Int, degrees: Double): Double {
    val angle = Math.toRadians(abs(degrees))
    val aspect = width.toDouble() / height
    return cos(angle) + maxOf(aspect, 1 / aspect) * sin(angle)
}

/** Android only lets apps add pictures under these folders. Others go to Pictures. */
fun folderForCopy(original: String?): String {
    val first = original?.substringBefore('/')
    return if (original != null && (first == "DCIM" || first == "Pictures")) original else "Pictures/Edited/"
}

fun nameForCopy(original: String?): String {
    val base = original?.substringBeforeLast('.')?.ifBlank { null } ?: "Photo"
    return "${base}_edited.jpg"
}

/**
 * Saves an edited photo as a new one in full size. The original is only ever read.
 * Draws in the same order, and with the same numbers, as the preview in the app.
 */
class PhotoEditor(private val context: Context) {

    @RequiresApi(Build.VERSION_CODES.Q)
    fun saveCopy(contentUri: String, spec: PhotoEditSpec): String {
        val source = Uri.parse(contentUri)
        val changes = spec.ontoPhoto != null || spec.tone.isNotEmpty()
        val photo = decode(source, maxEdge = null, writable = changes)
        val result = try {
            spec.ontoPhoto?.let { cover(Canvas(photo), it, photo.width, photo.height) }
            if (spec.tone.isNotEmpty()) applyTone(photo, PhotoTone(spec.tone))
            render(photo, spec).also {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                    // A copy without the glow is better than none.
                    runCatching { photo.gainmap?.let { map -> it.gainmap = moveGainMap(map, photo, it, spec) } }
                }
            }
        } finally {
            photo.recycle()
        }
        try {
            return write(source, result)
        } finally {
            result.recycle()
        }
    }

    /** Lays a see-through picture over the whole canvas. */
    private fun cover(
        canvas: Canvas,
        png: ByteArray,
        width: Int,
        height: Int,
        paint: Paint = Paint(Paint.FILTER_BITMAP_FLAG),
    ) {
        val layer = checkNotNull(BitmapFactory.decodeByteArray(png, 0, png.size)) { "Unreadable layer" }
        canvas.drawBitmap(layer, null, Rect(0, 0, width, height), paint)
        layer.recycle()
    }

    private fun applyTone(photo: Bitmap, tone: PhotoTone) {
        tone.apply(
            photo.width,
            photo.height,
            read = { into, y, rows -> photo.getPixels(into, 0, photo.width, 0, y, photo.width, rows) },
            write = { from, y, rows -> photo.setPixels(from, 0, photo.width, 0, y, photo.width, rows) },
        )
    }

    private fun render(photo: Bitmap, spec: PhotoEditSpec): Bitmap {
        val sideways = spec.turns % 2 != 0
        val turnedW = if (sideways) photo.height else photo.width
        val turnedH = if (sideways) photo.width else photo.height
        val (left, top, width, height) = cropPixels(turnedW, turnedH, spec)

        val side = minOf(width, height)
        val (marginL, marginT, marginR, marginB) = spec.frame.map { (it * side).roundToInt() }
        val outerW = width + marginL + marginR
        val outerH = height + marginT + marginB

        val result = Bitmap.createBitmap(
            outerW,
            outerH,
            Bitmap.Config.ARGB_8888,
            false,
            ColorSpace.get(ColorSpace.Named.SRGB),
        )
        val canvas = Canvas(result)
        canvas.drawColor(Color.WHITE) // See-through pictures become white, not black.
        if (outerW != width || outerH != height) canvas.drawColor(spec.frameColor)
        canvas.save()
        canvas.translate(marginL.toFloat(), marginT.toFloat())
        canvas.clipRect(0, 0, width, height)
        canvas.save()
        place(canvas, photo.width, photo.height, spec, left, top)
        val paint = Paint(Paint.FILTER_BITMAP_FLAG).apply {
            colorFilter = ColorMatrixColorFilter(FloatArray(20) { spec.matrix[it].toFloat() })
        }
        canvas.drawBitmap(photo, 0f, 0f, paint)
        canvas.restore()

        if (spec.vignette > 0) {
            val edge = Color.argb((spec.vignette * 200).roundToInt().coerceIn(0, 255), 0, 0, 0)
            val shade = Paint().apply {
                isDither = true
                shader = RadialGradient(
                    width / 2f,
                    height / 2f,
                    hypot(width / 2f, height / 2f),
                    intArrayOf(Color.TRANSPARENT, Color.TRANSPARENT, edge),
                    floatArrayOf(0f, 0.45f, 1f),
                    Shader.TileMode.CLAMP,
                )
            }
            canvas.drawRect(0f, 0f, width.toFloat(), height.toFloat(), shade)
        }
        if (spec.grain > 0) {
            val noise = noise()
            val scale = maxOf(width, height) / GRAIN_ACROSS
            val speckle = Paint(Paint.FILTER_BITMAP_FLAG).apply {
                shader = BitmapShader(noise, Shader.TileMode.REPEAT, Shader.TileMode.REPEAT).apply {
                    setLocalMatrix(Matrix().apply { setScale(scale, scale) })
                }
                alpha = (spec.grain * 255).roundToInt().coerceIn(0, 255)
            }
            canvas.drawRect(0f, 0f, width.toFloat(), height.toFloat(), speckle)
            noise.recycle()
        }
        canvas.restore()
        spec.overPhoto?.let { cover(canvas, it, outerW, outerH) }
        return result
    }

    /** Moves the canvas so that a photo drawn at its corner lands where it is shown. */
    private fun place(canvas: Canvas, photoW: Int, photoH: Int, spec: PhotoEditSpec, left: Int, top: Int) {
        val sideways = spec.turns % 2 != 0
        val turnedW = if (sideways) photoH else photoW
        val turnedH = if (sideways) photoW else photoH
        canvas.translate(-left.toFloat(), -top.toFloat())
        canvas.translate(turnedW / 2f, turnedH / 2f)
        canvas.rotate(spec.straighten.toFloat())
        val grow = coverScale(turnedW, turnedH, spec.straighten).toFloat()
        canvas.scale(if (spec.mirrored) -grow else grow, grow)
        canvas.rotate(spec.turns * 90f)
        canvas.translate(-photoW / 2f, -photoH / 2f)
    }

    /**
     * The photo's gain map, turned and cropped with it, so an edited copy glows in the same
     * places. Whatever was blurred, hidden or drawn over does not glow: its shape would
     * otherwise still be in the file.
     */
    @RequiresApi(Build.VERSION_CODES.UPSIDE_DOWN_CAKE)
    private fun moveGainMap(map: Gainmap, photo: Bitmap, result: Bitmap, spec: PhotoEditSpec): Gainmap {
        val contents = map.gainmapContents
        val source = if (contents.config == Bitmap.Config.HARDWARE) {
            contents.copy(Bitmap.Config.ARGB_8888, false)
        } else {
            contents
        }
        val ratioMin = map.ratioMin
        val ratioMax = map.ratioMax
        val gamma = map.gamma
        val (r, g, b) = List(3) { neutralGain(ratioMin[it], ratioMax[it], gamma[it]) }
        val neutral = Color.rgb(r, g, b)
        val hide = Paint(Paint.FILTER_BITMAP_FLAG).apply {
            colorFilter = PorterDuffColorFilter(neutral, PorterDuff.Mode.SRC_IN)
        }
        val onPhoto = Bitmap.createBitmap(source.width, source.height, Bitmap.Config.ARGB_8888)
        Canvas(onPhoto).apply {
            // Drawn through white, a map with only brightness becomes gray on black.
            drawColor(Color.BLACK)
            drawBitmap(source, 0f, 0f, Paint().apply { color = Color.WHITE })
            spec.ontoPhoto?.let { cover(this, it, source.width, source.height, hide) }
        }

        val scale = source.width.toFloat() / photo.width
        val width = (result.width * scale).roundToInt().coerceAtLeast(1)
        val height = (result.height * scale).roundToInt().coerceAtLeast(1)
        val moved = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        val sideways = spec.turns % 2 != 0
        val (left, top, w, h) = cropPixels(
            if (sideways) photo.height else photo.width,
            if (sideways) photo.width else photo.height,
            spec,
        )
        val side = minOf(w, h)
        val marginL = (spec.frame[0] * side).roundToInt()
        val marginT = (spec.frame[1] * side).roundToInt()
        Canvas(moved).apply {
            drawColor(neutral)
            save()
            scale(width.toFloat() / result.width, height.toFloat() / result.height)
            translate(marginL.toFloat(), marginT.toFloat())
            clipRect(0, 0, w, h)
            place(this, photo.width, photo.height, spec, left, top)
            drawBitmap(onPhoto, null, Rect(0, 0, photo.width, photo.height), Paint(Paint.FILTER_BITMAP_FLAG))
            restore()
            spec.overPhoto?.let { cover(this, it, width, height, hide) }
        }
        onPhoto.recycle()
        return Gainmap(moved).also {
            it.setRatioMin(ratioMin[0], ratioMin[1], ratioMin[2])
            it.setRatioMax(ratioMax[0], ratioMax[1], ratioMax[2])
            it.setGamma(gamma[0], gamma[1], gamma[2])
            map.epsilonSdr.let { e -> it.setEpsilonSdr(e[0], e[1], e[2]) }
            map.epsilonHdr.let { e -> it.setEpsilonHdr(e[0], e[1], e[2]) }
            it.displayRatioForFullHdr = map.displayRatioForFullHdr
            it.minDisplayRatioForHdrTransition = map.minDisplayRatioForHdrTransition
        }
    }

    private fun noise(): Bitmap {
        val random = Random(7)
        val pixels = IntArray(NOISE_EDGE * NOISE_EDGE) {
            val gray = if (random.nextBoolean()) 255 else 0
            Color.argb(random.nextInt(NOISE_ALPHA), gray, gray, gray)
        }
        return Bitmap.createBitmap(pixels, NOISE_EDGE, NOISE_EDGE, Bitmap.Config.ARGB_8888)
    }

    @RequiresApi(Build.VERSION_CODES.Q)
    private fun write(source: Uri, picture: Bitmap): String {
        val resolver = context.contentResolver
        var name: String? = null
        var folder: String? = null
        resolver.query(
            source,
            arrayOf(MediaStore.MediaColumns.DISPLAY_NAME, MediaStore.MediaColumns.RELATIVE_PATH),
            null,
            null,
            null,
        )?.use {
            if (it.moveToFirst()) {
                name = it.getString(0)
                folder = it.getString(1)
            }
        }
        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, nameForCopy(name))
            put(MediaStore.MediaColumns.MIME_TYPE, "image/jpeg")
            put(MediaStore.MediaColumns.RELATIVE_PATH, folderForCopy(folder))
            // Hidden from other apps until it is complete.
            put(MediaStore.MediaColumns.IS_PENDING, 1)
        }
        val collection = MediaStore.Images.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
        val copy = checkNotNull(resolver.insert(collection, values)) { "No room for the photo" }
        try {
            checkNotNull(resolver.openOutputStream(copy, "w")).use {
                check(picture.compress(Bitmap.CompressFormat.JPEG, 95, it)) { "Not written" }
            }
            runCatching { keepDetails(source, copy) } // Worth having, but not worth failing for.
            values.clear()
            values.put(MediaStore.MediaColumns.IS_PENDING, 0)
            check(resolver.update(copy, values, null, null) == 1) { "Not finished" }
            return copy.toString()
        } catch (e: Throwable) {
            // Only the unfinished copy made above.
            runCatching { resolver.delete(copy, null, null) }
            throw e
        }
    }

    /** When and how it was taken. Where is left out, as sharing a copy should not tell. */
    private fun keepDetails(source: Uri, copy: Uri) {
        val resolver = context.contentResolver
        val from = resolver.openInputStream(source)?.use { ExifInterface(it) } ?: return
        resolver.openFileDescriptor(copy, "rw")?.use { file ->
            val to = ExifInterface(file.fileDescriptor)
            for (tag in keptTags) from.getAttribute(tag)?.let { to.setAttribute(tag, it) }
            to.saveAttributes()
        }
    }

    /** Upright faces, found on the phone by Android itself. Empty when there are none. */
    fun findFaces(contentUri: String): List<FaceBox> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.P) return emptyList()
        val photo = decode(Uri.parse(contentUri), maxEdge = 960)
        val width = photo.width and 1.inv() // The detector needs an even width.
        if (width < 2) return emptyList()
        val plain = Bitmap.createBitmap(width, photo.height, Bitmap.Config.RGB_565)
        Canvas(plain).drawBitmap(photo, 0f, 0f, null)
        photo.recycle()
        val found = arrayOfNulls<FaceDetector.Face>(MAX_FACES)
        val count = FaceDetector(width, plain.height, MAX_FACES).findFaces(plain, found)
        val middle = android.graphics.PointF()
        val boxes = found.take(count).filterNotNull()
            .filter { it.confidence() >= FaceDetector.Face.CONFIDENCE_THRESHOLD }
            .map {
                it.getMidPoint(middle)
                faceBox(middle.x, middle.y, it.eyesDistance(), width, plain.height)
            }
        plain.recycle()
        return boxes
    }

    private fun decode(uri: Uri, maxEdge: Int?, writable: Boolean = false): Bitmap {
        check(Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) { "Needs Android 9" }
        val source = ImageDecoder.createSource(context.contentResolver, uri)
        return ImageDecoder.decodeBitmap(source) { decoder, info, _ ->
            decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
            decoder.isMutableRequired = writable
            decoder.setTargetColorSpace(ColorSpace.get(ColorSpace.Named.SRGB))
            val longest = maxOf(info.size.width, info.size.height)
            if (maxEdge != null && longest > maxEdge) {
                val scale = maxEdge.toFloat() / longest
                decoder.setTargetSize(
                    (info.size.width * scale).roundToInt().coerceAtLeast(1),
                    (info.size.height * scale).roundToInt().coerceAtLeast(1),
                )
            }
        }
    }

    /**
     * Opens the phone's own photo editor, where tools such as an AI eraser are. Other apps
     * cannot use those tools directly. Falls back to any editor on the phone.
     */
    fun openPhoneEditor(contentUri: String, mimeType: String): Boolean {
        val uri = Uri.parse(contentUri)
        fun intent(app: String?) = Intent(Intent.ACTION_EDIT).apply {
            setDataAndType(uri, mimeType.ifBlank { "image/*" })
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
            setPackage(app)
        }
        return (phoneGalleries + null).any { app ->
            runCatching { context.startActivity(intent(app)) }.isSuccess
        }
    }

    private companion object {
        const val MAX_FACES = 8
        const val NOISE_EDGE = 256
        const val NOISE_ALPHA = 90

        /** Grains along the longest side, so grain looks the same at every size. */
        const val GRAIN_ACROSS = 1400f

        val phoneGalleries = listOf(
            "com.coloros.gallery3d",
            "com.oneplus.gallery",
            "com.sec.android.gallery3d",
            "com.miui.gallery",
            "com.google.android.apps.photos",
        )
        val keptTags = listOf(
            ExifInterface.TAG_DATETIME_ORIGINAL,
            ExifInterface.TAG_OFFSET_TIME_ORIGINAL,
            ExifInterface.TAG_MAKE,
            ExifInterface.TAG_MODEL,
            ExifInterface.TAG_F_NUMBER,
            ExifInterface.TAG_EXPOSURE_TIME,
            ExifInterface.TAG_PHOTOGRAPHIC_SENSITIVITY,
            ExifInterface.TAG_FOCAL_LENGTH,
        )
    }
}

/** A whole head, hair included, around the point between the eyes, cut off at the edges of the photo. */
fun faceBox(x: Float, y: Float, eyes: Float, width: Int, height: Int): FaceBox {
    val left = ((x - eyes * 1.5) / width).coerceIn(0.0, 1.0)
    val right = ((x + eyes * 1.5) / width).coerceIn(0.0, 1.0)
    val top = ((y - eyes * 2.3) / height).coerceIn(0.0, 1.0)
    val bottom = ((y + eyes * 2.1) / height).coerceIn(0.0, 1.0)
    return FaceBox(left, top, right - left, bottom - top)
}
