# LULAMA

LULAMA is a private, offline music player for Android. It plays the music already on your phone, with no account, no ads and no internet. It is built with Flutter. The repository also contains an older React/Vite web prototype.

## Project layout

- `flutter_app/`: the Android app (the product).
- `docs/`: features, testing, release guide, store listing and privacy policy.
- `CHANGELOG.md`: what changed in each version.
- `src/`, `index.html`, `vite.config.ts`: the React/Vite web prototype (not part of the Android app).
- `expo_app/`: an unused stub (see `docs/IMPROVEMENTS.md`).
- `flutter_app/RUN_ANDROID.md`: detailed Android setup and phone instructions.

## Documents

| Document | For |
|---|---|
| [docs/FEATURES.md](docs/FEATURES.md) | Everything LULAMA can do |
| [docs/TESTING.md](docs/TESTING.md) | Automated checks and a manual test checklist |
| [docs/RELEASE_GUIDE.md](docs/RELEASE_GUIDE.md) | Signing, building and publishing on Google Play |
| [docs/STORE_LISTING.md](docs/STORE_LISTING.md) | Play Store texts and screenshots to take |
| [docs/PRIVACY_POLICY.md](docs/PRIVACY_POLICY.md) | The privacy policy to host online |
| [docs/IMPROVEMENTS.md](docs/IMPROVEMENTS.md) | What the market-ready pass changed, and what is left |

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

### Release builds

Release builds are shrunk and obfuscated. They are signed with your upload key from `flutter_app/android/key.properties` (git-ignored, never committed); without it, they fall back to the debug key, which is fine for your own phone but not for Google Play. See [docs/RELEASE_GUIDE.md](docs/RELEASE_GUIDE.md).

From `flutter_app/`:

```powershell
flutter build appbundle --release --obfuscate --split-debug-info=build/symbols   # for Google Play
flutter build apk --release --split-per-abi --obfuscate --split-debug-info=build/symbols   # for your phone
adb install -r build\app\outputs\flutter-apk\app-arm64-v8a-release.apk
```

The app bundle is created at `flutter_app/build/app/outputs/bundle/release/app-release.aab`. Keep `build/symbols` for every released version.

## Web app

From the project root:

```powershell
npm install
npm run dev
```

Create a production build with `npm run build`.

## Credentials

Never commit API keys, passwords, keystores (`*.jks`), `key.properties` or local `.env` files. Keep real credentials in an ignored local environment file or a trusted secrets manager. The checked-in `.env.example` must contain placeholders only.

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
