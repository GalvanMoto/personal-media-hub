package dev.personal.mediahub.storage

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class AudioColumnsTest {
    private val android10Columns = listOf("bucket_id", "bucket_display_name", "relative_path")
    private val android11Columns = listOf("genre", "generation_modified")

    @Test
    fun `Android 8 and 9 never request columns added later`() {
        for (sdk in 26..28) {
            val columns = audioProjection(sdk).toList()
            (android10Columns + android11Columns).forEach {
                assertFalse("$it requested on API $sdk", it in columns)
            }
            assertTrue("_data" in columns)
        }
    }

    @Test
    fun `newer versions request folder and generation columns`() {
        val android10 = audioProjection(29).toList()
        assertTrue(android10.containsAll(android10Columns))
        assertTrue(android11Columns.none { it in android10 })
        assertFalse("_data" in android10)
        assertTrue(audioProjection(30).toList().containsAll(android10Columns + android11Columns))
    }

    @Test
    fun `legacy folder comes from the file path`() {
        val folder = legacyAudioFolder("/storage/emulated/0/Music/Album/song.mp3")
        assertEquals("Album", folder?.name)
        assertEquals("/storage/emulated/0/music/album".hashCode().toString(), folder?.bucketId)
        assertNull(legacyAudioFolder("song.mp3"))
        assertNull(legacyAudioFolder("/song.mp3"))
    }
}
