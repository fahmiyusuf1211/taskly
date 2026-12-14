import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Keystore untuk build rilis.
//
// Tanpa berkas ini, build memakai debug keystore bawaan mesin yang
// membangunnya — dan itu masalah: kunci debug berbeda di tiap mesin, jadi
// APK hasil build di mesin lain tidak bisa dipasang menimpa APK lama
// ("App not installed as package appears to be invalid") dan login Google
// ditolak karena SHA-1 aplikasi tidak cocok dengan yang terdaftar di
// Google Cloud Console.
//
// Isi android/key.properties (tidak ikut git):
//   storeFile=keystore/taskly.jks
//   storePassword=...
//   keyAlias=...
//   keyPassword=...
val berkasKunci = rootProject.file("key.properties")
val adaKunci = berkasKunci.exists()
val kunci = Properties().apply {
    if (adaKunci) berkasKunci.inputStream().use { load(it) }
}

android {
    namespace = "com.example.taskly"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // Wajib untuk flutter_local_notifications (java.time API di Android lama).
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.taskly"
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
        if (adaKunci) {
            create("rilis") {
                // rootProject.file(), bukan file(): `file()` di dalam blok
                // android{} resolve relatif ke android/app/, sedangkan isi
                // key.properties ditulis relatif ke folder android/.
                storeFile = rootProject.file(kunci.getProperty("storeFile"))
                storePassword = kunci.getProperty("storePassword")
                keyAlias = kunci.getProperty("keyAlias")
                keyPassword = kunci.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // Kalau keystore tersedia, pakai itu supaya tanda tangannya stabil
            // di semua mesin. Tanpa keystore, jatuh ke debug key agar
            // `flutter build apk` tetap jalan di mesin baru.
            signingConfig = if (adaKunci) {
                signingConfigs.getByName("rilis")
            } else {
                signingConfigs.getByName("debug")
            }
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
