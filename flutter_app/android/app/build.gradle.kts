import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing comes from android/key.properties, which is git-ignored and
// never committed (see docs/RELEASE_GUIDE.md). It holds:
//   storeFile=<path to your upload keystore .jks>
//   storePassword=...
//   keyAlias=upload
//   keyPassword=...
val keystoreProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) FileInputStream(file).use { load(it) }
}
val hasReleaseKey = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
    .all { !keystoreProperties.getProperty(it).isNullOrBlank() }

android {
    namespace = "com.lulama.lulama"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Permanent Google Play identity: it can never change after the first
        // upload (a new ID would be a different app to Play and to phones).
        applicationId = "com.lulama.lulama"
        minSdk = 24
        // Flutter's default (API 36), which meets Google Play's target-API rule.
        targetSdk = flutter.targetSdkVersion
        // From pubspec.yaml "version: <versionName>+<versionCode>".
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            if (hasReleaseKey) {
                signingConfig = signingConfigs.getByName("release")
            } else {
                // Lets you build and sideload without a key. Google Play rejects
                // debug-signed uploads, so create key.properties before publishing.
                logger.warn("LULAMA: android/key.properties not found, signing this release build with the DEBUG key. Do not upload it to Google Play.")
                signingConfig = signingConfigs.getByName("debug")
            }
            // Code shrinking + resource shrinking (R8). Keep rules for LULAMA's
            // own native code are in proguard-rules.pro; plugins ship their own.
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
