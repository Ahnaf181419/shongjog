import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    // Reads google-services.json (gitignored, per-developer download from the
    // Firebase console) and wires the native Android Firebase config.
    id("com.google.gms.google-services")
}

// Release signing: reads android/key.properties (gitignored) when present and
// falls back to debug signing otherwise, so `flutter build apk --release`
// works for local testing before a real keystore exists. Once key.properties
// is in place (storeFile/storePassword/keyAlias/keyPassword), the same build
// command produces a Play-Store-signed APK with no further edits.
val keystoreProperties = Properties().apply {
    val f = rootProject.file("key.properties")
    if (f.exists()) {
        f.inputStream().use { load(it) }
    }
}
val hasReleaseKeystore = keystoreProperties.getProperty("storeFile") != null

android {
    namespace = "dev.hackathon.shongjog"
    // Explicit SDK levels override the Flutter template defaults.
    // - compileSdk 36: required by androidx.core:1.17.0 and
    //   androidx.exifinterface:1.4.1 (transitive via flutter_map /
    //   geolocator_android). The Gradle error printed when this is too low
    //   is the source of truth.
    // - targetSdk 36: modern runtime behavior.
    // - minSdk 26: covers >97% of Android devices and satisfies the platform
    //   floor for flutter_gemma LiteRT-LM runtime + on-device embedding.
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // flutter_local_notifications (tray notifications for admin
        // broadcasts) compiles against java.time, which minSdk 26 does not
        // fully cover — D8 fails the build without this.
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        applicationId = "dev.hackathon.shongjog"
        minSdk = 26
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        // Restrict to arm64-v8a — required for on-device Gemma LiteRT-LM
        // runtime and keeps APK size minimal for the hackathon demo.
        ndk {
            abiFilters += listOf("arm64-v8a")
        }
    }

    // abiFilters above only constrains NDK-built output. Prebuilt .so files
    // inside plugin AARs (libdartjni.so, libdatastore_shared_counter.so) slip
    // past it, and `--target-platform android-arm64` prunes only Flutter's own
    // libs — so a lib/x86_64/ directory survives in the APK. That is enough for
    // Android to select x86_64 at install time on a build whose LiteRT-LM
    // engine and libflutter.so exist for arm64 ONLY. Exclude them at packaging
    // so the APK is honestly arm64-v8a (AGENTS.md §"Hard constraints").
    packaging {
        jniLibs {
            excludes += setOf(
                "lib/armeabi-v7a/**",
                "lib/armeabi/**",
                "lib/x86/**",
                "lib/x86_64/**",
                "lib/mips/**",
                // Qualcomm NPU stack, 53 MB. Loaded only for
                // PreferredBackend.npu, which this app never requests.
                "**/libQnn*.so",
                "**/libLiteRtDispatch_Qualcomm.so",
            )
            // Compress native libs in the APK. People get this app as a
            // direct download or phone to phone, so download size matters
            // more than the extracted copy Android then keeps.
            useLegacyPackaging = true
        }
    }

    signingConfigs {
        if (hasReleaseKeystore) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = rootProject.file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            // Debug-signed until android/key.properties exists; see the
            // keystoreProperties block at the top of this file.
            signingConfig = if (hasReleaseKeystore) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }

            // R8 / minification is on for release. Keep rules live in
            // proguard-rules.pro (referenced below).
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }
}

dependencies {
    // Pairs with isCoreLibraryDesugaringEnabled above. Version tracks the one
    // flutter_local_notifications' own android/build.gradle declares.
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
