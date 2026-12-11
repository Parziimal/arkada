import java.util.Base64

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// CI'ın indirilebilir demo APK'sı (ARKADA_DEMO_APP=true) ayrı bir uygulama kimliğiyle
// ("Arkada Demo") kurulur: telefondaki eski/başka imzalı "Arkada" ile çakışıp
// "Uygulama yüklenmedi" hatası vermez. Bkz. DECISIONS.md D26.
val demoBuild = (System.getenv("ARKADA_DEMO_APP") ?: "").lowercase() == "true"

// Kalıcı imza anahtarı (isteğe bağlı): ortam değişkenleriyle verilir, repoya
// asla girmez. Yoksa debug anahtarıyla imzalanır (CI bunu önbellekte sabit tutar).
val keystorePath: String? = System.getenv("ARKADA_KEYSTORE_PATH")

// --dart-define(-from-file=.env) değerleri Gradle'a base64 olarak gelir.
// Şifresiz giriş (D47): e-postadaki giriş bağlantısı Firebase projesinin
// Hosting alanında üretilir; uygulama o alanın /__/auth/ bağlantılarını açar.
val dartDefines: Map<String, String> = ((project.findProperty("dart-defines") as String?) ?: "")
    .split(",")
    .filter { it.isNotBlank() }
    .mapNotNull { runCatching { String(Base64.getDecoder().decode(it)) }.getOrNull() }
    .mapNotNull { e -> e.indexOf('=').takeIf { it > 0 }?.let { e.substring(0, it) to e.substring(it + 1) } }
    .toMap()
val firebaseProjectId = dartDefines["FIREBASE_PROJECT_ID"].orEmpty().trim()
val authLinkHost: String = dartDefines["FIREBASE_AUTH_DOMAIN"].orEmpty().trim().ifEmpty {
    if (firebaseProjectId.isNotEmpty()) "$firebaseProjectId.firebaseapp.com" else "giris.arkada.invalid"
}
val authLinkHost2: String =
    if (firebaseProjectId.isNotEmpty()) "$firebaseProjectId.web.app" else "giris2.arkada.invalid"

android {
    namespace = "com.arkadatakip.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }


    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = if (demoBuild) "com.arkadatakip.app.demo" else "com.arkadatakip.app"
        manifestPlaceholders["appLabel"] = if (demoBuild) "Arkada Demo" else "Arkada"
        // Demo derlemesi "DEMO" şeritli simgeyi kullanır (D74); o simge
        // src/demo/res'te durur ve yalnız demo derlemesine eklenir.
        manifestPlaceholders["appIcon"] =
            if (demoBuild) "@mipmap/ic_launcher_demo" else "@mipmap/ic_launcher"
        manifestPlaceholders["authLinkHost"] = authLinkHost
        manifestPlaceholders["authLinkHost2"] = authLinkHost2
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (!keystorePath.isNullOrBlank() && file(keystorePath).exists()) {
            create("release") {
                storeFile = file(keystorePath)
                storePassword = System.getenv("ARKADA_KEYSTORE_PASSWORD")
                keyAlias = System.getenv("ARKADA_KEY_ALIAS")
                keyPassword = System.getenv("ARKADA_KEY_PASSWORD")
            }
        }
    }

    sourceSets {
        getByName("main") {
            if (demoBuild) res.srcDir("src/demo/res")
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release")
                ?: signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}

kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
    }
}
