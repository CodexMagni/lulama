# Running LULAMA on Android

## Part A: One-time setup on the computer

### 1. Flutter SDK
LULAMA needs Flutter installed at `C:\Users\phath\flutter`.

- Check it's there:
  ```
  C:\Users\phath\flutter\bin\flutter --version
  ```
  This should print `Flutter 3.50.0 • channel stable`.
- If it says "not recognized", Flutter isn't installed yet. Download the stable Windows zip from https://docs.flutter.dev/get-started/install/windows and unzip it so that `C:\Users\phath\flutter\bin\flutter.bat` exists.

### 2. Put Flutter on your PATH (so you can just type `flutter`)
1. Press **Start**, type **environment variables**, and open **"Edit environment variables for your account"**.
2. Select **Path**, click **Edit**, then **New**, and add `C:\Users\phath\flutter\bin`.
3. Click **OK** on every window. Then **close and reopen** VS Code and any terminals.
4. Test it:
   ```
   flutter --version
   ```

### 3. Point Flutter at your Android SDK
The Android SDK and Java 21 are already on this PC. Run:
```
flutter config --android-sdk "C:\Users\phath\AppData\Local\Android\Sdk"
flutter doctor --android-licenses
```
Press `y` to accept every licence. Then:
```
flutter doctor
```
"Flutter" and "Android toolchain" should show ✓. Lines for Chrome, Visual Studio or Xcode can show ✗; LULAMA doesn't need them.

### 4. Create the Android project folder (one time)
```
cd "C:\Users\phath\Downloads\lulama (1)\flutter_app"
flutter create --org com.lulama --project-name lulama --platforms=android .
flutter pub get
```
This adds the `android\` folder next to `lib\`. It doesn't touch the LULAMA code.

> The Android-specific setup (permissions, the background-playback service, the launcher icons and the Kotlin code that reads your music library) is applied by Claude after this step. If you run step 4 yourself, ask Claude to "apply the Android patch" before step 7.

---

## Part B: Prepare your phone (one time)

### 5. Turn on Developer options and USB debugging
1. On the phone, open **Settings → About phone**. On Samsung it's **Settings → About phone → Software information**.
2. Tap **Build number** 7 times until it says *"You are now a developer"*.
3. Go back to **Settings → System → Developer options**. On Samsung it's **Settings → Developer options**.
4. Turn on **USB debugging**.

### 6. Connect the phone
1. Plug the phone into the PC with a USB cable that carries data (some charge-only cables don't).
2. On the phone, tap **Allow** on *"Allow USB debugging?"*. Tick *"Always allow from this computer"*.
3. If the phone asks what the USB connection is for, choose **File transfer**.
4. On the PC, check the phone is visible:
   ```
   adb devices
   ```
   You should see a line ending in `device`. If it says `unauthorized`, unlock the phone and accept the prompt. If nothing shows, try another cable or USB port.
5. Flutter should see it too:
   ```
   flutter devices
   ```

---

## Part C: Run the app

### 7a. Run it from VS Code (easiest)
1. In VS Code, open **Extensions** (Ctrl+Shift+X), install **Flutter** (it installs **Dart** too), and restart VS Code.
2. Open the folder `C:\Users\phath\Downloads\lulama (1)\flutter_app`.
3. In the **bottom-right status bar**, click the device name and pick your phone.
4. Open `lib\main.dart` and press **F5** (Run → Start Debugging).
5. The first build takes **5–15 minutes** while Gradle downloads its parts. Later builds take seconds.
6. While it runs, saving a file hot-reloads the app. Press **Shift+F5** to stop.

### 7b. Or run it from a terminal
```
cd "C:\Users\phath\Downloads\lulama (1)\flutter_app"
flutter run
```
While it's running:
- `r` = hot reload
- `R` = restart
- `q` = quit

### 8. First launch on the phone
1. A splash screen appears, then the **Welcome** screen.
2. Tap **Find my music**. Android asks *"Allow LULAMA to access music and audio?"*. Tap **Allow**.
3. LULAMA scans the phone and shows **"Found N songs"**. Tap **Continue**.
4. Type your name (e.g. *Phathu*) and tap **Start listening**.
5. If Android asks to allow **notifications**, tap **Allow**. That gives you the playback controls on the lock screen and in the notification shade.
6. The first time you open **Voice**, allow the **microphone**.

> If it says it found 0 songs, the music files must be on the phone itself (Music or Download folder), not only in a streaming app. You can also use **Settings → Import files**.

---

## Part D: Install LULAMA as a normal app (no cable needed afterwards)

### 9. Build the release APK
```
cd "C:\Users\phath\Downloads\lulama (1)\flutter_app"
C:\Users\phath\flutter\bin\flutter.bat build apk --release --split-per-abi --obfuscate --split-debug-info=build/symbols
```
What the options do:
- `--split-per-abi` makes one smaller APK per phone type instead of one big one for all.
- `--obfuscate` scrambles the app's internal code names, making the APK smaller and harder to copy. Your saved settings are not affected.
- `--split-debug-info=build/symbols` keeps the information needed to read crash reports in `build\symbols`. **Keep that folder for each version you install**: without it, a crash report from that version can't be read. `flutter clean` deletes it, so copy it somewhere safe first if you need it.
- R8 shrinking (removing unused Java/Kotlin code) is switched on automatically for release builds.

The file for almost every phone is:
```
C:\Users\phath\Downloads\lulama (1)\flutter_app\build\app\outputs\flutter-apk\app-arm64-v8a-release.apk
```
(Very old 32-bit phones need `app-armeabi-v7a-release.apk` instead.)

To read a crash stack trace from an obfuscated build, save it as `crash.txt`, then run:
```
C:\Users\phath\flutter\bin\flutter.bat symbolize -i crash.txt -d build\symbols\app.android-arm64.symbols
```

### 10. Put it on the phone
**Option 1, with the cable:**
```
adb install -r build\app\outputs\flutter-apk\app-arm64-v8a-release.apk
```

**Option 2, without the cable:** copy `app-arm64-v8a-release.apk` to the phone (USB file transfer, Google Drive, WhatsApp to yourself…). Then:
1. Tap the file on the phone.
2. If Android warns about unknown sources, tap **Settings** and turn on **Allow from this source**.
3. Go back and tap **Install**.

LULAMA then appears in your app drawer with the person-with-headphones icon.

> This build is signed with the debug key, which is fine for your own phone. It can't be uploaded to the Play Store as-is; that needs a release signing key.

---

## Troubleshooting

| Problem | Fix |
|---|---|
| `flutter` is not recognized | Redo step 2, then reopen the terminal or VS Code. |
| `adb devices` shows nothing | Try another cable or port, set USB mode to File transfer, and re-toggle USB debugging. |
| `unauthorized` | Unlock the phone and accept *Allow USB debugging*. |
| Build fails with "license not accepted" | Run `flutter doctor --android-licenses` and press `y` to each. |
| Gradle download is very slow / times out | It's the internet connection. Run the command again and it resumes. |
| App shows 0 songs | Check **Settings → Apps → LULAMA → Permissions → Music and audio = Allowed**, then **Settings → Scan for new music** in LULAMA. |
| No sound | Check the phone's media volume, and that the LULAMA volume isn't muted (say "unmute" in Voice). |
| "App not installed" | Uninstall any older LULAMA first, then install again. |
