# LULAMA

LULAMA is a personal music player project. The Android app is built with Flutter and plays music stored on your device. The repository also contains a React/Vite web app.

## Project layout

- `flutter_app/` - Flutter app for Android.
- `src/` - React/Vite web app.
- `flutter_app/RUN_ANDROID.md` - detailed Android setup and phone instructions.

## Android app

### Requirements

- Flutter with a Dart SDK compatible with `flutter_app/pubspec.yaml`
- Android SDK and an Android device or emulator

### Run and test

From the project root:

```powershell
cd flutter_app
flutter pub get
flutter analyze
flutter test
flutter run
```

### Build and install the release APK

From `flutter_app/`:

```powershell
flutter build apk --release
```

The APK is created at `flutter_app/build/app/outputs/flutter-apk/app-release.apk`.
To install it on a connected Android device with ADB:

```powershell
adb install -r build\app\outputs\flutter-apk\app-release.apk
```

You can also copy the APK to your phone and open it to install. Installing over the existing app updates it while keeping its data, provided the package name and signing key match.

## Web app

From the project root:

```powershell
npm install
npm run dev
```

Create a production build with `npm run build`.

## Credentials

Never commit API keys, passwords, or local `.env` files. Keep real credentials in an ignored local environment file or a trusted secrets manager. The checked-in `.env.example` must contain placeholders only.

## Push this project to GitHub

Create an empty repository on GitHub, then run these commands from the project root, replacing the URL with your repository URL:

```powershell
git init -b main
git add .
git status
git commit -m "Initial commit"
git remote add origin https://github.com/YOUR-USERNAME/YOUR-REPOSITORY.git
git push -u origin main
```

Review `git status` before committing and make sure no real credentials or other private files are staged.
