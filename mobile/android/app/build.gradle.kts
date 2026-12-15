import java.io.StringReader
import java.util.Properties
import org.gradle.api.GradleException

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val defaultEnvModelPath = "/Users/will/projects/models/output/.env-model"
val envModelPath = providers.gradleProperty("MODELS_ENV_FILE").orNull
    ?.trim()
    ?.takeIf { it.isNotEmpty() }
    ?: defaultEnvModelPath

// Register .env-model as a Gradle configuration input so file updates invalidate cached builds.
val envModelContents = providers.fileContents(layout.projectDirectory.file(envModelPath)).asText.orNull
val envModelProperties = Properties().apply {
    if (envModelContents != null) {
        load(StringReader(envModelContents))
    }
}

fun resolveModelId(key: String): String {
    val overrideValue = providers.gradleProperty(key).orNull?.trim()
    val rawValue = if (!overrideValue.isNullOrEmpty()) {
        overrideValue
    } else {
        envModelProperties.getProperty(key)?.trim()
    }
    val cleaned = rawValue
        ?.removeSurrounding("\"")
        ?.removeSurrounding("'")
        ?.trim()

    if (cleaned.isNullOrEmpty()) {
        throw GradleException(
            "Missing required AI model ID '$key'. " +
                "Ensure Models Watcher is running and has generated $envModelPath, " +
                "or pass -P$key=<model-id> to Gradle."
        )
    }
    return cleaned
}

fun escapeJavaString(value: String): String =
    value
        .replace("\\", "\\\\")
        .replace("\"", "\\\"")
        .replace("\n", "\\n")
        .replace("\r", "\\r")

val googleFastModel = resolveModelId("GOOGLE_FAST_MODEL")

android {
    namespace = "com.will.blurays_dedup"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    buildFeatures {
        buildConfig = true
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.will.blurays_dedup"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        buildConfigField("String", "GOOGLE_FAST_MODEL", "\"${escapeJavaString(googleFastModel)}\"")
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
