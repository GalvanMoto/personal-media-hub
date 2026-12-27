package dev.personal.mediahub.media

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class SoundSyncTest {
    private val second = 1_000_000_000L

    @Test
    fun `clock runs on between reports, at the chosen speed`() {
        val clock = SoundClock()
        assertNull(clock.nowUs(0))
        clock.heard(5_000_000, 0)
        assertEquals(5_000_000L, clock.nowUs(second))
        clock.setPlaying(true, second)
        assertEquals(5_500_000L, clock.nowUs(second + second / 2))
        clock.setSpeed(2f, second + second / 2)
        assertEquals(6_500_000L, clock.nowUs(2 * second))
        clock.setPlaying(false, 2 * second)
        assertEquals(6_500_000L, clock.nowUs(9 * second))
        clock.forget()
        assertNull(clock.nowUs(9 * second))
    }

    @Test
    fun `clock does not run away when reports stop`() {
        val clock = SoundClock()
        clock.setPlaying(true, 0)
        clock.heard(0, 0)
        assertEquals(1_500_000L, clock.nowUs(60 * second))
    }

    @Test
    fun `frames map to the sound they carry, also after silence or a skip`() {
        val map = FrameMap(48_000)
        assertNull(map.timeAt(0))
        map.mark(0, 1_000_000)
        map.mark(4_800, 1_100_000)
        assertEquals(1_050_000L, map.timeAt(2_400))
        // A skip of one second.
        map.mark(9_600, 2_200_000)
        assertEquals(1_150_000L, map.timeAt(7_200))
        assertEquals(2_300_000L, map.timeAt(14_400))
    }

    @Test
    fun `small drift is left alone and large drift corrected`() {
        val guard = DriftGuard()
        assertEquals(0L, guard.correction(1_020_000, 1_000_000))
        assertEquals(200_000L, guard.correction(1_200_000, 1_000_000))
        assertEquals(-300_000L, guard.correction(700_000, 1_000_000))
    }

    @Test
    fun `corrections that do not help become rarer`() {
        val guard = DriftGuard()
        assertEquals(50_000L, guard.correction(1_050_000, 1_000_000))
        assertEquals(0L, guard.correction(1_050_000, 1_000_000))
        guard.reset()
        assertEquals(50_000L, guard.correction(1_050_000, 1_000_000))
    }
}
