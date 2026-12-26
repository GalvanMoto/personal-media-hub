package dev.personal.mediahub

import dev.personal.mediahub.platform.DeviceDiagnosticsHostApi
import dev.personal.mediahub.platform.DeviceDiagnosticsHostApiImpl
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine

/**
 * Intentionally thin host activity.
 * All media, storage, casting, background, sharing, and diagnostics logic lives
 * in dedicated Kotlin modules under `android/native/`.
 */
class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        DeviceDiagnosticsHostApi.setUp(
            flutterEngine.dartExecutor.binaryMessenger,
            DeviceDiagnosticsHostApiImpl(applicationContext),
        )
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        DeviceDiagnosticsHostApi.setUp(
            flutterEngine.dartExecutor.binaryMessenger,
            null,
        )
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
