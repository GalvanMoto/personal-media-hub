pluginManagement {
    val flutterSdkPath = run {
        val properties = java.util.Properties()
        file("local.properties").inputStream().use { properties.load(it) }
        val path = properties.getProperty("flutter.sdk")
        require(path != null) { "flutter.sdk not set in local.properties" }
        path
    }

    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")

    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    id("com.android.application") version "9.3.1" apply false
    id("com.android.library") version "9.3.1" apply false
    id("org.jetbrains.kotlin.android") version "2.4.20" apply false
}

include(":app")
include(":native:device")
project(":native:device").projectDir = file("native/device")
include(":native:permissions")
project(":native:permissions").projectDir = file("native/permissions")
include(":native:notifications")
project(":native:notifications").projectDir = file("native/notifications")
include(":native:storage")
project(":native:storage").projectDir = file("native/storage")
include(":native:media")
project(":native:media").projectDir = file("native/media")
