package dev.personal.mediahub.storage

import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class PhotoEditorTest {
    private fun spec(left: Double, top: Double, width: Double, height: Double) = PhotoEditSpec(
        matrix = List(20) { 0.0 },
        cropLeft = left,
        cropTop = top,
        cropWidth = width,
        cropHeight = height,
        turns = 0,
        mirrored = false,
        vignette = 0.0,
        grain = 0.0,
    )

    @Test
    fun `a crop is whole pixels inside the photo`() {
        assertArrayEquals(intArrayOf(0, 0, 4096, 3072), cropPixels(4096, 3072, spec(0.0, 0.0, 1.0, 1.0)))
        assertArrayEquals(intArrayOf(1024, 768, 2048, 1536), cropPixels(4096, 3072, spec(0.25, 0.25, 0.5, 0.5)))
        // Rounding never reaches past the edge, and something is always left.
        val (left, top, width, height) = cropPixels(101, 77, spec(0.505, 0.505, 0.495, 0.495))
        assertTrue(left + width <= 101 && top + height <= 77)
        assertArrayEquals(intArrayOf(9, 9, 1, 1), cropPixels(10, 10, spec(1.0, 1.0, 0.0, 0.0)))
    }

    @Test
    fun `copies go beside the photo where Android allows it`() {
        assertEquals("DCIM/Camera/", folderForCopy("DCIM/Camera/"))
        assertEquals("Pictures/Screenshots/", folderForCopy("Pictures/Screenshots/"))
        assertEquals("Pictures/Edited/", folderForCopy("Android/media/com.whatsapp/"))
        assertEquals("Pictures/Edited/", folderForCopy("Download/"))
        assertEquals("Pictures/Edited/", folderForCopy(null))
    }

    @Test
    fun `copies are named after the photo`() {
        assertEquals("IMG2026_edited.jpg", nameForCopy("IMG2026.heic"))
        assertEquals("a.b_edited.jpg", nameForCopy("a.b.jpg"))
        assertEquals("Photo_edited.jpg", nameForCopy(null))
    }

    @Test
    fun `a face at the edge stays inside the photo`() {
        val box = faceBox(x = 10f, y = 20f, eyes = 40f, width = 400, height = 300)
        assertEquals(0.0, box.left, 1e-9)
        assertEquals(0.0, box.top, 1e-9)
        assertEquals(70.0 / 400, box.width, 1e-6)
        assertEquals(104.0 / 300, box.height, 1e-6)
    }

    @Test
    fun `an HDR photo is known by its first bytes`() {
        val head = ByteArray(500) { it.toByte() }
        assertTrue(!hasGainMapMark(head, head.size))
        "hdrgm:Version".toByteArray().copyInto(head, 487)
        assertTrue(hasGainMapMark(head, 500))
        // Not beyond what was read, and never past a very short file.
        assertTrue(!hasGainMapMark(head, 499))
        assertTrue(!hasGainMapMark(ByteArray(3), 3))
    }

    @Test
    fun `no extra brightness is the right number in every gain map`() {
        assertEquals(0, neutralGain(1f, 3.7f, 1f))
        assertEquals(128, neutralGain(0.5f, 2f, 1f))
        assertEquals(64, neutralGain(0.5f, 2f, 2f))
        assertEquals(0, neutralGain(1f, 1f, 1f))
    }
}
