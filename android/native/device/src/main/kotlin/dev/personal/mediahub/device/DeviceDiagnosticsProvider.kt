package dev.personal.mediahub.device

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.hardware.display.DisplayManager
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.media.MediaCodecList
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.Build
import android.os.Environment
import android.os.PowerManager
import android.os.StatFs
import android.view.Display
import android.view.WindowManager
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat

/**
 * Immutable snapshot of real hardware, OS, ColorOS, display HDR, codec, audio,
 * storage, battery optimization, notifications, connectivity, and permission state.
 */
data class DeviceSnapshot(
    val manufacturer: String,
    val brand: String,
    val model: String,
    val device: String,
    val androidVersion: String,
    val apiLevel: Int,
    val securityPatch: String,
    val colorOsVersion: String?,
    val isOplusFamily: Boolean,
    val supportedAbis: List<String>,
    val displayWidthPx: Int,
    val displayHeightPx: Int,
    val refreshRateHz: Double,
    val supportedHdrTypes: List<String>,
    val hardwareVideoDecoders: List<String>,
    val hardwareAudioDecoders: List<String>,
    val audioOutputs: List<String>,
    val storageTotalBytes: Long,
    val storageAvailableBytes: Long,
    val isIgnoringBatteryOptimizations: Boolean,
    val notificationsEnabled: Boolean,
    val isNetworkConnected: Boolean,
    val isWifiConnected: Boolean,
    val permissionStatuses: Map<String, Boolean>,
)

/**
 * Queries actual device capabilities at runtime rather than assuming OEM defaults.
 */
class DeviceDiagnosticsProvider(private val context: Context) {

    fun collect(): DeviceSnapshot {
        val display = resolveDefaultDisplay()
        val displayMode = display?.mode
        val (videoDecoders, audioDecoders) = inspectHardwareDecoders()
        val (totalBytes, availableBytes) = inspectInternalStorage()
        val (connected, wifi) = inspectNetwork()
        val colorOsVersion = readColorOsVersion()
        val makerLower = Build.MANUFACTURER.lowercase()
        val isOplusFamily = colorOsVersion != null ||
            makerLower.contains("oppo") ||
            makerLower.contains("realme") ||
            makerLower.contains("oneplus")

        return DeviceSnapshot(
            manufacturer = Build.MANUFACTURER,
            brand = Build.BRAND,
            model = Build.MODEL,
            device = Build.DEVICE,
            androidVersion = Build.VERSION.RELEASE,
            apiLevel = Build.VERSION.SDK_INT,
            securityPatch = Build.VERSION.SECURITY_PATCH,
            colorOsVersion = colorOsVersion,
            isOplusFamily = isOplusFamily,
            supportedAbis = Build.SUPPORTED_ABIS.toList(),
            displayWidthPx = displayMode?.physicalWidth ?: 0,
            displayHeightPx = displayMode?.physicalHeight ?: 0,
            refreshRateHz = displayMode?.refreshRate?.toDouble() ?: 0.0,
            supportedHdrTypes = inspectHdrTypes(display),
            hardwareVideoDecoders = videoDecoders,
            hardwareAudioDecoders = audioDecoders,
            audioOutputs = inspectAudioOutputs(),
            storageTotalBytes = totalBytes,
            storageAvailableBytes = availableBytes,
            isIgnoringBatteryOptimizations = inspectBatteryOptimization(),
            notificationsEnabled = NotificationManagerCompat.from(context).areNotificationsEnabled(),
            isNetworkConnected = connected,
            isWifiConnected = wifi,
            permissionStatuses = inspectPermissions(),
        )
    }

    private fun resolveDefaultDisplay(): Display? {
        val displayManager =
            context.getSystemService(Context.DISPLAY_SERVICE) as? DisplayManager
        val fromManager = displayManager?.getDisplay(Display.DEFAULT_DISPLAY)
        if (fromManager != null) return fromManager

        @Suppress("DEPRECATION")
        val windowManager =
            context.getSystemService(Context.WINDOW_SERVICE) as? WindowManager
        @Suppress("DEPRECATION")
        return windowManager?.defaultDisplay
    }

    private fun inspectHdrTypes(display: Display?): List<String> {
        val hdrTypes = display?.hdrCapabilities?.supportedHdrTypes ?: return emptyList()
        return hdrTypes.map { type ->
            when (type) {
                Display.HdrCapabilities.HDR_TYPE_DOLBY_VISION -> "Dolby Vision"
                Display.HdrCapabilities.HDR_TYPE_HDR10 -> "HDR10"
                Display.HdrCapabilities.HDR_TYPE_HLG -> "HLG"
                Display.HdrCapabilities.HDR_TYPE_HDR10_PLUS -> "HDR10+"
                else -> "Unknown ($type)"
            }
        }.distinct()
    }

    private fun inspectHardwareDecoders(): Pair<List<String>, List<String>> {
        val videoDecoders = linkedSetOf<String>()
        val audioDecoders = linkedSetOf<String>()

        val codecs = runCatching {
            MediaCodecList(MediaCodecList.REGULAR_CODECS).codecInfos
        }.getOrElse { emptyArray() }

        for (info in codecs) {
            if (info.isEncoder) continue
            val isHardware = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                info.isHardwareAccelerated
            } else {
                val lower = info.name.lowercase()
                !lower.startsWith("omx.google.") && !lower.startsWith("c2.android.")
            }
            if (!isHardware) continue

            for (mime in info.supportedTypes) {
                when {
                    mime.startsWith("video/") -> videoDecoders.add("$mime (${info.name})")
                    mime.startsWith("audio/") -> audioDecoders.add("$mime (${info.name})")
                }
            }
        }
        return videoDecoders.sorted() to audioDecoders.sorted()
    }

    private fun inspectAudioOutputs(): List<String> {
        val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
            ?: return emptyList()
        val devices = audioManager.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
        return devices.map { device ->
            val name = mapAudioDeviceType(device.type)
            val label = device.productName?.toString()?.takeIf { it.isNotBlank() }
            if (label != null) "$name — $label" else name
        }.distinct()
    }

    private fun mapAudioDeviceType(type: Int): String = when (type) {
        AudioDeviceInfo.TYPE_BUILTIN_SPEAKER -> "Built-in Speaker"
        AudioDeviceInfo.TYPE_BUILTIN_EARPIECE -> "Earpiece"
        AudioDeviceInfo.TYPE_TELEPHONY -> "Telephony"
        AudioDeviceInfo.TYPE_WIRED_HEADSET -> "Wired Headset"
        AudioDeviceInfo.TYPE_WIRED_HEADPHONES -> "Wired Headphones"
        AudioDeviceInfo.TYPE_BLUETOOTH_A2DP -> "Bluetooth A2DP"
        AudioDeviceInfo.TYPE_BLUETOOTH_SCO -> "Bluetooth SCO"
        AudioDeviceInfo.TYPE_USB_DEVICE,
        AudioDeviceInfo.TYPE_USB_HEADSET, -> "USB Audio"
        AudioDeviceInfo.TYPE_HDMI,
        AudioDeviceInfo.TYPE_HDMI_ARC, -> "HDMI Audio"
        else -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            when (type) {
                AudioDeviceInfo.TYPE_HDMI_EARC -> "HDMI eARC"
                AudioDeviceInfo.TYPE_BLE_HEADSET,
                AudioDeviceInfo.TYPE_BLE_SPEAKER, -> "Bluetooth LE Audio"
                else -> "Output ($type)"
            }
        } else {
            "Output ($type)"
        }
    }

    private fun inspectInternalStorage(): Pair<Long, Long> {
        return runCatching {
            val stat = StatFs(Environment.getDataDirectory().path)
            stat.totalBytes to stat.availableBytes
        }.getOrElse { 0L to 0L }
    }

    private fun inspectBatteryOptimization(): Boolean {
        val pm = context.getSystemService(Context.POWER_SERVICE) as? PowerManager ?: return false
        return pm.isIgnoringBatteryOptimizations(context.packageName)
    }

    private fun inspectNetwork(): Pair<Boolean, Boolean> {
        val cm = context.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
            ?: return false to false
        val network = cm.activeNetwork ?: return false to false
        val caps = cm.getNetworkCapabilities(network) ?: return false to false
        val connected = caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) &&
            caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED)
        val wifi = caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)
        return connected to wifi
    }

    private fun inspectPermissions(): Map<String, Boolean> {
        val statuses = linkedMapOf<String, Boolean>()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            statuses["READ_MEDIA_VIDEO"] = isGranted(Manifest.permission.READ_MEDIA_VIDEO)
            statuses["READ_MEDIA_AUDIO"] = isGranted(Manifest.permission.READ_MEDIA_AUDIO)
            statuses["READ_MEDIA_IMAGES"] = isGranted(Manifest.permission.READ_MEDIA_IMAGES)
            statuses["POST_NOTIFICATIONS"] = isGranted(Manifest.permission.POST_NOTIFICATIONS)
            statuses["NEARBY_WIFI_DEVICES"] = isGranted(Manifest.permission.NEARBY_WIFI_DEVICES)
        } else {
            statuses["READ_EXTERNAL_STORAGE"] =
                isGranted(Manifest.permission.READ_EXTERNAL_STORAGE)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            statuses["READ_MEDIA_VISUAL_USER_SELECTED"] =
                isGranted(Manifest.permission.READ_MEDIA_VISUAL_USER_SELECTED)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            statuses["BLUETOOTH_CONNECT"] = isGranted(Manifest.permission.BLUETOOTH_CONNECT)
        }
        return statuses
    }

    private fun isGranted(permission: String): Boolean =
        ContextCompat.checkSelfPermission(context, permission) == PackageManager.PERMISSION_GRANTED

    private fun readColorOsVersion(): String? {
        val candidates = listOf(
            "ro.build.version.oplusrom",
            "ro.build.version.opporom",
            "ro.rom.different.version",
        )
        return runCatching {
            val sysProps = Class.forName("android.os.SystemProperties")
            val getMethod = sysProps.getMethod("get", String::class.java)
            candidates.firstNotNullOfOrNull { key ->
                (getMethod.invoke(null, key) as? String)?.trim()?.takeIf { it.isNotEmpty() }
            }
        }.getOrNull()
    }
}
