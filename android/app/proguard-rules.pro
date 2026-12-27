# Keep Pigeon/Flutter runtime bridge and modular Kotlin libraries safe under R8.
-keep class dev.personal.mediahub.platform.** { *; }
-keep class dev.personal.mediahub.device.** { *; }
-keep class dev.personal.mediahub.permissions.** { *; }
-keep class dev.personal.mediahub.notifications.** { *; }
-keep class dev.personal.mediahub.storage.** { *; }
-keep class dev.personal.mediahub.media.** { *; }

# The FFmpeg decoder calls back into these by name from native code.
-keep class io.github.anilbeesetti.nextlib.** { *; }
-keep class androidx.media3.decoder.** { *; }
