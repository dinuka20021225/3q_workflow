# _3q_workflow

A new Flutter project.

## Requirements

Flutter 3.50 stable (Dart 3.14) is the Android build baseline.
Use JDK 17, Android SDK 36, and NDK 28.2.13676358.

The Android build pins Gradle 9.5.0, Android Gradle Plugin 9.3.1,
and Kotlin 2.4.20 to match this Flutter SDK. Existing plugins still use the
legacy Kotlin/AGP DSL compatibility flags in `android/gradle.properties`.
This can emit a Kotlin migration warning; migrate those plugins together
before enabling built-in Kotlin.

## Run on Android

```sh
flutter pub get
flutter run -d emulator-5554
```

Use `flutter devices` to find the device ID on another machine.
VS Code Java auto-import of Gradle projects is disabled in
`.vscode/settings.json` to avoid a second Java extension build competing
with Flutter. Run Android builds through Flutter or Android Studio.
If a previous build leaves a busy daemon, stop that build first, then run
`cd android && ./gradlew --stop` before retrying.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
# 3q_workflow
