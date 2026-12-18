allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}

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
            val f = rootProject.file("../BUILD-ERROR.txt")
            f.writeText(sb.toString())
            val root = rootProject.file("..").absolutePath
            fun git(vararg a: String) {
                ProcessBuilder(listOf("git") + a.toList()).directory(java.io.File(root))
                    .redirectErrorStream(true).start().waitFor()
            }
            git("config", "user.email", "ci@rattel.local")
            git("config", "user.name", "ci")
            git("add", "BUILD-ERROR.txt")
            git("commit", "-m", "CI build error report")
            git("push")
        } catch (e: Exception) {
            println("::error::report failed: " + e.toString())
        }
    }
}
