import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Kunci rilis hanya ada di komputer pembuat rilis (android/key.properties, tidak
// di-commit). Dibuat dengan: bash tool/buat_kunci_rilis.sh
val kunciRilis = Properties().apply {
    val berkas = rootProject.file("key.properties")
    if (berkas.exists()) berkas.inputStream().use { load(it) }
}

android {
    namespace = "id.montirgo.montirgo"
    // flutter_local_notifications 23 butuh compileSdk 37.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // Dibutuhkan flutter_local_notifications (notifikasi status pesanan).
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "id.montirgo.montirgo"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (!kunciRilis.isEmpty) {
            create("release") {
                storeFile = rootProject.file(kunciRilis.getProperty("storeFile"))
                storePassword = kunciRilis.getProperty("storePassword")
                keyAlias = kunciRilis.getProperty("keyAlias")
                keyPassword = kunciRilis.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // Tanpa key.properties build rilis tetap bisa dicoba, tetapi
            // memakai kunci debug: jangan dibagikan.
            if (kunciRilis.isEmpty) {
                logger.warn("PERINGATAN: android/key.properties belum ada, rilis memakai kunci debug.")
            }
            signingConfig = signingConfigs.getByName(if (kunciRilis.isEmpty) "debug" else "release")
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

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
