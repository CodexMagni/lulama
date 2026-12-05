# LULAMA release guide (Google Play)

These are the exact steps to publish LULAMA as a **one-time paid app**. Do them in order. Commands are for **PowerShell** on Windows.

**Before you start, replace every `support@example.com`** with your real support address in:
- `lib/app/app_info.dart`
- `docs/PRIVACY_POLICY.md`
- `docs/STORE_LISTING.md`

## 1. Create your upload key (once, ever)

The upload key proves future updates come from you. **If you lose it or its password, Google support has to reset it, which takes days.** Keep two copies somewhere safe (for example a USB stick and a password manager), and **never** put it in the project folder or on GitHub.

1. Find `keytool`. It comes with the Java that Flutter uses:
   ```powershell
   C:\Users\phath\flutter\bin\flutter.bat doctor -v
   ```
   Under "Android toolchain", note the "Java binary at:" folder. `keytool.exe` is in the same folder.
2. Create the key, outside the project. Use your Java folder from step 1:
   ```powershell
   & "C:\path\to\java\bin\keytool.exe" -genkey -v -keystore "$env:USERPROFILE\lulama-upload.jks" -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```
   It asks for a password and some details (name, organisation, country). Remember the password.
3. Create `flutter_app\android\key.properties` with this text. Use your own passwords, and write the path with `/` slashes:
   ```
   storeFile=C:/Users/phath/lulama-upload.jks
   storePassword=YOUR_KEYSTORE_PASSWORD
   keyAlias=upload
   keyPassword=YOUR_KEY_PASSWORD
   ```
   This file is git-ignored, so it is never committed. Check with `git status`: it must **not** appear in the list.

Without `key.properties`, release builds are signed with the debug key. Gradle logs a warning, but Flutter hides it unless you add `--verbose`. That is fine for testing on your own phone, but **Play rejects debug-signed uploads**.

**Check which key signed a build** before uploading:
```powershell
& "C:\path\to\java\bin\keytool.exe" -printcert -jarfile build\app\outputs\bundle\release\app-release.aab
```
If the owner says `CN=Android Debug`, `key.properties` was not found: fix it and build again.

**Your own phone:** the LULAMA on your phone now is signed with the debug key. Android refuses to install an app signed with a different key over it, so the first build signed with your upload key needs an uninstall first, **and uninstalling deletes LULAMA's data** (likes, playlists, play counts, settings). Export Settings → Backup first, uninstall, install the new build, then restore the backup. Your music files are not touched.

## 2. Set the version

In `flutter_app/pubspec.yaml`:
```yaml
version: 1.0.0+1
```
`1.0.0` is what users see. `+1` is the internal build number, and **it must go up by at least 1 for every upload** (for example `1.0.1+2`). Also add the release to `CHANGELOG.md`.

## 3. Build the app bundle (AAB)

```powershell
cd "C:\Users\phath\Downloads\lulama (1)\flutter_app"
C:\Users\phath\flutter\bin\flutter.bat build appbundle --release --obfuscate --split-debug-info=build/symbols
```
The file to upload:
```
flutter_app\build\app\outputs\bundle\release\app-release.aab
```
**Keep `build\symbols` for each released version** (copy it somewhere safe and name it with the version). Without it, crash reports from that version can't be read.

To check a release on your own phone first:
```powershell
C:\Users\phath\flutter\bin\flutter.bat build apk --release --split-per-abi --obfuscate --split-debug-info=build/symbols
& "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" install -r build\app\outputs\flutter-apk\app-arm64-v8a-release.apk
```

## 4. Google Play Console

1. **Developer account:** sign up at https://play.google.com/console. There is a one-time fee (US$25), and you must verify your identity.
2. **Payments profile:** needed to sell paid apps. Play Console → Setup → Payments profile. South Africa is a supported merchant country.
3. **Create app:**
   - Name: LULAMA
   - Default language: English
   - App or game: **App**
   - Free or paid: **Paid**. **You can't switch a free app to paid later**, so choose Paid from the start if you plan to charge.
4. **Store listing:** copy the texts from `docs/STORE_LISTING.md`, then upload:
   - the icon (512×512 PNG);
   - a feature graphic (1024×500);
   - at least 4 phone screenshots (the list is in the store listing doc).
5. **Privacy policy:** Play needs a public web address. Put `docs/PRIVACY_POLICY.md` online, for example as a GitHub Pages page or a free Google Sites page, and paste its link.
6. **App content** (Policy → App content):
   - **Ads:** No.
   - **App access:** all features available without special access.
   - **Content rating:** fill in the questionnaire. A music player with no user-generated content is rated for everyone.
   - **Target audience:** 13+ is simplest (choosing under-13 adds Families policy requirements).
   - **Data safety:** see section 5.
   - **News app:** No. **Government app:** No.
7. **Pricing:** Monetize → Products → App pricing. Set the price; Play converts it per country. Choose the countries.
8. **Testing first. This is required for new personal accounts.** Google requires new *personal* developer accounts to run a **closed test with at least 12 testers for 14 days in a row** before production is unlocked. Use Testing → Closed testing, upload the AAB, add testers' Google accounts, and keep it running for 14 days.
9. **Play App Signing:** accept it when asked on the first upload. Google keeps the final app-signing key, and you keep your upload key.
10. **Production:** Production → Create new release → upload the AAB → release notes from `CHANGELOG.md` → Review → **Start rollout**. Google's review usually takes a few days.

## 5. Data safety form

LULAMA collects and shares **no data**: no network access, no analytics, no ads, no account.

- Does your app collect or share any of the required user data types? **No.**
- Is all user data encrypted in transit? Not applicable (nothing is transmitted).
- Can users request deletion? Not applicable (no data leaves the phone). Uninstalling deletes everything.

**About voice commands:** LULAMA uses Android's built-in speech recognition service, which belongs to the phone (usually Google), not a library inside LULAMA. LULAMA never receives or sends audio, only the recognised text, which stays on the phone. That is why "No data collected" is accurate. The privacy policy explains it to users.

## 6. Every update

1. Raise the version (`1.0.1+2`).
2. Add the release to `CHANGELOG.md`.
3. Run `flutter analyze` and `flutter test`.
4. Build the AAB (section 3) and keep that version's `build\symbols`.
5. Play Console → Production → Create new release → upload.

## 7. Before your first upload, check

- [ ] `support@example.com` replaced everywhere
- [ ] `key.properties` created; upload key backed up in two places
- [ ] Version set; `CHANGELOG.md` updated
- [ ] Privacy policy online, with its link pasted into Play Console
- [ ] Release APK tested on a real phone (the checklist is in `docs/TESTING.md`)
- [ ] Screenshots taken (list in `docs/STORE_LISTING.md`)
