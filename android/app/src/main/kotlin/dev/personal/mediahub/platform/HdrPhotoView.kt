package dev.personal.mediahub.platform

import android.app.Activity
import android.content.Context
import android.content.pm.ActivityInfo
import android.graphics.ImageDecoder
import android.hardware.display.DisplayManager
import android.net.Uri
import android.os.Build
import android.util.Log
import android.view.Display
import android.view.View
import android.widget.ImageView
import dev.personal.mediahub.storage.hasGainMapMark
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import java.util.concurrent.Executors
import kotlin.math.roundToInt

/**
 * Photos with a gain map: a second, small picture that says how much brighter than normal
 * white each part may glow. OPPO calls this ProXDR and saves it in Android's own Ultra HDR
 * format, so any app can show it from Android 14.
 */
object HdrPhotos {
    fun canShow(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE) return false
        val display = context.getSystemService(DisplayManager::class.java)
            ?.getDisplay(Display.DEFAULT_DISPLAY) ?: return false
        return display.isHdr && display.isHdrSdrRatioAvailable
    }

    /** Looks only at the start of the file, so it is quick for photos of any size. */
    fun hasGainMap(context: Context, contentUri: String): Boolean = runCatching {
        context.contentResolver.openInputStream(Uri.parse(contentUri))?.use { stream ->
            val head = ByteArray(HEAD_BYTES)
            var read = 0
            while (read < head.size) {
                val more = stream.read(head, read, head.size - read)
                if (more < 0) break
                read += more
            }
            hasGainMapMark(head, read)
        } ?: false
    }.getOrDefault(false)

    private const val HEAD_BYTES = 256 * 1024
}

class HdrPhotoFactory(private val activity: Activity) :
    PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    /** Views on screen now. The window is only in HDR while there is one. */
    private var showing = 0

    override fun create(context: Context, viewId: Int, args: Any?): PlatformView =
        HdrPhotoView(context, args as String)

    private fun showHdr(change: Int) {
        showing += change
        activity.window.colorMode =
            if (showing > 0) ActivityInfo.COLOR_MODE_HDR else ActivityInfo.COLOR_MODE_DEFAULT
    }

    private inner class HdrPhotoView(context: Context, uri: String) : PlatformView {
        private val picture = ImageView(context).apply {
            scaleType = ImageView.ScaleType.FIT_CENTER
            importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
        }
        private var gone = false
        private var counted = false

        init {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                decoder.execute {
                    // The normal photo is below, so nothing is lost if this fails.
                    val photo = if (gone) null else try {
                        ImageDecoder.decodeBitmap(
                            ImageDecoder.createSource(context.contentResolver, Uri.parse(uri)),
                        ) { decoder, info, _ ->
                            val longest = maxOf(info.size.width, info.size.height)
                            if (longest > MAX_EDGE) {
                                val scale = MAX_EDGE.toFloat() / longest
                                decoder.setTargetSize(
                                    (info.size.width * scale).roundToInt().coerceAtLeast(1),
                                    (info.size.height * scale).roundToInt().coerceAtLeast(1),
                                )
                            }
                        }
                    } catch (e: Throwable) { // Running out of memory is not an Exception.
                        Log.w("HdrPhoto", "Not shown in HDR: ${e.javaClass.simpleName}")
                        null
                    }
                    if (photo != null) activity.runOnUiThread {
                        if (!gone && photo.hasGainmap()) {
                            counted = true
                            showHdr(1)
                            picture.setImageBitmap(photo)
                        }
                    }
                }
            }
        }

        override fun getView(): View = picture

        override fun dispose() {
            gone = true
            picture.setImageDrawable(null)
            if (counted) showHdr(-1)
            counted = false
        }
    }

    companion object {
        const val VIEW_TYPE = "dev.personal.mediahub/hdr_photo"
        private const val MAX_EDGE = 4096
        private val decoder = Executors.newSingleThreadExecutor()
    }
}
