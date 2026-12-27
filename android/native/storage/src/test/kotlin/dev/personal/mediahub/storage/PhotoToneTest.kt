package dev.personal.mediahub.storage

import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File
import kotlin.math.abs
import kotlin.random.Random

class PhotoToneTest {
    /** The preview's shader is tested with the same file. */
    private val cases: List<String> = generateSequence(File("").absoluteFile) { it.parentFile }
        .map { File(it, "test/fixtures/tone_cases.csv") }
        .first { it.exists() }
        .readLines()
        .filter { !it.startsWith("#") && it.isNotBlank() }

    @Test
    fun `colours change exactly as in the preview`() {
        assertTrue(cases.size > 100)
        for (case in cases) {
            val (tone, before, after) = case.split("|").map { part -> part.split(" ").map { it.toDouble() } }
            val c = FloatArray(3) { (before[it] / 255).toFloat() }
            PhotoTone(tone).change(c)
            for (i in 0..2) {
                assertTrue("$case gave ${c.map { it * 255 }}", abs(c[i] * 255 - after[i]) <= 1.01)
            }
        }
    }

    private fun run(tone: PhotoTone, width: Int, height: Int, picture: IntArray): IntArray {
        val result = picture.copyOf()
        tone.apply(
            width,
            height,
            read = { into, y, rows -> result.copyInto(into, 0, y * width, (y + rows) * width) },
            write = { from, y, rows -> from.copyInto(result, y * width, 0, rows * width) },
        )
        return result
    }

    @Test
    fun `sharpening in strips never uses rows that were already changed`() {
        val width = 7
        val height = 200
        val random = Random(3)
        val picture = IntArray(width * height) {
            val g = random.nextInt(256)
            (255 shl 24) or (g shl 16) or (g shl 8) or g
        }
        val changed = run(PhotoTone(List(28) { if (it == 3) 1.0 else 0.0 }), width, height, picture)
        fun gray(x: Int, y: Int) =
            picture[y.coerceIn(0, height - 1) * width + x.coerceIn(0, width - 1)] and 255
        for (y in 0 until height) for (x in 0 until width) {
            var around = 0
            for (dy in -1..1) for (dx in -1..1) if (dx != 0 || dy != 0) around += gray(x + dx, y + dy)
            val wanted = (gray(x, y) + 1.6 * (gray(x, y) - around / 8.0)).coerceIn(0.0, 255.0)
            assertEquals("at $x, $y", wanted, (changed[y * width + x] and 255).toDouble(), 1.0)
        }
    }

    @Test
    fun `nothing to do leaves the picture as it was`() {
        val picture = IntArray(3 * 70) { (128 shl 24) or it * 1234 }
        assertArrayEquals(picture, run(PhotoTone(List(28) { 0.0 }), 3, 70, picture))
    }

    @Test
    fun `a straightened photo fills its frame`() {
        assertEquals(1.0, coverScale(4000, 3000, 0.0), 1e-9)
        assertEquals(coverScale(4000, 3000, 12.0), coverScale(3000, 4000, -12.0), 1e-9)
        assertEquals(1.4142, coverScale(100, 100, 45.0), 1e-3)
    }
}
