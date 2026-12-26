package dev.personal.mediahub.platform

import android.content.Context
import dev.personal.mediahub.device.DeviceDiagnosticsProvider

/**
 * Thin Pigeon adapter translating domain [dev.personal.mediahub.device.DeviceSnapshot]
 * into generated [DeviceDiagnosticsDto] without coupling `:native:device` to Flutter.
 */
class DeviceDiagnosticsHostApiImpl(
    private val context: Context,
) : DeviceDiagnosticsHostApi {
    private val provider = DeviceDiagnosticsProvider(context)

    override fun getDeviceDiagnostics(): DeviceDiagnosticsDto {
        val snapshot = provider.collect()
        return DeviceDiagnosticsDto(
            manufacturer = snapshot.manufacturer,
            brand = snapshot.brand,
            model = snapshot.model,
            device = snapshot.device,
            androidVersion = snapshot.androidVersion,
            apiLevel = snapshot.apiLevel.toLong(),
            securityPatch = snapshot.securityPatch,
            colorOsVersion = snapshot.colorOsVersion,
            supportedAbis = snapshot.supportedAbis,
            displayWidthPx = snapshot.displayWidthPx.toLong(),
            displayHeightPx = snapshot.displayHeightPx.toLong(),
            refreshRateHz = snapshot.refreshRateHz,
            supportedHdrTypes = snapshot.supportedHdrTypes,
            hardwareVideoDecoders = snapshot.hardwareVideoDecoders,
            hardwareAudioDecoders = snapshot.hardwareAudioDecoders,
            audioOutputs = snapshot.audioOutputs,
            storageTotalBytes = snapshot.storageTotalBytes,
            storageAvailableBytes = snapshot.storageAvailableBytes,
            permissionStatuses = snapshot.permissionStatuses,
        )
    }
}
