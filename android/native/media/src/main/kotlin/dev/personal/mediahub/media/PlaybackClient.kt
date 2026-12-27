package dev.personal.mediahub.media

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.view.SurfaceView
import androidx.annotation.OptIn
import androidx.core.content.ContextCompat
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.common.MediaMetadata
import androidx.media3.common.Player
import androidx.media3.common.TrackSelectionOverride
import androidx.media3.common.text.CueGroup
import androidx.media3.common.util.UnstableApi
import androidx.media3.session.MediaController
import androidx.media3.session.SessionToken
import com.google.common.util.concurrent.ListenableFuture

data class PlayableItem(
    val id: String,
    val uri: String,
    val title: String,
    val artist: String?,
    val isVideo: Boolean,
)

/**
 * The app's remote control for [PlaybackService]. Connects on first use, and reports what
 * the player does through [sink]. Call everything from the main thread.
 */
@OptIn(UnstableApi::class)
class PlaybackClient(private val context: Context) {
    var sink: ((Map<String, Any?>) -> Unit)? = null

    private val main = Handler(Looper.getMainLooper())
    private var connecting: ListenableFuture<MediaController>? = null
    private var controller: MediaController? = null
    private var surface: SurfaceView? = null
    private val waiting = ArrayDeque<(MediaController) -> Unit>()

    private val tick = object : Runnable {
        override fun run() {
            val player = controller ?: return
            sendState(player)
            if (player.isPlaying) main.postDelayed(this, TICK_MS)
        }
    }

    private val listener = object : Player.Listener {
        override fun onEvents(player: Player, events: Player.Events) {
            surface?.keepScreenOn = player.isPlaying
            main.removeCallbacks(tick)
            sendState(player)
            if (player.isPlaying) main.postDelayed(tick, TICK_MS)
        }

        override fun onCues(cueGroup: CueGroup) {
            val text = cueGroup.cues.mapNotNull { it.text?.toString() }.joinToString("\n")
            sink?.invoke(mapOf("type" to "cues", "text" to text))
        }
    }

    fun outputs(): List<SoundOutput> {
        SharedOutputs.watch(context)
        SharedOutputs.onChange = { sink?.invoke(mapOf("type" to "outputs")) }
        return SharedOutputs.list(context)
    }

    fun chooseOutputs(ids: Set<Int>) = SharedOutputs.choose(context, ids)

    /** Android's page for playing to two LE Audio devices, or else its Bluetooth page. */
    fun openBluetoothSharing() {
        for (action in listOf(AUDIO_SHARING_SETTINGS, Settings.ACTION_BLUETOOTH_SETTINGS)) {
            val opened = runCatching {
                context.startActivity(Intent(action).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            }.isSuccess
            if (opened) return
        }
    }

    /** Picks up music that kept playing while the app was closed. */
    fun attach() {
        if (!PlaybackService.isRunning) return
        withController { player ->
            val items = (0 until player.mediaItemCount).map { i ->
                val item = player.getMediaItemAt(i)
                mapOf(
                    "id" to item.mediaId,
                    "uri" to item.requestMetadata.mediaUri?.toString(),
                    "title" to item.mediaMetadata.title?.toString(),
                    "artist" to item.mediaMetadata.artist?.toString(),
                    "isVideo" to (item.mediaMetadata.mediaType == MediaMetadata.MEDIA_TYPE_VIDEO),
                )
            }
            if (items.isNotEmpty()) sink?.invoke(mapOf("type" to "queue", "items" to items))
            sendState(player)
        }
    }

    fun open(items: List<PlayableItem>, startIndex: Int, startPositionMs: Long) {
        if (items.isEmpty()) return
        val mediaItems = items.map(::toMediaItem)
        withController { player ->
            // Choices made for the previous file do not carry over.
            player.trackSelectionParameters = player.trackSelectionParameters.buildUpon()
                .clearOverrides()
                .setTrackTypeDisabled(C.TRACK_TYPE_TEXT, false)
                .build()
            player.setPlaybackSpeed(1f)
            if (items.any { it.isVideo }) {
                player.repeatMode = Player.REPEAT_MODE_OFF
                player.shuffleModeEnabled = false
            }
            player.setMediaItems(
                mediaItems,
                startIndex.coerceIn(items.indices),
                startPositionMs.coerceAtLeast(0),
            )
            player.prepare()
            player.play()
        }
    }

    fun play() = withController { player ->
        when (player.playbackState) {
            Player.STATE_ENDED -> player.seekToDefaultPosition()
            Player.STATE_IDLE -> player.prepare()
            else -> Unit
        }
        player.play()
    }

    fun pause() {
        controller?.pause()
    }

    fun seekTo(positionMs: Long) {
        controller?.seekTo(positionMs.coerceAtLeast(0))
    }

    fun skipNext() {
        controller?.seekToNext()
    }

    /** Back to the start of the song, or to the one before it when already there. */
    fun skipPrevious() {
        controller?.seekToPrevious()
    }

    fun skipTo(index: Int) {
        val player = controller ?: return
        if (index in 0 until player.mediaItemCount) {
            player.seekToDefaultPosition(index)
            player.play()
        }
    }

    fun setSpeed(speed: Float) {
        controller?.setPlaybackSpeed(speed.coerceIn(0.25f, 4f))
    }

    fun setRepeatMode(mode: Int) {
        controller?.repeatMode = mode
    }

    fun setShuffle(enabled: Boolean) {
        controller?.shuffleModeEnabled = enabled
    }

    /** Selects a track by the id sent in the state, "group:track". */
    fun selectTrack(id: String) {
        val player = controller ?: return
        val (groupIndex, trackIndex) = id.split(':').mapNotNull(String::toIntOrNull)
            .takeIf { it.size == 2 } ?: return
        val group = player.currentTracks.groups.getOrNull(groupIndex) ?: return
        if (trackIndex !in 0 until group.length) return
        player.trackSelectionParameters = player.trackSelectionParameters.buildUpon()
            .setTrackTypeDisabled(group.type, false)
            .setOverrideForType(TrackSelectionOverride(group.mediaTrackGroup, trackIndex))
            .build()
    }

    fun disableSubtitles() {
        val player = controller ?: return
        player.trackSelectionParameters = player.trackSelectionParameters.buildUpon()
            .clearOverridesOfType(C.TRACK_TYPE_TEXT)
            .setTrackTypeDisabled(C.TRACK_TYPE_TEXT, true)
            .build()
    }

    fun stop() {
        waiting.clear()
        controller?.run {
            stop()
            clearMediaItems()
        }
    }

    fun showVideoOn(view: SurfaceView) {
        surface = view
        withController { player -> if (surface === view) player.setVideoSurfaceView(view) }
    }

    fun hideVideoFrom(view: SurfaceView) {
        controller?.clearVideoSurfaceView(view)
        if (surface === view) surface = null
    }

    /** Lets go of the player. Music that is playing carries on in the service. */
    fun release() {
        sink = null
        SharedOutputs.onChange = null
        main.removeCallbacks(tick)
        waiting.clear()
        controller?.removeListener(listener)
        controller = null
        connecting?.let(MediaController::releaseFuture)
        connecting = null
    }

    private fun withController(block: (MediaController) -> Unit) {
        val ready = controller
        if (ready != null) {
            block(ready)
            return
        }
        waiting.addLast(block)
        if (connecting != null) return
        val token = SessionToken(context, ComponentName(context, PlaybackService::class.java))
        val future = MediaController.Builder(context, token)
            .setListener(object : MediaController.Listener {
                override fun onDisconnected(controller: MediaController) = lost()
            })
            .buildAsync()
        connecting = future
        future.addListener(
            {
                if (connecting === future) {
                    runCatching { future.get() }.onSuccess(::connected).onFailure { lost() }
                }
            },
            ContextCompat.getMainExecutor(context),
        )
    }

    private fun connected(player: MediaController) {
        controller = player
        player.addListener(listener)
        while (true) (waiting.removeFirstOrNull() ?: break)(player)
    }

    private fun lost() {
        main.removeCallbacks(tick)
        surface?.keepScreenOn = false
        controller = null
        connecting = null
        waiting.clear()
        sink?.invoke(mapOf("type" to "lost"))
    }

    private fun toMediaItem(item: PlayableItem): MediaItem {
        val uri = Uri.parse(item.uri)
        return MediaItem.Builder()
            .setMediaId(item.id)
            .setUri(uri)
            .setRequestMetadata(MediaItem.RequestMetadata.Builder().setMediaUri(uri).build())
            .setMediaMetadata(
                MediaMetadata.Builder()
                    .setTitle(item.title)
                    .setArtist(item.artist)
                    .setIsPlayable(true)
                    .setIsBrowsable(false)
                    .setMediaType(
                        if (item.isVideo) {
                            MediaMetadata.MEDIA_TYPE_VIDEO
                        } else {
                            MediaMetadata.MEDIA_TYPE_MUSIC
                        },
                    )
                    .build(),
            )
            .build()
    }

    private fun sendState(player: Player) {
        val send = sink ?: return
        val item = player.currentMediaItem ?: return
        val tracks = player.currentTracks
        val size = player.videoSize
        send(
            mapOf(
                "type" to "state",
                "id" to item.mediaId,
                "index" to player.currentMediaItemIndex,
                "artist" to player.mediaMetadata.artist?.toString(),
                "playing" to (player.playWhenReady && player.playbackState != Player.STATE_ENDED &&
                    player.playerError == null),
                "buffering" to (player.playbackState == Player.STATE_BUFFERING),
                "ended" to (player.playbackState == Player.STATE_ENDED),
                "positionMs" to player.currentPosition,
                "durationMs" to player.duration.takeIf { it != C.TIME_UNSET },
                "speed" to player.playbackParameters.speed.toDouble(),
                "repeatMode" to player.repeatMode,
                "shuffle" to player.shuffleModeEnabled,
                "videoWidth" to (size.width * size.pixelWidthHeightRatio).toInt(),
                "videoHeight" to size.height,
                "audioTracks" to tracksOf(player, C.TRACK_TYPE_AUDIO),
                "textTracks" to tracksOf(player, C.TRACK_TYPE_TEXT),
                "soundUnsupported" to (tracks.containsType(C.TRACK_TYPE_AUDIO) &&
                    !tracks.isTypeSupported(C.TRACK_TYPE_AUDIO, true)),
                "pictureUnsupported" to (tracks.containsType(C.TRACK_TYPE_VIDEO) &&
                    !tracks.isTypeSupported(C.TRACK_TYPE_VIDEO, true)),
                "error" to player.playerError?.let { errorKind(it.errorCode) },
            ),
        )
    }

    private fun tracksOf(player: Player, type: Int): List<Map<String, Any?>> {
        val result = ArrayList<Map<String, Any?>>()
        player.currentTracks.groups.forEachIndexed { groupIndex, group ->
            if (group.type != type) return@forEachIndexed
            for (trackIndex in 0 until group.length) {
                val format = group.getTrackFormat(trackIndex)
                val drawable = type != C.TRACK_TYPE_TEXT ||
                    !isPictureSubtitle(format.sampleMimeType, format.codecs)
                result += mapOf(
                    "id" to "$groupIndex:$trackIndex",
                    "name" to trackName(
                        format.label,
                        format.language,
                        if (type == C.TRACK_TYPE_AUDIO) format.channelCount else 0,
                        result.size + 1,
                    ),
                    "selected" to group.isTrackSelected(trackIndex),
                    "supported" to (drawable && group.isTrackSupported(trackIndex, true)),
                )
            }
        }
        return result
    }

    private companion object {
        const val TICK_MS = 500L
        const val AUDIO_SHARING_SETTINGS = "com.android.settings.BLUETOOTH_AUDIO_SHARING_SETTINGS"
    }
}
