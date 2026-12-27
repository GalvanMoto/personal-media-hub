package dev.personal.mediahub.media

import android.app.PendingIntent
import android.content.Context
import android.os.Handler
import androidx.annotation.OptIn
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.common.util.UnstableApi
import androidx.media3.exoplayer.DefaultRenderersFactory
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.Renderer
import androidx.media3.exoplayer.audio.AudioRendererEventListener
import androidx.media3.exoplayer.audio.AudioSink
import androidx.media3.exoplayer.mediacodec.MediaCodecSelector
import androidx.media3.session.MediaSession
import androidx.media3.session.MediaSessionService
import com.google.common.util.concurrent.Futures
import com.google.common.util.concurrent.ListenableFuture
import io.github.anilbeesetti.nextlib.media3ext.ffdecoder.FfmpegAudioRenderer

/**
 * Holds the one player for videos and music, so starting either stops the other. As a
 * media session service it keeps music going in the background and gives Android the
 * lock-screen, notification and headset controls.
 */
@OptIn(UnstableApi::class)
class PlaybackService : MediaSessionService() {
    private var session: MediaSession? = null
    private var sharedPlayer: ExoPlayer? = null

    override fun onCreate() {
        super.onCreate()
        val audio = AudioAttributes.Builder()
            .setUsage(C.USAGE_MEDIA)
            .setContentType(C.AUDIO_CONTENT_TYPE_MUSIC)
            .build()
        val player = ExoPlayer.Builder(this, PlaybackRenderersFactory(this))
            .setAudioAttributes(audio, /* handleAudioFocus = */ true)
            .setHandleAudioBecomingNoisy(true)
            .setWakeMode(C.WAKE_MODE_LOCAL)
            .build()
        SharedOutputs.attach(this, player)
        sharedPlayer = player
        val builder = MediaSession.Builder(this, player).setCallback(OwnItemsOnly(packageName))
        packageManager.getLaunchIntentForPackage(packageName)?.let { intent ->
            builder.setSessionActivity(
                PendingIntent.getActivity(this, 0, intent, PendingIntent.FLAG_IMMUTABLE),
            )
        }
        session = builder.build()
        isRunning = true
    }

    override fun onGetSession(controllerInfo: MediaSession.ControllerInfo): MediaSession? = session

    override fun onDestroy() {
        isRunning = false
        sharedPlayer?.let(SharedOutputs::detach)
        sharedPlayer = null
        session?.run {
            player.release()
            release()
        }
        session = null
        super.onDestroy()
    }

    companion object {
        /** Whether something may still be playing from before the app was opened. */
        @Volatile
        var isRunning = false
            private set
    }
}

/**
 * The address of a file does not survive the trip to the session, so it travels in the
 * request and is put back here. Only this app may choose files: they are read with its
 * permissions.
 */
private class OwnItemsOnly(private val ownPackage: String) : MediaSession.Callback {
    override fun onAddMediaItems(
        mediaSession: MediaSession,
        controller: MediaSession.ControllerInfo,
        mediaItems: List<MediaItem>,
    ): ListenableFuture<List<MediaItem>> {
        if (controller.packageName != ownPackage) {
            return Futures.immediateFailedFuture(
                UnsupportedOperationException("Only this app can choose what to play"),
            )
        }
        return Futures.immediateFuture(
            mediaItems.map { it.buildUpon().setUri(it.requestMetadata.mediaUri).build() },
        )
    }
}

/**
 * Uses the phone's own decoders for picture and sound, and FFmpeg only for sound the
 * phone has no decoder for.
 */
@OptIn(UnstableApi::class)
private class PlaybackRenderersFactory(context: Context) : DefaultRenderersFactory(context) {
    init {
        setEnableDecoderFallback(true)
    }

    override fun buildAudioSink(
        context: Context,
        enableFloatOutput: Boolean,
        enableAudioOutputPlaybackParams: Boolean,
    ): AudioSink? = super.buildAudioSink(context, enableFloatOutput, enableAudioOutputPlaybackParams)
        ?.let(::SharingAudioSink)

    override fun buildAudioRenderers(
        context: Context,
        extensionRendererMode: Int,
        mediaCodecSelector: MediaCodecSelector,
        enableDecoderFallback: Boolean,
        audioSink: AudioSink,
        eventHandler: Handler,
        eventListener: AudioRendererEventListener,
        out: ArrayList<Renderer>,
    ) {
        super.buildAudioRenderers(
            context,
            extensionRendererMode,
            mediaCodecSelector,
            enableDecoderFallback,
            audioSink,
            eventHandler,
            eventListener,
            out,
        )
        // Last, so it is chosen only when nothing before it can play the track.
        out.add(FfmpegAudioRenderer(eventHandler, eventListener, audioSink))
    }
}
