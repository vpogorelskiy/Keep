import groovy.json.JsonSlurper
import java.util.Properties

plugins {
    alias(libs.plugins.kotlin.compose)
    alias(libs.plugins.android.application)
    id("skip-build-plugin")
}

skip {
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.fromTarget(libs.versions.jvm.get().toString())
    }
}

android {
    namespace = group as String
    compileSdk = libs.versions.android.sdk.compile.get().toInt()
    compileOptions {
        sourceCompatibility = JavaVersion.toVersion(libs.versions.jvm.get())
        targetCompatibility = JavaVersion.toVersion(libs.versions.jvm.get())
    }
    // AGP ignores ANDROID_NDK_HOME and, without an NDK, packages every .so unstripped ("Unable to strip the following
    // libraries"). android/scripts/env.sh sets it to the NDK inside the Swift Android SDK, the one the Swift build uses.
    // ndkVersion has to match that NDK's Pkg.Revision, or AGP rejects the path (CXX1100).
    System.getenv("ANDROID_NDK_HOME")?.takeIf { it.isNotEmpty() }?.let { ndk ->
        ndkPath = ndk
        file("$ndk/source.properties").takeIf { it.isFile }?.readLines()
            ?.firstOrNull { it.startsWith("Pkg.Revision") }
            ?.substringAfter("=")?.trim()?.let { ndkVersion = it }
    }
    packaging {
        jniLibs {
            pickFirsts.add("**/*.so")
            // this option would compress JNI .so files and reduce overall size for Skip Fuse apps, but cost more at install time
            //useLegacyPackaging = true
        }
    }

    defaultConfig {
        minSdk = libs.versions.android.sdk.min.get().toInt()
        targetSdk = libs.versions.android.sdk.compile.get().toInt()
        // skip.tools.skip-build-plugin will automatically use Skip.env properties for:
        // applicationId = ANDROID_APPLICATION_ID ?? PRODUCT_BUNDLE_IDENTIFIER
        // versionCode = CURRENT_PROJECT_VERSION
        // versionName = MARKETING_VERSION
    }

    buildFeatures {
        buildConfig = true
    }

    lint {
        disable.add("Instantiatable")
        disable.add("MissingPermission")
    }

    dependenciesInfo {
        // Disables dependency metadata when building APKs.
        includeInApk = false
        // Disables dependency metadata when building Android App Bundles.
        includeInBundle = false
    }

    // default signing configuration tries to load from keystore.properties
    // see: https://skip.dev/docs/deployment/#export-signing
    signingConfigs {
        val keystorePropertiesFile = file("keystore.properties")
        create("release") {
            if (keystorePropertiesFile.isFile) {
                val keystoreProperties = Properties()
                keystoreProperties.load(keystorePropertiesFile.inputStream())
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
            } else {
                // when there is no keystore.properties file, fall back to signing with debug config
                keyAlias = signingConfigs.getByName("debug").keyAlias
                keyPassword = signingConfigs.getByName("debug").keyPassword
                storeFile = signingConfigs.getByName("debug").storeFile
                storePassword = signingConfigs.getByName("debug").storePassword
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release")
            isMinifyEnabled = true
            isShrinkResources = true
            // Strips the .so files in the APK and writes their symbols to a zip next to it (build/outputs/native-debug-symbols/
            // release/native-debug-symbols.zip) for Play Console and ndk-stack: android/README.md, KEEP-191.
            // Release ships the two ABIs of real phones; x86_64 is for emulators, which run the debug build (KEEP-191).
            ndk {
                debugSymbolLevel = "FULL"
                abiFilters += listOf("arm64-v8a", "armeabi-v7a")
            }
            isDebuggable = false // can be set to true for debugging release build, but needs to be false when uploading to store
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }
}

// Firebase's config (ADR 0093). The files stay outside the repo; each build type takes its own one's values as string
// resources, by application id. Debug builds without it, with analytics off; release doesn't.
android {
    buildFeatures {
        resValues = true
    }
    buildTypes {
        debug {
            // Its own app next to the real one, so that test events stay out of the real statistics.
            applicationIdSuffix = ".dev"
        }
        listOf(getByName("debug") to "Debug", getByName("release") to "Release").forEach { (buildType, folder) ->
            val config = file("${System.getProperty("user.home")}/.config/keep/android/firebase/$folder/google-services.json")
            val appId = "com.vpogorelskiy.keep" + (buildType.applicationIdSuffix ?: "")
            val values = firebaseValues(config, appId)
            values?.forEach { (name, value) -> buildType.resValue("string", name, value) }
            val problem = "no Firebase config for $appId in $config"
            tasks.matching { it.name == "pre${folder}Build" }.configureEach {
                doFirst {
                    if (values == null && folder == "Release") throw GradleException("$problem (ADR 0093)")
                    if (values == null) logger.warn("warning: $problem: this build has no analytics")
                }
            }
        }
    }
}

fun firebaseValues(config: File, appId: String): Map<String, String>? {
    val text = providers.fileContents(layout.projectDirectory.file(config.path)).asText.orNull ?: return null
    val root = JsonSlurper().parseText(text) as Map<*, *>
    val client = (root["client"] as List<*>).map { it as Map<*, *> }.firstOrNull {
        ((it["client_info"] as Map<*, *>)["android_client_info"] as Map<*, *>)["package_name"] == appId
    } ?: return null
    val project = root["project_info"] as Map<*, *>
    return mapOf(
        "google_app_id" to (client["client_info"] as Map<*, *>)["mobilesdk_app_id"] as String,
        "google_api_key" to ((client["api_key"] as List<*>).first() as Map<*, *>)["current_key"] as String,
        "gcm_defaultSenderId" to project["project_number"] as String,
        "project_id" to project["project_id"] as String
    )
}
