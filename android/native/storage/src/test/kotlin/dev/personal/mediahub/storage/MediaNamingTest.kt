package dev.personal.mediahub.storage

import org.junit.Assert.assertEquals
import org.junit.Test

class MediaNamingTest {
    @Test
    fun `file name without its extension is the title`() {
        assertEquals("VID20261225164139", titleFromFileName("VID20261225164139.mp4"))
        assertEquals("Movie.2026.1080p", titleFromFileName("Movie.2026.1080p.mkv"))
        assertEquals("clip", titleFromFileName("clip"))
    }

    @Test
    fun `a name that is only an extension is kept whole`() {
        assertEquals(".mp4", titleFromFileName(".mp4"))
    }
}
