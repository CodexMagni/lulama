# LULAMA

LULAMA is a private, offline music player for Android. It plays the music already on your phone, with no account, no ads and no internet. It is built with Flutter. The repository also contains an older React/Vite web prototype.

## What it does

- **Its own look:** the Echo Mark logo and a hand-written *lulama* that writes itself in the intro; black-and-white Monochrome colours by default, with the album art as the only colour (or Midnight, Graphite, Ocean, Sunset, Forest, Video Violet, Violet + Peach, Monte Amber, Mesh Sky, Orchid Aura, plus your own accent as a HEX code); liquid-glass surfaces; and a Cover-Flow Now Playing. One switch makes every screen take its colours from the artwork of the song that's playing instead. Text stays readable (WCAG AA) either way. Works on small phones, in landscape and on tablets, with large text and TalkBack.
- **Home:** a greeting, a search bar with Voice and Equaliser buttons, and Recent / Unplayed / Top pills.
- **Now Playing:** a breathing orb whose light drifts with the music, with Equaliser, Sleep timer, Lock Mode and Lyrics floating around it. Swipe to skip or close, double-tap to seek, long-press for lyrics, sleep timer, EQ and more. Optional visualiser.
- **Up Next timeline:** what played, what you added and what comes next. Drag to reorder, swipe to remove with Undo, save as a playlist. The queue comes back after a restart.
- **Made from your listening:** mixes for Morning, Focus, Workout, Late night and Forgotten favourites, On this day, listening stats and a shareable yearly recap.
- **Library:** browse by folder, hide folders, and search that forgives typos and also searches saved lyrics.
- **Playback:** gapless playback, crossfade, loudness evening from ReplayGain tags, long tracks resume where you stopped, equaliser, sleep timer, voice control, lock mode and home-screen widgets.

See [docs/WHATS_NEW.md](docs/WHATS_NEW.md) for this release and [docs/FEATURES.md](docs/FEATURES.md) for everything.

## Privacy

LULAMA has no account, no ads, no analytics, no trackers and makes no network calls. Your library, listening history, stats and settings stay on the phone. Nothing leaves it unless you share something yourself, for example a recap card through Android's share sheet. Voice control uses the phone's own speech service. Full policy: [docs/PRIVACY_POLICY.md](docs/PRIVACY_POLICY.md).

## Project layout

- `flutter_app/`: the Android app (the product).
- `docs/`: features, testing, release guide, store listing and privacy policy.
- `CHANGELOG.md`: what changed in each version.
- `src/`, `index.html`, `vite.config.ts`: the React/Vite web prototype. **Not production**: an early design sketch, not part of the Android app. It needs no API keys and makes no network calls (`npm install`, `npm run build`).
- `expo_app/`: an unused stub (see `docs/IMPROVEMENTS.md`).
- `flutter_app/RUN_ANDROID.md`: detailed Android setup and phone instructions.

## Documents

| Document | For |
|---|---|
| [docs/WHATS_NEW.md](docs/WHATS_NEW.md) | This release: what changed, why, how it was tested, and what to check on a phone |
| [docs/DESIGN_SYSTEM.md](docs/DESIGN_SYSTEM.md) | AURA: colour, type, spacing, motion, components and layout rules |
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

To see every AURA token and component on a phone, open **Settings → About** and tap the version line 7 times. This opens the hidden Design gallery.

To render every screen to `flutter_app/build/audit/*.png` for a visual check:

```powershell
flutter test test_audit/screens_audit_test.dart
```

To render at other sizes, set `AUDIT_SIZE` to `small`, `landscape` or `tablet` before running that command.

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

## Push changes to GitHub

This project is already connected to `https://github.com/CodexMagni/lulama`. Run these from the project root:

```powershell
git status                       # check what will be committed
git add .
git commit -m "Describe the change"
git pull --rebase origin main    # bring in anything already on GitHub
git push origin main
```

Review `git status` before committing and make sure no real credentials or other private files are staged.

If the push is rejected with "fetch first", run the `git pull --rebase` line again, then push. If you get "Permission denied" or a 403 error, you're signed in as an account that can't write to the repository. Run `git credential-manager erase https://github.com`, then push again and sign in with the right account.

### First-time setup on a new computer

```powershell
git clone https://github.com/CodexMagni/lulama.git
cd lulama/flutter_app
flutter pub get
```
