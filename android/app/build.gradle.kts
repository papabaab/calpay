import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Made once by tool/create_signing_key.sh, outside the repository.
val signingFolder = File(
    System.getenv("CALPAY_SIGNING") ?: "${System.getProperty("user.home")}/Calpay-signing",
)

android {
    namespace = "com.papabaab.calpay"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // Needed by flutter_local_notifications.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Final since 25 December 2026: changing it means reinstalling and losing the data.
        applicationId = "com.papabaab.calpay"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["appLabel"] = "Calpay"
    }

    signingConfigs {
        create("release") {
            val secrets = File(signingFolder, "key.properties")
            if (secrets.exists()) {
                val password = Properties()
                    .apply { secrets.inputStream().use { load(it) } }
                    .getProperty("storePassword")
                storeFile = File(signingFolder, "calpay.p12")
                storePassword = password
                keyAlias = "calpay"
                keyPassword = password
            }
        }
    }

    buildTypes {
        debug {
            applicationIdSuffix = ".debug"
            manifestPlaceholders["appLabel"] = "Calpay debug"
        }
        release {
            // Without the key, the build fails. It never falls back on another
            // key, which no phone would accept as an update.
            signingConfig = signingConfigs.getByName("release")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}
