package dev.personal.mediahub.platform

import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.os.Build
import android.os.Handler
import android.os.Looper
import dev.personal.mediahub.BuildConfig
import dev.personal.mediahub.notifications.AppNotificationManager
import dev.personal.mediahub.permissions.PermissionManager
import dev.personal.mediahub.permissions.PermissionState
import dev.personal.mediahub.storage.ExifReader
import dev.personal.mediahub.storage.MediaStoreIndexer
import dev.personal.mediahub.storage.MediaStoreObserver
import dev.personal.mediahub.storage.PhotoEditSpec
import dev.personal.mediahub.storage.PhotoEditor
import dev.personal.mediahub.storage.SafFileManager
import dev.personal.mediahub.storage.ScanEventListener
import dev.personal.mediahub.storage.ThumbnailCacheManager
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import java.util.concurrent.Executors
import java.util.concurrent.LinkedBlockingDeque
import java.util.concurrent.ThreadPoolExecutor
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean

class PermissionsHostApiImpl(
    private val permissionManager: PermissionManager,
) : PermissionsHostApi {
    override fun getAllPermissionStatuses(): List<PermissionEntryDto> {
        return permissionManager.getAllStatuses().map { entry ->
            PermissionEntryDto(
                key = entry.key,
                androidPermission = entry.androidPermission,
                category = entry.category,
                title = entry.title,
                rationale = entry.rationale,
                status = entry.status.toDto(),
                canRequestInApp = entry.canRequestInApp,
            )
        }
    }

    override fun requestPermission(
        permissionKey: String,
        callback: (Result<PermissionStatusDto>) -> Unit,
    ) {
        permissionManager.requestPermission(permissionKey) { state ->
            callback(Result.success(state.toDto()))
        }
    }

    override fun openAppSettings() = permissionManager.openAppSettings()
    override fun openNotificationSettings() = permissionManager.openNotificationSettings()
    override fun openBatteryOptimizationSettings() = permissionManager.openBatteryOptimizationSettings()

    private fun PermissionState.toDto(): PermissionStatusDto = when (this) {
        PermissionState.GRANTED -> PermissionStatusDto.GRANTED
        PermissionState.DENIED -> PermissionStatusDto.DENIED
        PermissionState.PERMANENTLY_DENIED -> PermissionStatusDto.PERMANENTLY_DENIED
        PermissionState.LIMITED_ACCESS -> PermissionStatusDto.LIMITED_ACCESS
        PermissionState.RESTRICTED -> PermissionStatusDto.RESTRICTED
        PermissionState.NOT_REQUESTED -> PermissionStatusDto.NOT_REQUESTED
        PermissionState.NOT_APPLICABLE -> PermissionStatusDto.NOT_APPLICABLE
    }
}

class MediaLibraryHostApiImpl(
    private val context: Context,
    private val permissionManager: PermissionManager,
    private val notificationManager: AppNotificationManager,
    private val safFileManager: SafFileManager,
    private val scanSinkProvider: () -> EventChannel.EventSink?,
    private val changeSinkProvider: () -> EventChannel.EventSink?,
) : MediaLibraryHostApi {
    private val workerExecutor = Executors.newCachedThreadPool()

    // Reading pictures takes memory and processor time, so only a few run at once.
    private val thumbnailExecutor = newestFirstExecutor(threads = 4)
    private val previewExecutor = newestFirstExecutor(threads = 2)
    private val readyExecutor = Executors.newSingleThreadExecutor { task ->
        Thread(task, "small-pictures").apply { priority = Thread.MIN_PRIORITY }
    }
    private val readying = AtomicBoolean(false)
    private val mainHandler = Handler(Looper.getMainLooper())
    private val thumbnailCache = ThumbnailCacheManager(context)
    private val exifReader = ExifReader(context)
    private val photoEditor = PhotoEditor(context)

    private val indexer = MediaStoreIndexer(
        context = context,
        listener = object : ScanEventListener {
            override fun onEvent(payload: Map<String, Any?>) {
                scanSinkProvider()?.success(payload)
                if (payload["type"] == "completed") keepSmallPicturesReady()
            }
        },
        onProgressNotify = { scanned, total, label ->
            notificationManager.showScanProgress(scanned, total, label)
        },
        onCompleteNotify = { videos, audio, images ->
            notificationManager.showScanComplete(videos, audio, images)
        },
        onErrorNotify = { message ->
            notificationManager.showScanError(message)
        },
    )

    private val observer = MediaStoreObserver(context) { changedTypes ->
        changeSinkProvider()?.success(
            mapOf(
                "types" to changedTypes.toList(),
                "timestampMs" to System.currentTimeMillis(),
            ),
        )
    }

    override fun startScan(
        notifyProgress: Boolean,
        lastVideoGen: Long?,
        lastAudioGen: Long?,
        lastImageGen: Long?,
    ) {
        indexer.startScan(
            canReadVideo = permissionManager.hasVideoReadAccess(),
            canReadAudio = permissionManager.hasAudioReadAccess(),
            canReadImages = permissionManager.hasImageReadAccess(),
            notifyProgress = notifyProgress,
            lastVideoGen = lastVideoGen,
            lastAudioGen = lastAudioGen,
            lastImageGen = lastImageGen,
        )
    }

    /**
     * Makes the smallest picture of every photo and video ahead of time, newest first, so a
     * fast scroll never meets an empty tile. One at a time, and never while the screen is
     * waiting for pictures of its own.
     */
    private fun keepSmallPicturesReady() {
        if (!readying.compareAndSet(false, true)) return
        runCatching {
            readyExecutor.execute {
                try {
                    val files = MediaStoreIndexer.newestPictures(
                        context,
                        images = permissionManager.hasImageReadAccess(),
                        videos = permissionManager.hasVideoReadAccess(),
                    )
                    for ((uri, type) in files) {
                        while (thumbnailExecutor.activeCount > 0) Thread.sleep(30)
                        if (context.cacheDir.usableSpace < MIN_FREE_BYTES) break
                        thumbnailCache.getOrCreateThumbnail(uri, type, SMALL_PX, SMALL_PX)
                    }
                } catch (_: InterruptedException) {
                    // The app is closing. The rest is made after the next scan.
                } finally {
                    readying.set(false)
                }
            }
        }.onFailure { readying.set(false) }
    }

    override fun cancelScan() {
        indexer.cancel()
        notificationManager.cancelScanNotification()
    }

    override fun startMediaObserver() = observer.start()
    override fun stopMediaObserver() = observer.stop()

    override fun getThumbnailPath(
        contentUri: String,
        mediaType: String,
        widthPx: Long,
        heightPx: Long,
        callback: (Result<String?>) -> Unit,
    ) {
        thumbnailExecutor.execute {
            val path = thumbnailCache.getOrCreateThumbnail(
                contentUriString = contentUri,
                mediaType = mediaType,
                widthPx = widthPx.toInt(),
                heightPx = heightPx.toInt(),
            )
            mainHandler.post { callback(Result.success(path)) }
        }
    }

    override fun smallPicturePaths(
        contentUris: List<String>,
        mediaType: String,
        callback: (Result<List<String?>>) -> Unit,
    ) {
        workerExecutor.execute {
            val paths = contentUris.map {
                thumbnailCache.existingThumbnail(it, mediaType, SMALL_PX, SMALL_PX)
            }
            mainHandler.post { callback(Result.success(paths)) }
        }
    }

    override fun getImagePreviewPath(
        contentUri: String,
        maxEdgePx: Long,
        callback: (Result<String?>) -> Unit,
    ) {
        previewExecutor.execute {
            val path = thumbnailCache.getOrCreateImagePreview(contentUri, maxEdgePx.toInt())
            mainHandler.post { callback(Result.success(path)) }
        }
    }

    override fun readImageExif(contentUri: String, callback: (Result<ExifDataDto?>) -> Unit) {
        workerExecutor.execute {
            val snap = exifReader.read(contentUri)
            val dto = snap?.let {
                ExifDataDto(
                    cameraMake = it.cameraMake,
                    cameraModel = it.cameraModel,
                    takenAtMs = it.takenAtMs,
                    iso = it.iso?.toLong(),
                    aperture = it.aperture,
                    shutterSpeed = it.shutterSpeed,
                    focalLengthMm = it.focalLengthMm,
                    orientationDeg = it.orientationDeg?.toLong(),
                    colorSpace = it.colorSpace,
                    gpsLatitude = it.gpsLatitude,
                    gpsLongitude = it.gpsLongitude,
                )
            }
            mainHandler.post { callback(Result.success(dto)) }
        }
    }

    override fun isHdrPhoto(contentUri: String, callback: (Result<Boolean>) -> Unit) {
        workerExecutor.execute {
            val hdr = HdrPhotos.canShow(context) && HdrPhotos.hasGainMap(context, contentUri)
            mainHandler.post { callback(Result.success(hdr)) }
        }
    }

    override fun savePhotoCopy(
        contentUri: String,
        edit: PhotoEditDto,
        callback: (Result<String>) -> Unit,
    ) {
        // One at a time: a full-size photo takes a lot of memory.
        previewExecutor.execute {
            val result = try {
                check(Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) { "Needs Android 10" }
                Result.success(
                    photoEditor.saveCopy(
                        contentUri,
                        PhotoEditSpec(
                            matrix = edit.matrix,
                            cropLeft = edit.cropLeft,
                            cropTop = edit.cropTop,
                            cropWidth = edit.cropWidth,
                            cropHeight = edit.cropHeight,
                            turns = edit.turns.toInt(),
                            mirrored = edit.mirrored,
                            vignette = edit.vignette,
                            grain = edit.grain,
                            straighten = edit.straighten,
                            tone = edit.tone,
                            frame = edit.frame,
                            frameColor = edit.frameColor.toInt(),
                            ontoPhoto = edit.ontoPhoto,
                            overPhoto = edit.overPhoto,
                        ),
                    ),
                )
            } catch (e: Throwable) { // Running out of memory is not an Exception.
                Result.failure(FlutterError("save_failed", e.message ?: e.javaClass.simpleName))
            }
            mainHandler.post { callback(result) }
        }
    }

    override fun findFaces(contentUri: String, callback: (Result<List<FaceBoxDto>>) -> Unit) {
        previewExecutor.execute {
            val faces = runCatching { photoEditor.findFaces(contentUri) }.getOrDefault(emptyList())
                .map { FaceBoxDto(it.left, it.top, it.width, it.height) }
            mainHandler.post { callback(Result.success(faces)) }
        }
    }

    override fun openPhoneEditor(contentUri: String, mimeType: String): Boolean =
        photoEditor.openPhoneEditor(contentUri, mimeType)

    override fun getThumbnailCacheSizeBytes(callback: (Result<Long>) -> Unit) {
        workerExecutor.execute {
            val bytes = thumbnailCache.getCacheSizeBytes()
            mainHandler.post { callback(Result.success(bytes)) }
        }
    }

    override fun clearThumbnailCache(callback: (Result<Unit>) -> Unit) {
        workerExecutor.execute {
            thumbnailCache.clearCache()
            mainHandler.post { callback(Result.success(Unit)) }
        }
    }

    override fun openWithSystem(contentUri: String, mimeType: String): Boolean =
        safFileManager.openWithSystem(contentUri, mimeType)

    override fun shareContentUris(
        uris: List<String>,
        mimeType: String,
        title: String?,
    ): Boolean = safFileManager.shareContentUris(uris, mimeType, title)

    override fun pickSafFolder(callback: (Result<SafFolderDto?>) -> Unit) {
        safFileManager.pickSafFolder { folder ->
            callback(
                Result.success(
                    folder?.let {
                        SafFolderDto(
                            uri = it.uri,
                            displayName = it.displayName,
                            canWrite = it.canWrite,
                            persistedAtMs = it.persistedAtMs,
                        )
                    },
                ),
            )
        }
    }

    override fun getGrantedSafFolders(): List<SafFolderDto> {
        return safFileManager.getGrantedSafFolders().map {
            SafFolderDto(
                uri = it.uri,
                displayName = it.displayName,
                canWrite = it.canWrite,
                persistedAtMs = it.persistedAtMs,
            )
        }
    }

    override fun revokeSafFolder(treeUri: String) = safFileManager.revokeSafFolder(treeUri)

    override fun listSafDirectory(
        treeUri: String,
        parentDocumentUri: String?,
        callback: (Result<List<SafEntryDto>>) -> Unit,
    ) {
        workerExecutor.execute {
            val entries = safFileManager.listSafDirectory(treeUri, parentDocumentUri).map {
                SafEntryDto(
                    uri = it.uri,
                    name = it.name,
                    mimeType = it.mimeType,
                    isDirectory = it.isDirectory,
                    sizeBytes = it.sizeBytes,
                    lastModifiedMs = it.lastModifiedMs,
                )
            }
            mainHandler.post { callback(Result.success(entries)) }
        }
    }

    override fun deleteMediaUris(contentUris: List<String>, callback: (Result<Boolean>) -> Unit) {
        safFileManager.deleteMediaUris(contentUris) { ok ->
            callback(Result.success(ok))
        }
    }

    override fun deleteSafDocument(documentUri: String, callback: (Result<Boolean>) -> Unit) {
        workerExecutor.execute {
            val ok = safFileManager.deleteSafDocument(documentUri)
            mainHandler.post { callback(Result.success(ok)) }
        }
    }

    override fun renameSafDocument(
        documentUri: String,
        newName: String,
        callback: (Result<String?>) -> Unit,
    ) {
        workerExecutor.execute {
            val renamed = safFileManager.renameSafDocument(documentUri, newName)
            mainHandler.post { callback(Result.success(renamed)) }
        }
    }

    override fun createSafFolder(
        parentDocumentUri: String,
        name: String,
        callback: (Result<String?>) -> Unit,
    ) {
        workerExecutor.execute {
            val created = safFileManager.createSafFolder(parentDocumentUri, name)
            mainHandler.post { callback(Result.success(created)) }
        }
    }

    override fun copySafDocument(
        sourceUri: String,
        destinationFolderUri: String,
        displayName: String,
        mimeType: String,
        callback: (Result<String?>) -> Unit,
    ) {
        workerExecutor.execute {
            val copied = safFileManager.copySafDocument(
                sourceUri,
                destinationFolderUri,
                displayName,
                mimeType,
            )
            mainHandler.post { callback(Result.success(copied)) }
        }
    }

    override fun moveSafDocument(
        sourceUri: String,
        destinationFolderUri: String,
        displayName: String,
        mimeType: String,
        callback: (Result<String?>) -> Unit,
    ) {
        workerExecutor.execute {
            val moved = safFileManager.moveSafDocument(
                sourceUri,
                destinationFolderUri,
                displayName,
                mimeType,
            )
            mainHandler.post { callback(Result.success(moved)) }
        }
    }

    override fun getCloudConfigurationStatus(): CloudConfigStatusDto {
        val oauthConfigured = BuildConfig.GOOGLE_OAUTH_CLIENT_ID.isNotBlank()
        val message = if (oauthConfigured) {
            "OAuth client ID configured. Drive/YouTube account flows activate in the Cloud phase."
        } else {
            "GOOGLE_OAUTH_CLIENT_ID is not configured in this build. " +
                "Configure Google Cloud Console credentials per docs/API_CONFIGURATION.md before connecting accounts."
        }
        return CloudConfigStatusDto(
            googleOAuthConfigured = oauthConfigured,
            castSdkIntegrated = false,
            message = message,
        )
    }

    fun dispose() {
        observer.stop()
        indexer.shutdown()
        workerExecutor.shutdownNow()
        readyExecutor.shutdownNow()
        thumbnailExecutor.shutdownNow()
        previewExecutor.shutdownNow()
    }

    /** After a fast scroll, what is on screen now loads before what has already passed. */
    private fun newestFirstExecutor(threads: Int): ThreadPoolExecutor {
        val queue = object : LinkedBlockingDeque<Runnable>() {
            override fun offer(e: Runnable): Boolean = offerFirst(e)
        }
        return ThreadPoolExecutor(threads, threads, 30L, TimeUnit.SECONDS, queue) { task ->
            Thread(task, "pictures").apply { priority = Thread.NORM_PRIORITY - 1 }
        }.apply { allowCoreThreadTimeOut(true) }
    }

    private companion object {
        /** The smallest size in RealThumbnail, which shows these while scrolling fast. */
        const val SMALL_PX = 192
        const val MIN_FREE_BYTES = 500L * 1024 * 1024
    }
}

class ConnectivityEventHandler(context: Context) : EventChannel.StreamHandler {
    private val cm = context.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
    private val mainHandler = Handler(Looper.getMainLooper())
    private var sink: EventChannel.EventSink? = null
    private var registered = false

    private val callback = object : ConnectivityManager.NetworkCallback() {
        override fun onAvailable(network: Network) = pushState()
        override fun onLost(network: Network) = pushState()
        override fun onCapabilitiesChanged(network: Network, caps: NetworkCapabilities) = pushState()
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        sink = events
        pushState()
        if (!registered && cm != null) {
            runCatching {
                cm?.registerDefaultNetworkCallback(callback)
                registered = true
            }
        }
    }

    override fun onCancel(arguments: Any?) {
        sink = null
        if (registered && cm != null) {
            runCatching { cm?.unregisterNetworkCallback(callback) }
            registered = false
        }
    }

    private fun pushState() {
        val network = cm?.activeNetwork
        val caps = network?.let { cm.getNetworkCapabilities(it) }
        val connected = caps?.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) == true &&
            caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED)
        val wifi = caps?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) == true
        mainHandler.post {
            sink?.success(mapOf("connected" to connected, "wifi" to wifi))
        }
    }
}

object SystemEventChannels {
    const val SCAN_EVENTS = "dev.personal.mediahub/media_scan_events"
    const val CHANGE_EVENTS = "dev.personal.mediahub/media_change_events"
    const val PERMISSION_EVENTS = "dev.personal.mediahub/permission_events"
    const val CONNECTIVITY_EVENTS = "dev.personal.mediahub/connectivity_events"
    const val PLAYBACK_EVENTS = "dev.personal.mediahub/playback_events"

    fun createSimpleStreamHandler(
        onSinkChanged: (EventChannel.EventSink?) -> Unit,
    ): EventChannel.StreamHandler = object : EventChannel.StreamHandler {
        override fun onListen(arguments: Any?, events: EventChannel.EventSink?) = onSinkChanged(events)
        override fun onCancel(arguments: Any?) = onSinkChanged(null)
    }

    fun registerEventChannel(
        messenger: BinaryMessenger,
        name: String,
        handler: EventChannel.StreamHandler,
    ) {
        EventChannel(messenger, name).setStreamHandler(handler)
    }
}
