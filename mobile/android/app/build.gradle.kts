plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}

android {
    namespace = "com.estudio.dia100"
    compileSdk = 35
    defaultConfig {
        applicationId = "com.estudio.dia100"
        minSdk = 29          // Android 10+ (WebCodecs/OPFS no WebView atualizado)
        targetSdk = 35
        versionCode = 1
        versionName = "1.0"
        ndk { abiFilters += listOf("arm64-v8a", "armeabi-v7a") }
    }
    signingConfigs {
        create("estudio") {
            storeFile = file("estudio.keystore")
            storePassword = "estudio247"
            keyAlias = "estudio"
            keyPassword = "estudio247"
        }
    }
    buildTypes {
        release {
            isMinifyEnabled = false
            signingConfig = signingConfigs.getByName("estudio")
        }
    }
    androidResources {
        noCompress += listOf("wasm", "onnx", "whl", "zip", "data", "mp4", "wav")
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }
    packaging { jniLibs { useLegacyPackaging = true } }
}

dependencies {
    implementation(files("libs/sherpa-onnx-1.13.8.aar"))
    implementation("androidx.webkit:webkit:1.13.0")
    implementation("androidx.core:core-ktx:1.15.0")
}
