package dev.personal.mediahub.storage

import org.junit.Assert.assertEquals
import org.junit.Test

class ShownSizeTest {
    @Test
    fun `turned files swap their sides`() {
        assertEquals(1080 to 1920, shownSize(1920, 1080, 90))
        assertEquals(1080 to 1920, shownSize(1920, 1080, 270))
    }

    @Test
    fun `other files keep them`() {
        assertEquals(1920 to 1080, shownSize(1920, 1080, 0))
        assertEquals(1920 to 1080, shownSize(1920, 1080, 180))
        assertEquals(1920 to 1080, shownSize(1920, 1080, null))
        assertEquals(null to null, shownSize(null, null, 90))
    }
}
