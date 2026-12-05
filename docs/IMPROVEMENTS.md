# Market-ready pass: what changed

This pass prepared LULAMA (the Android app in `flutter_app/`) to be sold on Google Play as a one-time paid app. The state before the pass is commit `1ad4ea8`.

## Before and after

| Check | Before | After |
|---|---|---|
| `flutter analyze` | No issues found | No issues found |
| `flutter test` | 229 passed | 231 passed (2 new About tests) |
| Release signing | Debug key only | Upload key from git-ignored `key.properties`; debug fallback with a warning |
| Code shrinking | Off | R8 code and resource shrinking, Dart obfuscation |
| `flutter build appbundle --release` | Not tried | Built: `app-release.aab`, 56.8 MB |
| `flutter build apk --release` | Builds | Built: `app-release.apk`, 57.0 MB (universal) |
| `npm run build` (web prototype) | Not tried | Built (Vite, 2.2 s) |
| Play policy blockers | `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` declared | Removed |
| About screen, privacy policy, store texts | None | Done |
| CI | None | GitHub Actions: analyze and test on every push |

## Changes

### Release and store
- **Signing:**
  - `android/app/build.gradle.kts` reads `android/key.properties`, which is git-ignored.
  - Without it, release builds use the debug key. The release guide shows how to check which key signed a build.
  - **Play rejects debug-signed uploads.**
- **R8:** shrinking and resource shrinking are on, with keep rules in `proguard-rules.pro` for LULAMA's native module and audio_service. See "Not verified" for what was checked on a phone.
- **applicationId:** stays `com.lulama.lulama`, as decided. It is permanent once published.
- **targetSdk:** 36 (Flutter's default), which meets Play's current requirement. minSdk is 24.

### Play policy
- **Battery permission removed:** Play doesn't allow music players to declare `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`.
  - The "Run in the background" item on the Permissions screen now opens the phone's battery-optimisation list, and shows whether LULAMA is already exempt.
  - The one-time hint on first play now shows a message with an "Open" button, instead of a system prompt.

### In the app
- **About screen** (Settings → About):
  - version and build;
  - a privacy summary;
  - Send feedback: opens the email app, or copies the address if there is none;
  - open-source licences;
  - a link to Permissions.
- **Version:** the Settings footer reads it from `lib/app/app_info.dart`. A test checks that it matches `pubspec.yaml`.

### Docs
- `docs/RELEASE_GUIDE.md`, `docs/STORE_LISTING.md`, `docs/PRIVACY_POLICY.md`, `docs/FEATURES.md`, `docs/TESTING.md`, `CHANGELOG.md`.
- Both READMEs have been updated.

## Things you must do before publishing

1. Replace `support@example.com` in `lib/app/app_info.dart`, `docs/PRIVACY_POLICY.md` and `docs/STORE_LISTING.md`.
2. Create the upload key and `key.properties` (`docs/RELEASE_GUIDE.md`, section 1).
3. Put the privacy policy online and paste its link into Play Console.
4. Take the screenshots and make the feature graphic.
5. Run the manual checklist in `docs/TESTING.md` on a real phone, using a release build.
6. New personal developer accounts need a closed test with 12 testers for 14 days before production.

**Your own phone:** the first build signed with your upload key cannot install over the current debug-signed LULAMA. Back up (Settings → Backup), uninstall, install, then restore.

## Not done, or not verified

**Not done (too large for this pass):**
- **Light theme:** LULAMA is dark-only. Every design is checked for contrast on dark backgrounds.
- **Full localisation:** text is in English, in the code. Moving it to ARB files for isiZulu, isiXhosa, Afrikaans and others is a separate, mechanical job.
- **Tablet layouts:** phone layouts stretch on tablets. They work, but aren't designed for big screens.

**Not verified:**
- **Real-phone checks of this release build:** Bluetooth and car buttons, phone calls, SD cards, TalkBack, and running for a long time with the screen off. They are listed in `docs/TESTING.md` for you to run.
- **R8 on a real phone:** no phone was connected when the final builds finished, so the shrunk and obfuscated release build was not installed and played in this pass. Do it before uploading. If something misbehaves only in release, the cause is usually a missing keep rule in `proguard-rules.pro`.

## Recommendations

- **Delete `expo_app/`.**
  - It is a 9 KB stub: an `app.json`, a `package.json` and one tokens file.
  - Nothing builds or imports it, and it isn't the product.
  - Deleting it removes confusion; Git history keeps a copy. **I have not deleted it.** That is your call: `git rm -r expo_app`.
- **Web prototype (`src/`):**
  - `package.json` lists `@google/genai`, and `.env.example` mentions a Gemini key, but the code never uses them.
  - If you keep the web prototype, remove that dependency, so the repository matches LULAMA's "no AI, no network" promise.
  - The Android app does not include any of it.
- **Paid model:** keep it one-time paid, as now.
  - If you later want a free version, the cleanest option is a free app with a single one-time "LULAMA Pro" unlock: for example, designs and the equaliser presets beyond the first three.
  - That needs Google Play Billing, which this pass deliberately did not add.
- **Queued feature ideas** from earlier requests remain for a later pass:
  - Calm mode;
  - A-B loop;
  - Memory Lane;
  - BPM Smart Mixes;
  - data-free sharing, which needs a new dependency and your approval;
  - isiXhosa and isiZulu voice.
