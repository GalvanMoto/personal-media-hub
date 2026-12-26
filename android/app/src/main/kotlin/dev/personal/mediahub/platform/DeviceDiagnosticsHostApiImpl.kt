package dev.personal.mediahub.platform

import android.content.Context
import android.os.Build
import dev.personal.mediahub.device.DeviceDiagnosticsProvider

class DeviceDiagnosticsHostApiImpl(
    private val context: Context,
) : DeviceDiagnosticsHostApi {
    private val provider = DeviceDiagnosticsProvider(context)

    override fun getDeviceDiagnostics(): DeviceDiagnosticsDto {
        val s = provider.collect()
        return DeviceDiagnosticsDto(
            manufacturer = s.manufacturer,
            brand = s.brand,
            model = s.model,
            device = s.device,
            androidVersion = s.androidVersion,
            apiLevel = s.apiLevel.toLong(),
            securityPatch = s.securityPatch,
            colorOsVersion = s.colorOsVersion,
            isOplusFamily = s.isOplusFamily,
            supportedAbis = s.supportedAbis,
            displayWidthPx = s.displayWidthPx.toLong(),
            displayHeightPx = s.displayHeightPx.toLong(),
            refreshRateHz = s.refreshRateHz,
            supportedHdrTypes = s.supportedHdrTypes,
            hardwareVideoDecoders = s.hardwareVideoDecoders,
            hardwareAudioDecoders = s.hardwareAudioDecoders,
            audioOutputs = s.audioOutputs,
            storageTotalBytes = s.storageTotalBytes,
            storageAvailableBytes = s.storageAvailableBytes,
            isIgnoringBatteryOptimizations = s.isIgnoringBatteryOptimizations,
            notificationsEnabled = s.notificationsEnabled,
            isNetworkConnected = s.isNetworkConnected,
            isWifiConnected = s.isWifiConnected,
            permissionStatuses = s.permissionStatuses,
        )
    }

    override fun getSystemPalette(): SystemPaletteDto? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return null
        fun argb(colorRes: Int): Long = context.getColor(colorRes).toLong() and 0xFFFFFFFFL
        return SystemPaletteDto(
            accent100 = argb(android.R.color.system_accent1_100),
            accent200 = argb(android.R.color.system_accent1_200),
            accent600 = argb(android.R.color.system_accent1_600),
            accent800 = argb(android.R.color.system_accent1_800),
            accent900 = argb(android.R.color.system_accent1_900),
        )
    }
}
