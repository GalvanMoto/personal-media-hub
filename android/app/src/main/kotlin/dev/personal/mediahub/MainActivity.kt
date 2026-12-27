package dev.personal.mediahub

import android.content.Intent
import android.os.Bundle
import dev.personal.mediahub.media.PlaybackClient
import dev.personal.mediahub.notifications.AppNotificationManager
import dev.personal.mediahub.permissions.PermissionManager
import dev.personal.mediahub.platform.ConnectivityEventHandler
import dev.personal.mediahub.platform.DeviceDiagnosticsHostApi
import dev.personal.mediahub.platform.DeviceDiagnosticsHostApiImpl
import dev.personal.mediahub.platform.HdrPhotoFactory
import dev.personal.mediahub.platform.MediaLibraryHostApi
import dev.personal.mediahub.platform.MediaLibraryHostApiImpl
import dev.personal.mediahub.platform.PermissionsHostApi
import dev.personal.mediahub.platform.PermissionsHostApiImpl
import dev.personal.mediahub.platform.PlaybackHostApi
import dev.personal.mediahub.platform.PlaybackHostApiImpl
import dev.personal.mediahub.platform.SystemEventChannels
import dev.personal.mediahub.platform.VideoSurfaceFactory
import dev.personal.mediahub.storage.SafFileManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel

/**
 * Thin host activity bridging Flutter Pigeon APIs and EventChannels
 * to modular Kotlin libraries under `android/native/`.
 *
 * Stays a FlutterActivity: FlutterFragmentActivity reports only a finished back gesture,
 * so pages could not follow the finger.
 */
class MainActivity : FlutterActivity() {
    private lateinit var permissionManager: PermissionManager
    private lateinit var notificationManager: AppNotificationManager
    private lateinit var safFileManager: SafFileManager
    private var mediaLibraryHostApi: MediaLibraryHostApiImpl? = null
    private var playbackClient: PlaybackClient? = null

    private var scanSink: EventChannel.EventSink? = null
    private var changeSink: EventChannel.EventSink? = null
    private var permissionSink: EventChannel.EventSink? = null
    private var connectivityHandler: ConnectivityEventHandler? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // Android can start a second copy on top of a permission or delete prompt. Two copies
        // would write to one database, so the new one makes way for the one below.
        if (!isTaskRoot) finish()
        super.onCreate(savedInstanceState)
        if (!isFinishing) useSmoothestDisplayMode()
    }

    /** Many phones keep apps that do not ask at 60 Hz. */
    private fun useSmoothestDisplayMode() {
        @Suppress("DEPRECATION")
        val display = windowManager.defaultDisplay ?: return
        val now = display.mode
        val best = display.supportedModes
            .filter { it.physicalWidth == now.physicalWidth && it.physicalHeight == now.physicalHeight }
            .maxByOrNull { it.refreshRate } ?: return
        if (best.refreshRate > now.refreshRate + 1) {
            window.attributes = window.attributes.apply { preferredDisplayModeId = best.modeId }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        permissionManager = PermissionManager(applicationContext).apply {
            attachActivity(this@MainActivity)
            onPermissionsChanged = {
                permissionSink?.success(System.currentTimeMillis())
            }
        }
        notificationManager = AppNotificationManager(applicationContext)
        safFileManager = SafFileManager(applicationContext).apply {
            attachActivity(this@MainActivity)
        }

        val mediaImpl = MediaLibraryHostApiImpl(
            context = applicationContext,
            permissionManager = permissionManager,
            notificationManager = notificationManager,
            safFileManager = safFileManager,
            scanSinkProvider = { scanSink },
            changeSinkProvider = { changeSink },
        )
        mediaLibraryHostApi = mediaImpl

        DeviceDiagnosticsHostApi.setUp(messenger, DeviceDiagnosticsHostApiImpl(applicationContext))
        PermissionsHostApi.setUp(messenger, PermissionsHostApiImpl(permissionManager))
        MediaLibraryHostApi.setUp(messenger, mediaImpl)

        val playback = PlaybackClient(applicationContext).also { playbackClient = it }
        PlaybackHostApi.setUp(messenger, PlaybackHostApiImpl(playback))
        flutterEngine.platformViewsController.registry
            .registerViewFactory(VideoSurfaceFactory.VIEW_TYPE, VideoSurfaceFactory(playback))
        flutterEngine.platformViewsController.registry
            .registerViewFactory(HdrPhotoFactory.VIEW_TYPE, HdrPhotoFactory(this))
        SystemEventChannels.registerEventChannel(
            messenger,
            SystemEventChannels.PLAYBACK_EVENTS,
            SystemEventChannels.createSimpleStreamHandler { events ->
                playback.sink = events?.let { sink -> { event -> sink.success(event) } }
            },
        )

        SystemEventChannels.registerEventChannel(
            messenger,
            SystemEventChannels.SCAN_EVENTS,
            SystemEventChannels.createSimpleStreamHandler { scanSink = it },
        )
        SystemEventChannels.registerEventChannel(
            messenger,
            SystemEventChannels.CHANGE_EVENTS,
            SystemEventChannels.createSimpleStreamHandler { changeSink = it },
        )
        SystemEventChannels.registerEventChannel(
            messenger,
            SystemEventChannels.PERMISSION_EVENTS,
            SystemEventChannels.createSimpleStreamHandler { permissionSink = it },
        )
        connectivityHandler = ConnectivityEventHandler(applicationContext).also {
            SystemEventChannels.registerEventChannel(
                messenger,
                SystemEventChannels.CONNECTIVITY_EVENTS,
                it,
            )
        }
    }

    override fun onResume() {
        super.onResume()
        if (::permissionManager.isInitialized) {
            permissionManager.attachActivity(this)
            permissionSink?.success(System.currentTimeMillis())
        }
        if (::safFileManager.isInitialized) {
            safFileManager.attachActivity(this)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (::permissionManager.isInitialized) {
            permissionManager.onRequestPermissionsResult(requestCode)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        if (::safFileManager.isInitialized) {
            safFileManager.onActivityResult(requestCode, resultCode, data)
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        DeviceDiagnosticsHostApi.setUp(messenger, null)
        PermissionsHostApi.setUp(messenger, null)
        MediaLibraryHostApi.setUp(messenger, null)
        PlaybackHostApi.setUp(messenger, null)
        playbackClient?.release()
        playbackClient = null
        connectivityHandler?.onCancel(null)
        connectivityHandler = null
        mediaLibraryHostApi?.dispose()
        mediaLibraryHostApi = null
        if (::permissionManager.isInitialized) {
            permissionManager.attachActivity(null)
        }
        if (::safFileManager.isInitialized) {
            safFileManager.attachActivity(null)
        }
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
