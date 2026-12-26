package dev.personal.mediahub.notifications

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat

/**
 * Real Android notification channel manager and progress updater.
 * Only posts notifications backed by real ongoing work (e.g., MediaStore scan).
 * Strictly checks POST_NOTIFICATIONS on Android 13+ before posting.
 */
class AppNotificationManager(private val context: Context) {
    companion object {
        const val CHANNEL_SCAN = "pmh_media_scan"
        const val CHANNEL_UPLOADS = "pmh_uploads"
        const val CHANNEL_PLAYBACK = "pmh_playback"
        const val NOTIFICATION_ID_SCAN = 2001
    }

    init {
        ensureChannels()
    }

    fun ensureChannels() {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            ?: return

        val scanChannel = NotificationChannel(
            CHANNEL_SCAN,
            "Library Indexing",
            NotificationManager.IMPORTANCE_LOW,
        ).apply {
            description = "Shows progress while scanning real device media via MediaStore."
            setShowBadge(false)
        }

        val uploadChannel = NotificationChannel(
            CHANNEL_UPLOADS,
            "Cloud Uploads",
            NotificationManager.IMPORTANCE_LOW,
        ).apply {
            description = "Shows progress and results for Google Drive and YouTube uploads."
        }

        val playbackChannel = NotificationChannel(
            CHANNEL_PLAYBACK,
            "Media Playback",
            NotificationManager.IMPORTANCE_LOW,
        ).apply {
            description = "Playback session controls for lock screen and notification shade."
            setShowBadge(false)
        }

        manager.createNotificationChannels(listOf(scanChannel, uploadChannel, playbackChannel))
    }

    fun canPostNotifications(): Boolean {
        if (!NotificationManagerCompat.from(context).areNotificationsEnabled()) return false
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            ContextCompat.checkSelfPermission(
                context,
                Manifest.permission.POST_NOTIFICATIONS,
            ) == PackageManager.PERMISSION_GRANTED
        } else {
            true
        }
    }

    fun showScanProgress(scanned: Int, total: Int, phaseLabel: String) {
        if (!canPostNotifications()) return
        val builder = NotificationCompat.Builder(context, CHANNEL_SCAN)
            .setSmallIcon(android.R.drawable.stat_sys_download)
            .setContentTitle("Indexing device media")
            .setContentText(
                if (total > 0) "$phaseLabel ($scanned / $total)" else phaseLabel,
            )
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setProgress(total.coerceAtLeast(0), scanned.coerceAtLeast(0), total <= 0)

        runCatching {
            NotificationManagerCompat.from(context).notify(NOTIFICATION_ID_SCAN, builder.build())
        }
    }

    fun showScanComplete(videos: Int, audio: Int, images: Int) {
        if (!canPostNotifications()) return
        val builder = NotificationCompat.Builder(context, CHANNEL_SCAN)
            .setSmallIcon(android.R.drawable.stat_sys_download_done)
            .setContentTitle("Library scan complete")
            .setContentText("$videos videos · $audio audio · $images photos indexed")
            .setOngoing(false)
            .setAutoCancel(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)

        runCatching {
            NotificationManagerCompat.from(context).notify(NOTIFICATION_ID_SCAN, builder.build())
        }
    }

    fun showScanError(message: String) {
        if (!canPostNotifications()) return
        val builder = NotificationCompat.Builder(context, CHANNEL_SCAN)
            .setSmallIcon(android.R.drawable.stat_notify_error)
            .setContentTitle("Library scan failed")
            .setContentText(message)
            .setOngoing(false)
            .setAutoCancel(true)
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)

        runCatching {
            NotificationManagerCompat.from(context).notify(NOTIFICATION_ID_SCAN, builder.build())
        }
    }

    fun cancelScanNotification() {
        NotificationManagerCompat.from(context).cancel(NOTIFICATION_ID_SCAN)
    }
}
