package dev.personal.mediahub.media

import android.content.Context
import android.media.AudioDeviceCallback
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.os.Handler
import android.os.Looper
import androidx.annotation.OptIn
import androidx.media3.common.util.UnstableApi
import androidx.media3.exoplayer.ExoPlayer

enum class OutputKind { SPEAKER, WIRED, BLUETOOTH, OTHER }

data class SoundOutput(val id: Int, val name: String, val kind: OutputKind, val selected: Boolean)

/**
 * The devices sound is sent to. With none chosen, Android decides as usual. Use from the
 * main thread.
 *
 * Android lets apps reach one classic Bluetooth device at a time, so a second one is
 * never in this list. Sharing between LE Audio devices is done in Android's own settings.
 */
@OptIn(UnstableApi::class)
object SharedOutputs {
    var onChange: (() -> Unit)? = null

    /** Devices that get a copy, next to the one the player itself uses. */
    @Volatile
    internal var extras: List<AudioDeviceInfo> = emptyList()
        private set

    private var manager: AudioManager? = null
    private var player: ExoPlayer? = null
    private var chosen = emptySet<Int>()

    private val deviceCallback = object : AudioDeviceCallback() {
        override fun onAudioDevicesAdded(added: Array<out AudioDeviceInfo>) = changed()
        override fun onAudioDevicesRemoved(removed: Array<out AudioDeviceInfo>) = changed()
    }

    fun list(context: Context): List<SoundOutput> = devices(context).map {
        SoundOutput(
            id = it.id,
            name = it.productName?.toString().orEmpty(),
            kind = kindOf(it.type)!!,
            selected = it.id in chosen,
        )
    }

    fun choose(context: Context, ids: Set<Int>) {
        watch(context)
        chosen = ids
        route()
    }

    internal fun attach(context: Context, player: ExoPlayer) {
        watch(context)
        this.player = player
        route()
    }

    internal fun detach(player: ExoPlayer) {
        if (this.player === player) this.player = null
    }

    fun watch(context: Context) {
        if (manager != null) return
        manager = managerOf(context).also {
            it.registerAudioDeviceCallback(deviceCallback, Handler(Looper.getMainLooper()))
        }
    }

    private fun changed() {
        val present = manager?.let(::devicesOf).orEmpty().map { it.id }.toSet()
        val left = chosen.intersect(present)
        if (left.size < chosen.size) {
            // With one device left there is nothing to share, so Android decides again.
            chosen = if (left.size > 1) left else emptySet()
        }
        route()
        onChange?.invoke()
    }

    private fun route() {
        // Bluetooth is heard latest. The others can wait for it, but it cannot catch up.
        val devices = manager?.let(::devicesOf).orEmpty()
            .filter { it.id in chosen }
            .sortedBy { if (kindOf(it.type) == OutputKind.BLUETOOTH) 0 else 1 }
        extras = devices.drop(1)
        player?.setPreferredAudioDevice(devices.firstOrNull())
    }

    private fun devices(context: Context) = devicesOf(managerOf(context))

    private fun devicesOf(manager: AudioManager) =
        manager.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
            .filter { kindOf(it.type) != null }
            .distinctBy { it.type to it.productName?.toString() }

    private fun managerOf(context: Context) =
        context.applicationContext.getSystemService(Context.AUDIO_SERVICE) as AudioManager

    internal fun kindOf(type: Int): OutputKind? = when (type) {
        AudioDeviceInfo.TYPE_BUILTIN_SPEAKER -> OutputKind.SPEAKER
        AudioDeviceInfo.TYPE_WIRED_HEADSET,
        AudioDeviceInfo.TYPE_WIRED_HEADPHONES,
        AudioDeviceInfo.TYPE_LINE_ANALOG,
        AudioDeviceInfo.TYPE_USB_HEADSET,
        AudioDeviceInfo.TYPE_USB_DEVICE,
        AudioDeviceInfo.TYPE_USB_ACCESSORY,
        -> OutputKind.WIRED
        AudioDeviceInfo.TYPE_BLUETOOTH_A2DP,
        AudioDeviceInfo.TYPE_HEARING_AID,
        AudioDeviceInfo.TYPE_BLE_HEADSET,
        AudioDeviceInfo.TYPE_BLE_SPEAKER,
        -> OutputKind.BLUETOOTH
        AudioDeviceInfo.TYPE_HDMI, AudioDeviceInfo.TYPE_HDMI_ARC, AudioDeviceInfo.TYPE_HDMI_EARC,
        -> OutputKind.OTHER
        // Earpiece, calls and Android's own internal ones.
        else -> null
    }
}
