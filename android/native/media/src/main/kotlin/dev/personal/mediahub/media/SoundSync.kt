package dev.personal.mediahub.media

import kotlin.math.abs

/** Where the main device is in the sound, as last heard and estimated in between. */
internal class SoundClock {
    private var positionUs = UNKNOWN
    private var atNs = 0L
    private var speed = 1f

    var playing = false
        @Synchronized get
        private set

    @Synchronized
    fun heard(positionUs: Long, nowNs: Long) {
        this.positionUs = positionUs
        atNs = nowNs
    }

    @Synchronized
    fun setPlaying(playing: Boolean, nowNs: Long) {
        nowUs(nowNs)?.let { heard(it, nowNs) }
        this.playing = playing
    }

    @Synchronized
    fun setSpeed(speed: Float, nowNs: Long) {
        nowUs(nowNs)?.let { heard(it, nowNs) }
        this.speed = speed
    }

    @Synchronized
    fun forget() {
        positionUs = UNKNOWN
    }

    @Synchronized
    fun nowUs(nowNs: Long): Long? {
        if (positionUs == UNKNOWN) return null
        if (!playing) return positionUs
        val passed = ((nowNs - atNs) / 1000).coerceIn(0, MAX_GUESS_US)
        return positionUs + (passed * speed).toLong()
    }

    private companion object {
        const val UNKNOWN = Long.MIN_VALUE
        const val MAX_GUESS_US = 1_500_000L
    }
}

/** Which moment of the sound each frame written to a device belongs to. */
internal class FrameMap(private val sampleRate: Int) {
    private val anchors = ArrayDeque<Pair<Long, Long>>()

    fun usOf(frames: Long): Long = frames * 1_000_000 / sampleRate
    fun framesOf(us: Long): Long = us * sampleRate / 1_000_000

    /** From [frame] on, the device plays the sound from [timeUs]. */
    fun mark(frame: Long, timeUs: Long) {
        val last = anchors.lastOrNull()
        if (last != null && abs(last.second + usOf(frame - last.first) - timeUs) < SAME_US) return
        anchors.addLast(frame to timeUs)
        while (anchors.size > MAX_ANCHORS) anchors.removeFirst()
    }

    fun timeAt(frame: Long): Long? {
        val anchor = anchors.lastOrNull { it.first <= frame } ?: return null
        return anchor.second + usOf(frame - anchor.first)
    }

    fun clear() = anchors.clear()

    private companion object {
        const val SAME_US = 2_000L
        const val MAX_ANCHORS = 32
    }
}

/**
 * Decides when a device has drifted far enough from the main one to be worth a correction.
 * Each correction is audible, so a device that cannot be measured exactly is given more
 * room every time.
 */
internal class DriftGuard {
    private var corrections = 0

    /** How far to move, in microseconds: positive to wait, negative to skip ahead. */
    fun correction(deviceUs: Long, mainUs: Long): Long {
        val early = deviceUs - mainUs
        if (abs(early) <= TOLERANCE_US * (1 + corrections)) return 0
        if (corrections < MAX_STEPS) corrections++
        return early
    }

    fun reset() {
        corrections = 0
    }

    private companion object {
        const val TOLERANCE_US = 30_000L
        const val MAX_STEPS = 4
    }
}
