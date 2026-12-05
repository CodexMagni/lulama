# LULAMA Android

This directory contains the Flutter Android app. For the project overview and web app instructions, see the [root README](../README.md). For detailed Android device setup, see [RUN_ANDROID.md](RUN_ANDROID.md).

## Requirements

- Flutter with a Dart SDK compatible with `pubspec.yaml`
- Android SDK and an Android device or emulator

## Run and test

Run these commands from this directory:

```powershell
flutter pub get
flutter analyze
flutter test
flutter run
```

## Build and install the APK

Build a release APK:

```powershell
flutter build apk --release --split-per-abi --obfuscate --split-debug-info=build/symbols
```

The output for most phones is `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`. Keep `build/symbols` to read crash reports from that build (see RUN_ANDROID.md, step 9). With a connected device and ADB installed, update or install it using:

```powershell
adb install -r build\app\outputs\flutter-apk\app-arm64-v8a-release.apk
```

You can also transfer the APK to your phone and open it there. To update an existing installation without losing its app data, the APK must use the same package name and signing key.
