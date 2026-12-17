import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val signingPropertiesFile = rootProject.file("key.properties")
val signingProperties = Properties().apply {
    if (signingPropertiesFile.exists()) {
        signingPropertiesFile.inputStream().use { load(it) }
    }
}
val hasClientSigning = signingPropertiesFile.exists()
if (!hasClientSigning) {
    logger.warn(
        "android/key.properties absent : l’édition client utilisera la signature debug."
    )
}

android {
    namespace = "com.example.invoice_app"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.invoice_app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    if (hasClientSigning) {
        val requiredSigningKeys = listOf(
            "storeFile",
            "storePassword",
            "keyAlias",
            "keyPassword",
        )
        val missingSigningKeys =
            requiredSigningKeys.filter { signingProperties.getProperty(it).isNullOrBlank() }
        check(missingSigningKeys.isEmpty()) {
            "android/key.properties incomplet : ${missingSigningKeys.joinToString()}"
        }
        signingConfigs {
            create("clientRelease") {
                storeFile = rootProject.file(signingProperties.getProperty("storeFile"))
                storePassword = signingProperties.getProperty("storePassword")
                keyAlias = signingProperties.getProperty("keyAlias")
                keyPassword = signingProperties.getProperty("keyPassword")
            }
        }
    }

    flavorDimensions += "edition"
    productFlavors {
        create("admin") {
            dimension = "edition"
            applicationId = "com.example.invoice_app"
            manifestPlaceholders["appName"] = "invoice_app"
        }
        create("client") {
            dimension = "edition"
            applicationId = "com.ghostos.facturier"
            manifestPlaceholders["appName"] = "Facturier"
            signingConfig = signingConfigs.getByName(
                if (hasClientSigning) "clientRelease" else "debug"
            )
        }
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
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
