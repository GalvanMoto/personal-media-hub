package dev.personal.mediahub.media

import java.util.Locale
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class PlaybackTextTest {
    private fun name(label: String?, language: String?, channels: Int = 0, number: Int = 1) =
        trackName(label, language, channels, number, Locale.ENGLISH)

    @Test
    fun `tracks are named by language, title and speaker layout`() {
        assertEquals("Hindi, 5.1 surround", name(null, "hi", 6))
        assertEquals("Telugu, Commentary, stereo", name("Commentary", "te", 2))
        assertEquals("English", name("English", "en"))
    }

    @Test
    fun `tracks without a language or title are numbered`() {
        assertEquals("Track 2, stereo", name(null, "und", 2, number = 2))
        assertEquals("Track 1", name("  ", null))
    }

    @Test
    fun `picture subtitles are told apart from text`() {
        assertTrue(isPictureSubtitle("application/x-media3-cues", "application/pgs"))
        assertTrue(isPictureSubtitle("application/vobsub", null))
        assertFalse(isPictureSubtitle("application/x-media3-cues", "application/x-subrip"))
        assertFalse(isPictureSubtitle(null, null))
    }

    @Test
    fun `errors are grouped by what can be done about them`() {
        assertEquals("missing", errorKind(2005))
        assertEquals("noAccess", errorKind(2006))
        assertEquals("unsupported", errorKind(3003))
        assertEquals("unsupported", errorKind(4003))
        assertEquals("other", errorKind(1000))
    }
}
