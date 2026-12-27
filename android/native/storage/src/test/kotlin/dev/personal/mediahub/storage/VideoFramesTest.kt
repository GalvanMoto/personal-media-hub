package dev.personal.mediahub.storage

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class VideoFramesTest {
    private val black = 0xFF000000.toInt()
    private val almostBlack = 0xFF060606.toInt()

    @Test
    fun `black and almost black frames are rejected`() {
        assertTrue(isNearlyBlack(IntArray(256) { black }))
        assertTrue(isNearlyBlack(IntArray(256) { almostBlack }))
    }

    @Test
    fun `a dark scene with something visible is kept`() {
        val frame = IntArray(256) { black }
        frame[40] = 0xFF808080.toInt()
        assertFalse(isNearlyBlack(frame))
    }
}
