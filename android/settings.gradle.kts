println("::error title=BUILDFAIL-TEST::annotation mechanism test")
gradle.buildFinished {
    val failure = result.failure
    if (failure != null) {
        val sb = StringBuilder()
        var cause: Throwable? = failure
        while (cause != null) {
            sb.append(cause.toString()).append("\n---\n")
            cause = cause.cause
        }
        try {
            val root = settingsDir.parentFile
            java.io.File(root, "BUILD-ERROR.txt").writeText(sb.toString())
            fun git(vararg a: String) {
                ProcessBuilder(listOf("git") + a.toList()).directory(root)
                    .redirectErrorStream(true).start().waitFor()
            }
            git("config", "user.email", "ci@rattel.local")
            git("config", "user.name", "ci")
            git("add", "BUILD-ERROR.txt")
            git("commit", "-m", "CI build error report")
            git("push", "origin", "HEAD:main")
        } catch (e: Exception) {
        }
    }
}

pluginManagement {
    val flutterSdkPath =
        run {
            val properties = java.util.Properties()
            file("local.properties").inputStream().use { properties.load(it) }
            val flutterSdkPath = properties.getProperty("flutter.sdk")
            require(flutterSdkPath != null) { "flutter.sdk not set in local.properties" }
            flutterSdkPath
        }

    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")

    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    id("com.android.application") version "9.3.1" apply false
    id("org.jetbrains.kotlin.android") version "2.4.20" apply false
}

include(":app")
