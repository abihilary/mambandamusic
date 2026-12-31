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

// Flutter plugin modules inherit the Flutter SDK compileSdk (34 here); this dependency requires 36.
subprojects {
    afterEvaluate {
        if (plugins.hasPlugin("com.android.library")) {
            val androidExtension = extensions.findByName("android")
            if (androidExtension != null) {
                val compileSdkSetter = androidExtension.javaClass.methods.firstOrNull { method ->
                    (method.name == "setCompileSdk" || method.name == "setCompileSdkVersion") &&
                        method.parameterCount == 1 &&
                        (method.parameterTypes[0] == Int::class.javaPrimitiveType ||
                        method.parameterTypes[0] == Int::class.javaObjectType)
                }
                checkNotNull(compileSdkSetter) {
                    "Could not find the compileSdk setting for Android library module $name"
                }.invoke(androidExtension, 36)
            }
        }
    }
}
// Keep bundled barcode scanning offline while aligning its CameraX/ML Kit binaries for 16 KB pages.
subprojects {
    configurations.configureEach {
        resolutionStrategy.eachDependency {
            if (requested.group == "androidx.camera") {
                useVersion("1.5.0")
            }
            if (requested.group == "com.google.mlkit" && requested.name == "barcode-scanning") {
                useVersion("17.3.0")
            }
        }
    }
}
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
