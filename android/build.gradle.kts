import com.android.build.api.dsl.LibraryExtension
import org.jetbrains.kotlin.gradle.dsl.JvmTarget
import org.jetbrains.kotlin.gradle.tasks.KotlinCompile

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

subprojects {
    val subproject = this
    if (subproject.name != "app") {
        subproject.pluginManager.withPlugin("com.android.library") {
            if (subproject.name == "file_picker") {
                subproject.pluginManager.apply("org.jetbrains.kotlin.android")
                subproject.tasks.withType<KotlinCompile>().configureEach {
                    compilerOptions.jvmTarget.set(JvmTarget.JVM_17)
                }
            }
            subproject.extensions.configure<LibraryExtension> {
                compileSdk = 37
                if (namespace == null) {
                    namespace = "dev.isar.${subproject.name.replace("-", "_")}"
                }
            }
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}


