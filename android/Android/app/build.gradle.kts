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
        // `fastlane beta` reserves a version code per upload and passes it here (ADR 0084).
        System.getenv("KEEP_VERSION_CODE")?.takeIf { it.isNotEmpty() }?.let { versionCode = it.toInt() }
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
            val uploadKeystore = System.getenv("KEEP_UPLOAD_KEYSTORE")?.takeIf { it.isNotEmpty() }
            if (uploadKeystore != null) {
                // The Play upload key, from the Fastlane lanes (ADR 0084). Its PKCS12 store has one password for both.
                storeFile = file(uploadKeystore)
                storePassword = System.getenv("KEEP_UPLOAD_KEYSTORE_PASSWORD")
                keyAlias = System.getenv("KEEP_UPLOAD_KEY_ALIAS")
                keyPassword = storePassword
            } else if (keystorePropertiesFile.isFile) {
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
