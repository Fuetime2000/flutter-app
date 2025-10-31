buildscript {
    ext {
        // Set the Kotlin version to be used in the project
        set("kotlin_version", "1.9.24")
    }
    
    repositories {
        google()
        mavenCentral()
    }
    
    dependencies {
        // Using a stable version of Android Gradle Plugin compatible with Flutter
        classpath("com.android.tools.build:gradle:8.1.3")
        classpath("org.jetbrains.kotlin:kotlin-gradle-plugin:${ext["kotlin_version"]}")
        classpath("com.google.gms:google-services:4.4.1")
        
        // Flutter Gradle Plugin
        classpath("dev.flutter:gradle:3.16.0")
    }
}

allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

// Configure build directory
val newBuildDir: Directory = rootProject.layout.buildDirectory.dir("../../build").get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}

tasks.wrapper {
    gradleVersion = "8.2"
    distributionType = Wrapper.DistributionType.BIN
}
