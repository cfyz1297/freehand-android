import java.util.Base64

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("dev.flutter.flutter-gradle-plugin")
}

// A stable sideload key, supplied by CI secrets. Without it (a fork or a local build),
// the APK is debug-signed so the build still works.
val keystoreBase64 = System.getenv("FREEHAND_KEYSTORE_BASE64")
val keystorePassword = System.getenv("FREEHAND_KEYSTORE_PASSWORD")
val keyAliasEnv = System.getenv("FREEHAND_KEY_ALIAS") ?: "freehand"
val keyPasswordEnv = System.getenv("FREEHAND_KEY_PASSWORD") ?: keystorePassword
val hasReleaseKey = !keystoreBase64.isNullOrBlank() && !keystorePassword.isNullOrBlank()
val releaseSigningName = if (hasReleaseKey) "freehandRelease" else "debug"

android {
    namespace = "io.github.cfyz1297.freehand"
    compileSdk = flutter.compileSdkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    sourceSets.getByName("main") {
        // The runtime is built by runtime/build_runtime.py and copied here as APK assets.
        assets.srcDirs("src/main/assets", rootProject.file("../../runtime/out/android/assets"))
        // PRoot and its libraries are native code; nativeLibraryDir stays executable on Android.
        jniLibs.srcDirs(rootProject.file("../../runtime/out/android/jniLibs"))
    }

    defaultConfig {
        applicationId = "io.github.cfyz1297.freehand"
        minSdk = 26
        // Deliberate: Termux's PRoot and the guest binaries need to execute from app storage.
        // This app is sideloaded, not a Play Store build.
        targetSdk = 28
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseKey) {
            create("freehandRelease") {
                val target = File(rootProject.layout.buildDirectory.get().asFile, "signing/freehand-release.jks")
                target.parentFile.mkdirs()
                target.writeBytes(Base64.getDecoder().decode(keystoreBase64))
                storeFile = target
                storePassword = keystorePassword
                keyAlias = keyAliasEnv
                keyPassword = keyPasswordEnv
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(releaseSigningName)
            isMinifyEnabled = false
            isShrinkResources = false
        }
    }

    lint {
        // Sideloaded app: targetSdk 28 is deliberate so PRoot can execute guest binaries.
        disable += "ExpiredTargetSdkVersion"
    }

    packaging {
        // Extract libproot.so & friends into nativeLibraryDir so they can be executed.
        jniLibs.useLegacyPackaging = true
        resources {
            excludes += setOf("META-INF/AL2.0", "META-INF/LGPL2.1", "META-INF/LICENSE*", "META-INF/NOTICE*", "META-INF/*.kotlin_module")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
    implementation("org.apache.commons:commons-compress:1.27.1")
    implementation("org.tukaani:xz:1.10")
}

flutter {
    source = "../.."
}
