plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "dev.jugal.aghmanager"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "dev.jugal.aghmanager"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 26
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Release signing comes from the environment (CI exports these from the
    // ANDROID_* repository secrets). Local `flutter build apk --release` still
    // falls back to debug signing when none of the variables are set. If any
    // signing variable is present, all four must be set and the keystore file
    // must exist.
    // These names must not match SigningConfig properties. Inside
    // signingConfigs.create("release") { }, `keyAlias` and `keyPassword`
    // resolve to the config properties, and a local `val` of the same name
    // makes `keyAlias = keyAlias` a reassignment of that val.
    val releaseKeystorePath = System.getenv("AGH_KEYSTORE_PATH")
    val releaseStorePassword = System.getenv("AGH_KEYSTORE_PASSWORD")
    val releaseKeyAlias = System.getenv("AGH_KEY_ALIAS")
    val releaseKeyPassword = System.getenv("AGH_KEY_PASSWORD")
    val signingValues = listOf(
        releaseKeystorePath,
        releaseStorePassword,
        releaseKeyAlias,
        releaseKeyPassword,
    )
    val anySigningValue = signingValues.any { !it.isNullOrBlank() }
    val releaseSigningReady = signingValues.all { !it.isNullOrBlank() }

    if (anySigningValue && !releaseSigningReady) {
        throw GradleException(
            "Release signing is incomplete. Set AGH_KEYSTORE_PATH, " +
                "AGH_KEYSTORE_PASSWORD, AGH_KEY_ALIAS and AGH_KEY_PASSWORD.",
        )
    }
    if (releaseSigningReady && !file(releaseKeystorePath!!).isFile) {
        throw GradleException("Release keystore not found at $releaseKeystorePath")
    }

    signingConfigs {
        if (releaseSigningReady) {
            create("release") {
                storeFile = file(releaseKeystorePath!!)
                storePassword = releaseStorePassword
                keyAlias = releaseKeyAlias
                keyPassword = releaseKeyPassword
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (releaseSigningReady) {
                signingConfigs.getByName("release")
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
