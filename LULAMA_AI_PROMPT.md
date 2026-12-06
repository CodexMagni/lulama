# Prompt: Make LULAMA ready to sell

Copy everything below the line and paste it into your AI coding agent (Claude Code, Cursor, etc.), with the agent opened in the project's root folder (`lulama (1)`).

---

You are a senior Flutter and Android engineer and product designer. Your job is to turn this project, **LULAMA**, into a polished, stable app that can be sold on the Google Play Store. You have my full permission to fix, refactor, redesign and add anything that makes it a better product, as long as you follow the rules below.

## 1. What this project is

- **LULAMA** is an offline music player for Android. It plays music stored on the phone. Its promise to users is: **no AI, no account, nothing leaves the phone.** Keep that promise. Do not add analytics, ads, trackers, logins or anything that sends user data off the device.
- `flutter_app/` is **the product**. It uses Flutter, Riverpod, go_router, just_audio + audio_service, sqflite, speech_to_text (voice commands), a real equaliser, custom skins, artwork-based colour atmosphere, lyrics, radio, smart mix, sleep timer and more. It already has tests in `flutter_app/test/` and `flutter_app/test_audit/`.
- `src/` (React/Vite) is a web prototype of the same design. `expo_app/` is an almost-empty stub. `docs/UI_UX_TRANSFORMATION.md` describes the design direction. Read it.
- Focus your effort on `flutter_app/`. Only touch the web app if it is needed to keep it building, and say in the docs whether `expo_app/` should be deleted.

## 2. Before you change anything

1. Read the whole project first: every file in `flutter_app/lib/`, the tests, `pubspec.yaml`, the Android folder, both READMEs, `RUN_ANDROID.md` and the docs folder.
2. Make sure the project is in git and commit the current state as `baseline before market-ready pass`, so everything you do can be undone.
3. Run `flutter pub get`, `flutter analyze` and `flutter test` in `flutter_app/` and write down the starting result (errors, warnings, failing tests). This is your "before" picture.
4. Write a short plan listing what you found and what you will do, ordered by priority, then start working. Do not wait for me to approve it unless something in section 7 applies.

## 3. Fix everything that is broken

- Fix every error and warning from `flutter analyze` until it reports **0 issues**. Do not silence warnings with ignore comments unless there is a real reason, and document any you keep.
- Make every test pass. Fix the code, not the test, unless the test itself is wrong, and explain each case.
- Hunt for real bugs, not just lint: crashes, null errors, unhandled exceptions, race conditions in playback and the queue, memory leaks (undisposed controllers, streams and listeners), broken navigation, state that is lost on rotation or when the app goes to the background, and slow screens with large libraries (test with 5,000+ songs).
- Playback must be rock solid: background play, lock-screen and notification controls, Bluetooth and headphone buttons, pausing when headphones unplug, audio focus (pausing for calls and other apps), gapless or smooth track changes, resuming where the user left off after the app is killed, and the sleep timer.
- Handle the edge cases: no music on the phone, permission denied (and "denied forever"), corrupt or unsupported files, missing artwork or tags, very long titles, non-English and emoji names, files deleted while the app is open, and SD cards.
- Remove dead code, unused packages, debug prints and leftover files such as `flutter_app/flutter_01.log`. Make sure `.gitignore` covers build folders, `local.properties`, `.dart_tool`, keystores and `.env` files.

## 4. Make it market-ready (Google Play)

- **Release signing:** `android/app/build.gradle.kts` currently signs release builds with the **debug key**. Set up proper release signing that reads from a `key.properties` file that is git-ignored. Do **not** create or commit a real keystore or passwords. Write exact step-by-step instructions for me to create the keystore myself.
- **App identity:** replace the placeholder `applicationId` (`com.lulama.lulama`, marked TODO) with a proper reverse-domain ID. Propose one and use it consistently, and warn me clearly that it cannot be changed after the app is published.
- **Build:** make `flutter build appbundle --release` work (Play requires an AAB), with code shrinking and obfuscation enabled and correct ProGuard/R8 rules so audio_service, just_audio and the other plugins still work in release mode. Check that `targetSdk` meets Google Play's current requirement.
- **Permissions:** request only what the app needs (for example `READ_MEDIA_AUDIO` on Android 13+ and the older storage permission below that, the notification permission, the microphone only when voice commands are used, and the foreground-service media-playback permission). Explain each one in the app at the moment it is asked for.
- **Branding:** proper adaptive launcher icon, splash screen, app name, and a consistent version number (`versionName` and `versionCode`).
- **Quality expected of a paid app:** smooth animations (no jank), fast cold start, a design that looks right on small phones, large phones, tablets and landscape, dark and light themes, accessibility (screen-reader labels, text scaling, colour contrast, touch targets of at least 48dp), and friendly empty, loading and error states everywhere.
- **Localisation-ready:** move user-facing text into Flutter's localisation system (`intl`/ARB files) with English complete, so translations can be added later.

## 5. Improve and add features

You may add whatever makes LULAMA a better music player people would pay for, while keeping it offline and private. Ideas to consider (choose what fits, and finish properly what you start rather than adding many half-done features):

- Polished onboarding that explains the privacy promise.
- Folder browsing and include/exclude folders; genre and year views; sorting and filtering everywhere.
- Playlist import and export (M3U), and backup and restore of settings, playlists and play counts to a local file.
- Tag editing, crossfade, ReplayGain/volume normalisation, playback speed, and A-B repeat.
- Home-screen widget and Android Auto support if they can be done reliably.
- Statistics (most played, listening time) stored locally only.
- An in-app "About" screen with the version, open-source licences (`showLicensePage`), privacy policy and a feedback email link.

**How it will be sold:** design it to be sold as a **one-time paid app** on Google Play, which needs no billing code. Do **not** add in-app purchases, subscriptions or ads unless I ask. If you think a free version with a paid "Pro" unlock would sell better, explain that in the docs as a recommendation only.

## 6. Proof that it works at 100%

You are not finished until all of these are true, and you must show me the actual command output for each:

- `flutter analyze` → 0 issues.
- `flutter test` → all tests pass, including new tests you write for every feature you add and every bug you fix. Aim for strong coverage of the core logic (queue, search, library scanning, playlists, settings, sleep timer, EQ).
- `flutter build appbundle --release` and `flutter build apk --release` both succeed.
- If a device or emulator is available: install the release build and go through every screen and feature in a written manual test checklist, marking each item pass or fail.
- `npm run build` still succeeds for the web app (or document why it was retired).

**Be honest.** If something cannot be verified (for example no device is connected, or a feature needs real hardware like Bluetooth or Android Auto), say so clearly in the final report and list exactly what I need to test by hand. Never claim something works without having run it.

## 7. Rules

- Work in small steps and commit to git after each logical change with a clear message.
- Never commit secrets, keystores, passwords or real `.env` values.
- Do not delete my music, user data, or anything outside this project folder.
- Stop and ask me before: changing the app's core identity or name, removing an existing feature, publishing anything, or anything that cannot be undone.
- Keep the existing code style and architecture (Riverpod, go_router, the `features/` and `core/` structure) unless changing it is clearly better, and explain why if you do.

## 8. Documentation you must write

Create or update these files:

1. **`docs/IMPROVEMENTS.md`** — the main report. For every change: what was wrong or missing, what you did, which files changed, and how it was tested. Group by Bug fixes, Performance, Design/UX, New features, Security & privacy, Release setup. Include the before and after results of analyze and test.
2. **`docs/FEATURES.md`** — a user-friendly list of everything the app can do, written so it can be used for marketing.
3. **`docs/RELEASE_GUIDE.md`** — exact steps for me to create the signing key, build the AAB, create the Google Play Console listing, fill in the Data Safety form (which should say no data collected), set the price, and upload.
4. **`docs/STORE_LISTING.md`** — a ready-to-paste app title (30 characters max), short description (80 max), full description (4,000 max), suggested category, keywords and a list of screenshots to take.
5. **`docs/PRIVACY_POLICY.md`** — a plain-language privacy policy matching what the app really does, which I can host online for the store.
6. **`docs/TESTING.md`** — how to run all tests, plus the manual test checklist.
7. **`CHANGELOG.md`** — version history, starting with the new release version.
8. Update both **READMEs** so they are accurate.

Finish with a short summary for me: what you fixed, what you added, the final analyze/test/build results, anything you could not verify, and what I must do myself before publishing.
