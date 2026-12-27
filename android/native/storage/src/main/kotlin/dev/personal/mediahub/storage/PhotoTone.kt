package dev.personal.mediahub.storage

import java.util.stream.IntStream
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * Highlights, shadows, vibrance, sharpness and single colours, in full size. The preview
 * does the same in shaders/photo_tone.frag; test/fixtures/tone_cases.csv is checked
 * against both.
 */
class PhotoTone(values: List<Double>) {
    init {
        require(values.size == 28) { "Expected 28 numbers, got ${values.size}" }
    }

    private val v = FloatArray(28) { values[it].toFloat() }
    private val mixes = (4 until 28).any { v[it] != 0f }

    /**
     * Changes a picture a few rows at a time, so a second copy of it is never in memory.
     * [read] and [write] take pixels, the first row and the number of rows.
     */
    fun apply(
        width: Int,
        height: Int,
        read: (IntArray, Int, Int) -> Unit,
        write: (IntArray, Int, Int) -> Unit,
    ) {
        val reach = if (v[3] == 0f) 0 else max(1, (max(width, height) / 1600f).roundToInt())
        val output = IntArray(width * STRIP)
        // Untouched rows above the strip, which have already been replaced in the picture.
        var above = IntArray(0)
        var y = 0
        while (y < height) {
            val rows = min(STRIP, height - y)
            val kept = if (width == 0) 0 else above.size / width
            val below = min(reach, height - y - rows)
            val fresh = IntArray(width * (rows + below))
            read(fresh, y, rows + below)
            val input = above + fresh
            val first = y - kept
            val last = first + input.size / width - 1
            IntStream.range(0, rows).parallel().forEach { row ->
                val c = FloatArray(3)
                for (x in 0 until width) {
                    val at = y + row
                    val pixel = input[(at - first) * width + x]
                    c[0] = (pixel shr 16 and 255) / 255f
                    c[1] = (pixel shr 8 and 255) / 255f
                    c[2] = (pixel and 255) / 255f
                    if (reach > 0) sharpen(c, input, width, x, at - first, last - first, reach)
                    change(c)
                    output[row * width + x] = (pixel and (255 shl 24)) or
                        ((c[0] * 255 + 0.5f).toInt() shl 16) or
                        ((c[1] * 255 + 0.5f).toInt() shl 8) or
                        (c[2] * 255 + 0.5f).toInt()
                }
            }
            write(output, y, rows)
            val from = max(first, y + rows - reach)
            above = input.copyOfRange((from - first) * width, (y + rows - first) * width)
            y += rows
        }
    }

    private fun sharpen(c: FloatArray, p: IntArray, width: Int, x: Int, y: Int, last: Int, d: Int) {
        var r = 0
        var g = 0
        var b = 0
        for (dy in -1..1) {
            val row = (y + dy * d).coerceIn(0, last) * width
            for (dx in -1..1) {
                if (dx == 0 && dy == 0) continue
                val pixel = p[row + (x + dx * d).coerceIn(0, width - 1)]
                r += pixel shr 16 and 255
                g += pixel shr 8 and 255
                b += pixel and 255
            }
        }
        val k = if (v[3] > 0) 1.6f * v[3] else v[3]
        c[0] = unit(c[0] + k * (c[0] - r / 2040f))
        c[1] = unit(c[1] + k * (c[1] - g / 2040f))
        c[2] = unit(c[2] + k * (c[2] - b / 2040f))
    }

    /** Everything except sharpness, for one colour from 0 to 1. */
    fun change(c: FloatArray) {
        var l = luma(c)
        val r = 1 - l
        val gain = 1 + v[1] * (if (v[1] > 0) 1.8f else 0.9f) * r * r * r +
            v[0] * (if (v[0] < 0) 1.8f else 0.9f) * r * l * l
        for (i in 0..2) c[i] = unit(c[i] * gain)

        var top = max(c[0], max(c[1], c[2]))
        var chroma = top - min(c[0], min(c[1], c[2]))
        l = luma(c)
        val lively = 1 + v[2] * (1 - chroma)
        for (i in 0..2) c[i] = unit(l + (c[i] - l) * lively)
        if (!mixes) return

        top = max(c[0], max(c[1], c[2]))
        chroma = top - min(c[0], min(c[1], c[2]))
        if (chroma <= 0.001f) return
        val h = 60 * when (top) {
            c[0] -> ((c[1] - c[2]) / chroma + 6) % 6
            c[1] -> (c[2] - c[0]) / chroma + 2
            else -> (c[0] - c[1]) / chroma + 4
        }
        var band = 7
        while (band > 0 && h < CENTERS[band]) band--
        val part = (h - CENTERS[band]) / (CENTERS[band + 1] - CENTERS[band])
        val a = 4 + band * 3
        val b = 4 + (band + 1) % 8 * 3
        val hue = v[a] + (v[b] - v[a]) * part
        val saturation = v[a + 1] + (v[b + 1] - v[a + 1]) * part
        val light = v[a + 2] + (v[b + 2] - v[a + 2]) * part

        val s = chroma / top
        val turned = h + 30 * hue + 360
        c[0] = hsv(5, turned, s, top)
        c[1] = hsv(3, turned, s, top)
        c[2] = hsv(1, turned, s, top)
        l = luma(c)
        for (i in 0..2) c[i] = unit((l + (c[i] - l) * (1 + saturation)) * (1 + 0.6f * light * s))
    }

    private fun hsv(n: Int, h: Float, s: Float, top: Float): Float {
        val k = (n + h / 60) % 6
        return top - top * s * unit(min(k, 4 - k))
    }

    private fun luma(c: FloatArray) = 0.2126f * c[0] + 0.7152f * c[1] + 0.0722f * c[2]

    private fun unit(x: Float) = if (x < 0f) 0f else if (x > 1f) 1f else x

    private companion object {
        const val STRIP = 64

        /** Middle of red, orange, yellow, green, aqua, blue, purple and pink, and red again. */
        val CENTERS = floatArrayOf(0f, 30f, 60f, 120f, 180f, 225f, 275f, 320f, 360f)
    }
}
