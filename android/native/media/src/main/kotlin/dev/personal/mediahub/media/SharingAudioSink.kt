package dev.personal.mediahub.media

import android.media.AudioAttributes
import android.media.AudioDeviceInfo
import android.media.AudioFormat
import android.media.AudioTimestamp
import android.media.AudioTrack
import android.media.PlaybackParams
import android.os.Process
import androidx.annotation.OptIn
import androidx.media3.common.MimeTypes
import androidx.media3.common.PlaybackParameters
import androidx.media3.common.util.UnstableApi
import androidx.media3.common.util.Util
import androidx.media3.exoplayer.audio.AudioSink
import androidx.media3.exoplayer.audio.ForwardingAudioSink
import java.nio.ByteBuffer
import kotlin.concurrent.thread
import kotlin.math.min

/**
 * Plays as usual, and gives each extra device in [SharedOutputs] a copy of the sound.
 * Android sends one player to one device only, so every copy has a track of its own.
 * Everything here is called on the player's playback thread.
 */
@OptIn(UnstableApi::class)
internal class SharingAudioSink(sink: AudioSink) : ForwardingAudioSink(sink) {
    private val clock = SoundClock()
    private var pcm: Pcm? = null
    private var copies = emptyList<SoundCopy>()
    private var volume = 1f
    private var speed = 1f

    // The player offers a buffer again until all of it is taken.
    private var offered: ByteBuffer? = null
    private var takenBytes = 0

    override fun configure(audioSinkConfig: AudioSink.AudioSinkConfig) {
        super.configure(audioSinkConfig)
        val format = audioSinkConfig.format
        val next = if (format.sampleMimeType == MimeTypes.AUDIO_RAW) {
            Pcm(format.sampleRate, format.channelCount, format.pcmEncoding)
        } else {
            null
        }
        if (next != pcm) {
            stopCopies()
            pcm = next
        }
    }

    override fun handleBuffer(
        buffer: ByteBuffer,
        presentationTimeUs: Long,
        encodedAccessUnitCount: Int,
    ): Boolean {
        matchCopiesToDevices()
        val format = pcm
        if (copies.isEmpty() || format == null) {
            offered = null
            return super.handleBuffer(buffer, presentationTimeUs, encodedAccessUnitCount)
        }
        if (offered !== buffer) {
            offered = buffer
            takenBytes = 0
        }
        val from = buffer.position()
        val done = super.handleBuffer(buffer, presentationTimeUs, encodedAccessUnitCount)
        val taken = buffer.position() - from
        if (taken > 0) {
            val data = ByteArray(taken)
            buffer.duplicate().apply {
                position(from)
                limit(from + taken)
                get(data)
            }
            val timeUs = presentationTimeUs + format.usOf(takenBytes)
            copies.forEach { it.add(timeUs, data) }
            takenBytes += taken
        }
        if (done) offered = null
        return done
    }

    override fun getCurrentPositionUs(sourceEnded: Boolean): Long {
        val position = super.getCurrentPositionUs(sourceEnded)
        if (position != AudioSink.CURRENT_POSITION_NOT_SET) {
            clock.heard(position, System.nanoTime())
        }
        return position
    }

    override fun play() {
        super.play()
        clock.setPlaying(true, System.nanoTime())
    }

    override fun pause() {
        super.pause()
        clock.setPlaying(false, System.nanoTime())
    }

    override fun flush() {
        super.flush()
        offered = null
        clock.forget()
        copies.forEach(SoundCopy::flush)
    }

    override fun reset() {
        super.reset()
        stopCopies()
        clock.forget()
    }

    override fun release() {
        stopCopies()
        super.release()
    }

    override fun setVolume(volume: Float) {
        super.setVolume(volume)
        this.volume = volume
        copies.forEach { it.volume = volume }
    }

    override fun setPlaybackParameters(playbackParameters: PlaybackParameters) {
        super.setPlaybackParameters(playbackParameters)
        speed = playbackParameters.speed
        clock.setSpeed(speed, System.nanoTime())
        copies.forEach { it.speed = speed }
    }

    private fun matchCopiesToDevices() {
        val devices = SharedOutputs.extras
        if (copies.size == devices.size &&
            copies.all { !it.ended && devices.any { d -> d.id == it.device.id } }
        ) {
            return
        }
        val format = pcm ?: return
        val (kept, gone) = copies.partition { c -> !c.ended && devices.any { it.id == c.device.id } }
        gone.forEach(SoundCopy::stop)
        copies = kept + devices.filter { d -> kept.none { it.device.id == d.id } }.map { device ->
            SoundCopy(device, format, clock).also {
                it.volume = volume
                it.speed = speed
                it.start()
            }
        }
    }

    private fun stopCopies() {
        copies.forEach(SoundCopy::stop)
        copies = emptyList()
    }
}

internal data class Pcm(val sampleRate: Int, val channels: Int, val encoding: Int) {
    @OptIn(UnstableApi::class)
    val frameBytes = Util.getPcmFrameSize(encoding, channels)

    fun usOf(bytes: Int): Long = (bytes / frameBytes) * 1_000_000L / sampleRate
}

/** The same sound on one more device, kept in step with the main one. */
internal class SoundCopy(
    val device: AudioDeviceInfo,
    private val pcm: Pcm,
    private val clock: SoundClock,
) {
    private class Piece(var timeUs: Long, val data: ByteArray, var offset: Int = 0)

    private val lock = Object()
    private val queue = ArrayDeque<Piece>()
    private var queuedBytes = 0
    private var flushed = false
    private var stopped = false
    private val maxQueuedBytes = pcm.sampleRate * pcm.frameBytes * MAX_QUEUED_SECONDS

    @Volatile var volume = 1f
    @Volatile var speed = 1f

    /** The device refused the sound. A new copy may try again. */
    @Volatile var ended = false
        private set

    fun start() {
        thread(name = "SoundCopy", isDaemon = true) {
            Process.setThreadPriority(Process.THREAD_PRIORITY_AUDIO)
            runCatching { stream() }
            if (!synchronized(lock) { stopped }) {
                // Not at once, or a device that keeps refusing would be asked all the time.
                Thread.sleep(RETRY_MS)
            }
            ended = true
        }
    }

    fun add(timeUs: Long, data: ByteArray) = synchronized(lock) {
        queue.addLast(Piece(timeUs, data))
        queuedBytes += data.size
        while (queuedBytes > maxQueuedBytes) drop()
        lock.notifyAll()
    }

    fun flush() = synchronized(lock) {
        queue.clear()
        queuedBytes = 0
        flushed = true
        lock.notifyAll()
    }

    fun stop() = synchronized(lock) {
        stopped = true
        lock.notifyAll()
    }

    private fun drop() {
        val piece = queue.removeFirst()
        queuedBytes -= piece.data.size - piece.offset
    }

    private fun stream() {
        val track = buildTrack()
        try {
            track.setPreferredDevice(device)
            play(track)
        } finally {
            runCatching { track.pause() }
            track.release()
        }
    }

    private fun buildTrack(): AudioTrack {
        val format = AudioFormat.Builder()
            .setSampleRate(pcm.sampleRate)
            .setChannelMask(channelMask(pcm.channels))
            .setEncoding(pcm.encoding)
            .build()
        val smallest = AudioTrack.getMinBufferSize(
            pcm.sampleRate, format.channelMask, pcm.encoding,
        )
        check(smallest > 0) { "This sound does not fit the device" }
        return AudioTrack.Builder()
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                    .build(),
            )
            .setAudioFormat(format)
            .setBufferSizeInBytes(maxOf(smallest * 2, pcm.sampleRate / 10 * pcm.frameBytes))
            .setTransferMode(AudioTrack.MODE_STREAM)
            .build()
    }

    private fun play(track: AudioTrack) {
        val map = FrameMap(pcm.sampleRate)
        val guard = DriftGuard()
        val stamp = AudioTimestamp()
        val silence = ByteArray(pcm.sampleRate / 50 * pcm.frameBytes)
        var written = 0L
        var started = false
        var skipToUs = Long.MIN_VALUE
        var silentFrames = 0L
        // Measured again only once the last change can be heard.
        var measureFrom = 0L
        var usedVolume = -1f
        var usedSpeed = 1f

        fun write(data: ByteArray, offset: Int, size: Int): Int {
            val count = track.write(data, offset, size, AudioTrack.WRITE_BLOCKING)
            check(count >= 0) { "The device stopped taking sound" }
            written += count / pcm.frameBytes
            return count
        }

        while (true) {
            var piece: Piece? = null
            val restart = synchronized(lock) {
                if (stopped) return
                val wait = !flushed && (queue.isEmpty() || !clock.playing)
                if (wait) {
                    if (!clock.playing && track.playState == AudioTrack.PLAYSTATE_PLAYING) {
                        track.pause()
                    }
                    lock.wait(WAIT_MS)
                }
                if (stopped) return
                flushed.also { flushed = false }
            }
            if (restart) {
                track.pause()
                track.flush()
                map.clear()
                guard.reset()
                written = 0
                started = false
                skipToUs = Long.MIN_VALUE
                silentFrames = 0
                measureFrom = 0
            }
            if (!clock.playing) continue
            val nowUs = clock.nowUs(System.nanoTime())
            if (nowUs == null) {
                synchronized(lock) { if (!stopped && !flushed) lock.wait(WAIT_MS) }
                continue
            }
            if (volume != usedVolume) {
                usedVolume = volume
                track.setVolume(usedVolume)
            }
            if (speed != usedSpeed) {
                usedSpeed = speed
                runCatching {
                    track.playbackParams = PlaybackParams().setSpeed(usedSpeed).setPitch(1f)
                }
            }
            if (track.playState != AudioTrack.PLAYSTATE_PLAYING) track.play()
            if (!started) skipToUs = nowUs + START_LATENCY_US

            synchronized(lock) {
                while (true) {
                    val next = queue.firstOrNull() ?: break
                    val left = next.data.size - next.offset
                    if (skipToUs > next.timeUs) {
                        val early = skipToUs - next.timeUs
                        val skip = (map.framesOf(early) * pcm.frameBytes).coerceAtMost(left.toLong())
                        if (skip.toInt() == left) {
                            drop()
                            continue
                        }
                        next.offset += skip.toInt()
                        next.timeUs += pcm.usOf(skip.toInt())
                        queuedBytes -= skip.toInt()
                        skipToUs = Long.MIN_VALUE
                    }
                    piece = next
                    break
                }
            }
            val next = piece ?: continue
            if (!started) {
                started = true
                silentFrames = map.framesOf((next.timeUs - nowUs - START_LATENCY_US).coerceAtLeast(0))
            }
            if (silentFrames > 0) {
                val frames = min(silentFrames, (silence.size / pcm.frameBytes).toLong())
                map.mark(written, next.timeUs - map.usOf(silentFrames))
                write(silence, 0, frames.toInt() * pcm.frameBytes)
                silentFrames -= frames
                continue
            }

            map.mark(written, next.timeUs)
            val size = min(next.data.size - next.offset, silence.size)
            val count = write(next.data, next.offset, size)
            synchronized(lock) {
                // Gone if the player jumped elsewhere meanwhile.
                if (queue.firstOrNull() === next) {
                    next.offset += count
                    next.timeUs += pcm.usOf(count)
                    queuedBytes -= count
                    if (next.offset >= next.data.size) drop()
                }
            }

            val now = System.nanoTime()
            if (written < measureFrom || !track.getTimestamp(stamp)) continue
            val age = (now - stamp.nanoTime) / 1000
            if (stamp.framePosition < measureFrom || age !in 0..MAX_AGE_US) continue
            val heard = map.timeAt(stamp.framePosition + map.framesOf((age * usedSpeed).toLong()))
            val mainUs = clock.nowUs(now)
            measureFrom = stamp.framePosition + map.framesOf(MEASURE_EVERY_US)
            if (heard == null || mainUs == null) continue
            val change = guard.correction(heard, mainUs)
            if (change > 0) silentFrames = map.framesOf(change.coerceAtMost(MAX_CHANGE_US))
            if (change < 0) skipToUs = next.timeUs - change.coerceAtLeast(-MAX_CHANGE_US)
            if (change != 0L) measureFrom = written + silentFrames + map.framesOf(MEASURE_EVERY_US)
        }
    }

    private companion object {
        const val MAX_QUEUED_SECONDS = 4
        const val WAIT_MS = 20L
        const val RETRY_MS = 2_000L
        const val START_LATENCY_US = 150_000L
        const val MEASURE_EVERY_US = 700_000L
        const val MAX_AGE_US = 1_000_000L
        const val MAX_CHANGE_US = 2_000_000L

        @OptIn(UnstableApi::class)
        fun channelMask(channels: Int): Int = Util.getAudioTrackChannelConfig(channels).also {
            check(it != AudioFormat.CHANNEL_INVALID)
        }
    }
}
