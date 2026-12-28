import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// 正式签名：android/key.properties（不入库）用 signingProperties 指向仓库外的签名配置，
// 该配置含 storeFile / storePassword / keyAlias / keyPassword。
// 没有 key.properties 时回退到 debug 签名（CI 与其他开发机）；写了但读不到则直接报错。
val releaseSigning: Properties? =
    rootProject.file("key.properties").takeIf { it.exists() }?.let { pointer ->
        val path = Properties().apply { pointer.inputStream().use { load(it) } }
            .getProperty("signingProperties")
            ?: error("android/key.properties 缺少 signingProperties")
        Properties().apply { file(path).inputStream().use { load(it) } }
    }

// --target-platform 只管 Flutter 自己的库，插件仍会带上其他架构的零碎文件，
// 那些架构的手机会装得上却打不开，这里一并去掉。
val skippedAbis: Collection<String> =
    (findProperty("target-platform") as String?)?.split(",")?.let { targets ->
        mapOf(
            "android-arm" to "armeabi-v7a",
            "android-arm64" to "arm64-v8a",
            "android-x64" to "x86_64",
        ).filterKeys { it !in targets }.values
    } ?: emptyList()

android {
    namespace = "com.creativekb.creative_kb"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.creativekb.creative_kb"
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

    // 压缩原生库：安装包小一半以上，从 GitHub 下载更快；代价是安装时要解压一次。
    packaging {
        jniLibs {
            useLegacyPackaging = true
            excludes += skippedAbis.map { "lib/$it/**" }
        }
    }

    signingConfigs {
        releaseSigning?.let { props ->
            fun value(key: String) = props.getProperty(key) ?: error("签名配置缺少 $key")
            create("release") {
                storeFile = file(value("storeFile"))
                storePassword = value("storePassword")
                keyAlias = value("keyAlias")
                keyPassword = value("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig =
                signingConfigs.getByName(if (releaseSigning != null) "release" else "debug")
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
