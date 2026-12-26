package dev.personal.mediahub.casting

/**
 * Phase 1 architectural contract ONLY.
 * Phase 6 will implement Google Cast (`media3-cast`), DLNA/UPnP (`jUPnP 4.x`),
 * and the ephemeral Wi-Fi IPv4 LAN HTTP Range server here.
 */
interface CastControllerContract {
    val protocolName: String
}
