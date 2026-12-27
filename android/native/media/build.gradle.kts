plugins {
    id("com.android.library")
    id("org.jetbrains.kotlin.android")
}

android {
    namespace = "dev.personal.mediahub.media"
    compileSdk = 36

    defaultConfig {
        minSdk = 26
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
}

kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
    }
}

// The decoder library is built against one exact Media3 version: raise both together.
val media3 = "1.11.1"

dependencies {
    implementation("androidx.core:core-ktx:1.16.0")
    implementation("androidx.media3:media3-exoplayer:$media3")
    implementation("androidx.media3:media3-session:$media3")
    // FFmpeg decoders for sound this phone cannot decode itself, such as Dolby Digital
    // Plus. GPL-3.0: fine for a personal build, not for one that is given to others.
    implementation("io.github.anilbeesetti:nextlib-media3ext:$media3-0.19.0")
    testImplementation("junit:junit:4.13.2")
}
