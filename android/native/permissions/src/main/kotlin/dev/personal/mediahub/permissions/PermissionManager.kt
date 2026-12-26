package dev.personal.mediahub.permissions

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat

enum class PermissionState {
    GRANTED,
    DENIED,
    PERMANENTLY_DENIED,
    LIMITED_ACCESS,
    RESTRICTED,
    NOT_REQUESTED,
    NOT_APPLICABLE,
}

data class PermissionEntry(
    val key: String,
    val androidPermission: String,
    val category: String,
    val title: String,
    val rationale: String,
    val status: PermissionState,
    val canRequestInApp: Boolean,
)

/**
 * Centralized Android permission manager supporting API 26–37, granular media
 * permissions, API 34+ partial visual selection, contextual requests, and
 * revocation detection.
 */
class PermissionManager(private val context: Context) {
    private val prefs = context.getSharedPreferences("pmh_permission_history", Context.MODE_PRIVATE)
    private var activeActivity: Activity? = null
    private var pendingCallback: ((PermissionState) -> Unit)? = null
    private var pendingKey: String? = null
    var onPermissionsChanged: (() -> Unit)? = null

    companion object {
        const val REQUEST_CODE_PERMISSION = 4101
        const val KEY_MEDIA_VIDEO = "media_video"
        const val KEY_MEDIA_AUDIO = "media_audio"
        const val KEY_MEDIA_IMAGES = "media_images"
        const val KEY_MEDIA_LOCATION = "media_location"
        const val KEY_LEGACY_STORAGE = "legacy_storage"
        const val KEY_NOTIFICATIONS = "notifications"
        const val KEY_NEARBY_WIFI = "nearby_wifi"
        const val KEY_BLUETOOTH_CONNECT = "bluetooth_connect"
    }

    fun attachActivity(activity: Activity?) {
        activeActivity = activity
    }

    fun getAllStatuses(): List<PermissionEntry> {
        return listOf(
            buildMediaVisualEntry(
                key = KEY_MEDIA_VIDEO,
                permission = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    Manifest.permission.READ_MEDIA_VIDEO
                } else {
                    Manifest.permission.READ_EXTERNAL_STORAGE
                },
                title = "Videos",
                rationale = "Indexes local videos via Android MediaStore without copying files.",
                applicable = Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU,
            ),
            buildSimpleEntry(
                key = KEY_MEDIA_AUDIO,
                permission = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    Manifest.permission.READ_MEDIA_AUDIO
                } else {
                    Manifest.permission.READ_EXTERNAL_STORAGE
                },
                category = "Media",
                title = "Audio & Music",
                rationale = "Indexes local songs, albums, artists, and artwork via MediaStore.",
                applicable = Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU,
            ),
            buildMediaVisualEntry(
                key = KEY_MEDIA_IMAGES,
                permission = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    Manifest.permission.READ_MEDIA_IMAGES
                } else {
                    Manifest.permission.READ_EXTERNAL_STORAGE
                },
                title = "Photos & Images",
                rationale = "Indexes local photos and supports Android selected-photo access.",
                applicable = Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU,
            ),
            buildSimpleEntry(
                key = KEY_LEGACY_STORAGE,
                permission = Manifest.permission.READ_EXTERNAL_STORAGE,
                category = "Media",
                title = "Shared Storage (Android 8–12)",
                rationale = "Legacy read permission used only below Android 13.",
                applicable = Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU,
            ),
            buildSimpleEntry(
                key = KEY_MEDIA_LOCATION,
                permission = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    Manifest.permission.ACCESS_MEDIA_LOCATION
                } else {
                    ""
                },
                category = "Media",
                title = "Photo Location (EXIF GPS)",
                rationale = "Optional. Allows displaying original GPS coordinates inside EXIF metadata.",
                applicable = Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q,
            ),
            buildNotificationEntry(),
            buildSimpleEntry(
                key = KEY_NEARBY_WIFI,
                permission = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    Manifest.permission.NEARBY_WIFI_DEVICES
                } else {
                    ""
                },
                category = "Casting & Devices",
                title = "Nearby Wi-Fi Devices",
                rationale = "Optional. Prepared for local TV & DLNA discovery (never used for location).",
                applicable = Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU,
            ),
            buildSimpleEntry(
                key = KEY_BLUETOOTH_CONNECT,
                permission = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    Manifest.permission.BLUETOOTH_CONNECT
                } else {
                    ""
                },
                category = "Casting & Devices",
                title = "Bluetooth Audio Devices",
                rationale = "Optional. Displays connected headset names in Diagnostics.",
                applicable = Build.VERSION.SDK_INT >= Build.VERSION_CODES.S,
            ),
        )
    }

    fun hasVideoReadAccess(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            isGranted(Manifest.permission.READ_MEDIA_VIDEO) || hasPartialVisualAccess()
        } else {
            isGranted(Manifest.permission.READ_EXTERNAL_STORAGE)
        }
    }

    fun hasAudioReadAccess(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            isGranted(Manifest.permission.READ_MEDIA_AUDIO)
        } else {
            isGranted(Manifest.permission.READ_EXTERNAL_STORAGE)
        }
    }

    fun hasImageReadAccess(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            isGranted(Manifest.permission.READ_MEDIA_IMAGES) || hasPartialVisualAccess()
        } else {
            isGranted(Manifest.permission.READ_EXTERNAL_STORAGE)
        }
    }

    fun hasPartialVisualAccess(): Boolean {
        return Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE &&
            isGranted(Manifest.permission.READ_MEDIA_VISUAL_USER_SELECTED)
    }

    fun requestPermission(key: String, callback: (PermissionState) -> Unit) {
        val entry = getAllStatuses().firstOrNull { it.key == key }
        if (entry == null || entry.status == PermissionState.NOT_APPLICABLE) {
            callback(PermissionState.NOT_APPLICABLE)
            return
        }
        if (entry.status == PermissionState.GRANTED) {
            callback(PermissionState.GRANTED)
            return
        }
        val activity = activeActivity
        if (activity == null) {
            callback(entry.status)
            return
        }

        val permsToRequest = if (
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE &&
            (key == KEY_MEDIA_VIDEO || key == KEY_MEDIA_IMAGES)
        ) {
            arrayOf(entry.androidPermission, Manifest.permission.READ_MEDIA_VISUAL_USER_SELECTED)
        } else {
            arrayOf(entry.androidPermission)
        }

        prefs.edit().putBoolean("requested_$key", true).apply()
        pendingKey = key
        pendingCallback = callback
        ActivityCompat.requestPermissions(activity, permsToRequest, REQUEST_CODE_PERMISSION)
    }

    fun onRequestPermissionsResult(requestCode: Int) {
        if (requestCode != REQUEST_CODE_PERMISSION) return
        val key = pendingKey
        val callback = pendingCallback
        pendingKey = null
        pendingCallback = null

        val updated = if (key != null) {
            getAllStatuses().firstOrNull { it.key == key }?.status ?: PermissionState.DENIED
        } else {
            PermissionState.DENIED
        }
        callback?.invoke(updated)
        onPermissionsChanged?.invoke()
    }

    fun openAppSettings() {
        val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
            data = Uri.fromParts("package", context.packageName, null)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        context.startActivity(intent)
    }

    fun openNotificationSettings() {
        val intent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
            putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        runCatching { context.startActivity(intent) }.onFailure { openAppSettings() }
    }

    fun openBatteryOptimizationSettings() {
        val intent = Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        runCatching { context.startActivity(intent) }.onFailure { openAppSettings() }
    }

    private fun buildNotificationEntry(): PermissionEntry {
        val notificationsEnabled = NotificationManagerCompat.from(context).areNotificationsEnabled()
        val status = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            if (isGranted(Manifest.permission.POST_NOTIFICATIONS) && notificationsEnabled) {
                PermissionState.GRANTED
            } else if (isGranted(Manifest.permission.POST_NOTIFICATIONS) && !notificationsEnabled) {
                PermissionState.RESTRICTED
            } else {
                evaluateDeniedState(KEY_NOTIFICATIONS, Manifest.permission.POST_NOTIFICATIONS)
            }
        } else {
            if (notificationsEnabled) PermissionState.GRANTED else PermissionState.RESTRICTED
        }

        return PermissionEntry(
            key = KEY_NOTIFICATIONS,
            androidPermission = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                Manifest.permission.POST_NOTIFICATIONS
            } else {
                ""
            },
            category = "Notifications",
            title = "Notifications",
            rationale = "Shows real library scan progress and prepares playback/upload notifications.",
            status = status,
            canRequestInApp = Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                status != PermissionState.PERMANENTLY_DENIED &&
                status != PermissionState.GRANTED,
        )
    }

    private fun buildMediaVisualEntry(
        key: String,
        permission: String,
        title: String,
        rationale: String,
        applicable: Boolean,
    ): PermissionEntry {
        if (!applicable) {
            return PermissionEntry(
                key = key,
                androidPermission = permission,
                category = "Media",
                title = title,
                rationale = rationale,
                status = PermissionState.NOT_APPLICABLE,
                canRequestInApp = false,
            )
        }
        val status = when {
            isGranted(permission) -> PermissionState.GRANTED
            hasPartialVisualAccess() -> PermissionState.LIMITED_ACCESS
            else -> evaluateDeniedState(key, permission)
        }
        return PermissionEntry(
            key = key,
            androidPermission = permission,
            category = "Media",
            title = title,
            rationale = rationale,
            status = status,
            canRequestInApp = status != PermissionState.GRANTED &&
                status != PermissionState.PERMANENTLY_DENIED,
        )
    }

    private fun buildSimpleEntry(
        key: String,
        permission: String,
        category: String,
        title: String,
        rationale: String,
        applicable: Boolean,
    ): PermissionEntry {
        if (!applicable || permission.isEmpty()) {
            return PermissionEntry(
                key = key,
                androidPermission = permission,
                category = category,
                title = title,
                rationale = rationale,
                status = PermissionState.NOT_APPLICABLE,
                canRequestInApp = false,
            )
        }
        val status = if (isGranted(permission)) {
            PermissionState.GRANTED
        } else {
            evaluateDeniedState(key, permission)
        }
        return PermissionEntry(
            key = key,
            androidPermission = permission,
            category = category,
            title = title,
            rationale = rationale,
            status = status,
            canRequestInApp = status != PermissionState.GRANTED &&
                status != PermissionState.PERMANENTLY_DENIED,
        )
    }

    private fun evaluateDeniedState(key: String, permission: String): PermissionState {
        val wasRequested = prefs.getBoolean("requested_$key", false)
        if (!wasRequested) return PermissionState.NOT_REQUESTED
        val activity = activeActivity ?: return PermissionState.DENIED
        val showRationale = ActivityCompat.shouldShowRequestPermissionRationale(activity, permission)
        return if (showRationale) PermissionState.DENIED else PermissionState.PERMANENTLY_DENIED
    }

    private fun isGranted(permission: String): Boolean =
        ContextCompat.checkSelfPermission(context, permission) == PackageManager.PERMISSION_GRANTED
}
