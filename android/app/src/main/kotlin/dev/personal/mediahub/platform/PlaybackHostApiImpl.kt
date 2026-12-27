package dev.personal.mediahub.platform

import android.content.Context
import android.view.SurfaceView
import android.view.View
import androidx.media3.common.Player
import dev.personal.mediahub.media.OutputKind
import dev.personal.mediahub.media.PlayableItem
import dev.personal.mediahub.media.PlaybackClient
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory

class PlaybackHostApiImpl(private val client: PlaybackClient) : PlaybackHostApi {
    override fun attach() = client.attach()

    override fun open(items: List<PlayableItemDto>, startIndex: Long, startPositionMs: Long) =
        client.open(
            items.map { PlayableItem(it.id, it.uri, it.title, it.artist, it.isVideo) },
            startIndex.toInt(),
            startPositionMs,
        )

    override fun play() = client.play()
    override fun pause() = client.pause()
    override fun seekTo(positionMs: Long) = client.seekTo(positionMs)
    override fun skipNext() = client.skipNext()
    override fun skipPrevious() = client.skipPrevious()
    override fun skipTo(index: Long) = client.skipTo(index.toInt())
    override fun setSpeed(speed: Double) = client.setSpeed(speed.toFloat())

    override fun setRepeatMode(mode: RepeatModeDto) = client.setRepeatMode(
        when (mode) {
            RepeatModeDto.OFF -> Player.REPEAT_MODE_OFF
            RepeatModeDto.ONE -> Player.REPEAT_MODE_ONE
            RepeatModeDto.ALL -> Player.REPEAT_MODE_ALL
        },
    )

    override fun setShuffle(enabled: Boolean) = client.setShuffle(enabled)
    override fun selectTrack(id: String) = client.selectTrack(id)
    override fun disableSubtitles() = client.disableSubtitles()
    override fun stop() = client.stop()

    override fun audioOutputs(): List<AudioOutputDto> = client.outputs().map {
        AudioOutputDto(
            id = it.id.toLong(),
            name = it.name,
            kind = when (it.kind) {
                OutputKind.SPEAKER -> AudioOutputKindDto.SPEAKER
                OutputKind.WIRED -> AudioOutputKindDto.WIRED
                OutputKind.BLUETOOTH -> AudioOutputKindDto.BLUETOOTH
                OutputKind.OTHER -> AudioOutputKindDto.OTHER
            },
            selected = it.selected,
        )
    }

    override fun chooseAudioOutputs(ids: List<Long>) =
        client.chooseOutputs(ids.map(Long::toInt).toSet())

    override fun openBluetoothSharing() = client.openBluetoothSharing()
}

/** Android's own video surface, which keeps HDR and hardware decoding intact. */
class VideoSurfaceFactory(private val client: PlaybackClient) :
    PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context: Context, viewId: Int, args: Any?): PlatformView =
        object : PlatformView {
            private val surface = SurfaceView(context).also(client::showVideoOn)

            override fun getView(): View = surface

            override fun dispose() = client.hideVideoFrom(surface)
        }

    companion object {
        const val VIEW_TYPE = "dev.personal.mediahub/video_surface"
    }
}
