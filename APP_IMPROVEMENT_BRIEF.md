# LULAMA App Improvement Brief

Paste this into Claude Code / your coding assistant, with the repository open.

## Role and objective

Act as a senior Flutter, Android, product-design, and QA engineer. Improve LULAMA from its current usable prototype state into a polished, release-ready offline Android music player.

Work from the repository. Do not assume features exist unless they are in `flutter_app/lib/`, tested, or confirmed by the app code. The Android app is the source of truth. The React/Vite app is only an older web prototype.

Before changing code:

1. Inspect `flutter_app/`, `docs/`, `test/`, and `android/`.
2. Preserve existing behavior and naming.
3. Identify and fix the highest-impact issues first.
4. Add focused tests for behavior changes.
5. Run `flutter analyze`, `flutter test`, and the smallest relevant release build checks.
6. Do not commit secrets or generated build artifacts.

## Product summary

LULAMA is a private, offline music player for Android:

- Uses the user's real on-device audio files.
- Has no account, ads, analytics, trackers, or network requirement.
- Includes library, search, queue, playlists, now playing, lyrics, equaliser, sleep timer, voice control, lock mode, widgets, insights, and custom visual themes.
- Must remain fast and reliable on small phones, in landscape, and on tablets.
- Must remain understandable and accessible with large text and TalkBack.

## Audit findings

### P0: Publication blockers

1. Replace every placeholder support address (`support@example.com`) before release:
   - `flutter_app/lib/app/app_info.dart`
   - `docs/PRIVACY_POLICY.md`
   - `docs/STORE_LISTING.md`
   - any other repository occurrence.
2. Create a real Play upload key and `flutter_app/android/key.properties`.
3. Confirm the final privacy policy is hosted on a public URL and that the URL is added to Play Console.
4. Complete and verify a real-release build, not only a debug build.
5. On a real phone, verify the release build with R8/shrink/obfuscation, because the repository has not reported a real-device release playback check.
6. Make the support email a real operational address before shipping; do not leave placeholder policy or store metadata.

### P1: Android correctness and edge cases

Test and fix any remaining issues around:

- Corrupt, unsupported, deleted, moved, or unmounted files.
- Permission denial once and permanently denied.
- Android 13/14 notification and media permissions.
- SD-card and removable-storage scanning.
- Phone calls, wired/Bluetooth headphone disconnects, and Bluetooth/car controls.
- Force-stop and restart while restoring the active song and position.
- Gapless playback and crossfade timing.
- Screen-off playback and foreground media service stability.
- Queue persistence, reorder, remove with undo, shuffle, and replay.
- Incremental library rescans: no duplicate tracks and fast second scans.
- Very long titles, multilingual text, emoji, missing artwork, and missing metadata.
- Large text and TalkBack in every screen.
- Tablet and landscape layouts, including the now-playing and queue screens.

Do not add mock tracks or sample playlists to the Android app.

### P1: Automated verification

The current verified checks are:

- `flutter analyze`: passes with no issues.
- `flutter test`: passes.
- `npm run build`: passes.

Do not weaken tests or delete failing tests. Keep the suite and add coverage for fixes. Add real widget tests for any UI behavior changed.

The existing `docs/TESTING.md` should remain the manual release checklist. Update it whenever workflows or controls change.

### P1: Web prototype cleanup

The React/Vite prototype has several repository mismatches:

- It is not the Android product.
- `.env.example` advertises a Gemini API key even though the app does not use Gemini.
- `package.json` includes `@google/genai`, but there is no network or AI behavior in the app.
- `vite.config.ts` uses `__dirname`, and the build currently reports that this is deprecated by Vite's native config loader.
- `expo_app/` is an unused stub and should be removed unless the project intentionally resumes Expo support.

Prefer removing unused AI dependencies and credentials, modernizing the Vite config, and clearly labeling the web prototype as non-production. Keep the Android app offline and private.

### P2: Empty-library UX

The visual review found the following:

- Onboarding is polished and communicates the offline/no-demo-track promise clearly.
- The empty Home state is honest and useful: it explains that no songs are loaded and offers file/folder actions.
- The repeated file/folder actions on desktop may become too dominant: the right rail and the empty card both present the same primary and secondary actions.
- Desktop layout has a very wide unused region around the central 520 px viewport. If the web prototype remains, reduce the visual emptiness or add a useful desktop shell state.
- On narrow mobile, the empty state should keep its primary action, bottom navigation, and critical text visible without crowding.
- The `+9 dB` quick bass default should be rechecked. The UI should not imply a stronger sound setting than the user selected. Prefer a neutral default such as 0 dB unless the product intentionally starts boosted.

Improve copy if needed:

- Explain the Android permission reason before opening the system picker.
- Distinguish choosing individual files from choosing a folder.
- Show scan progress and a result summary.
- Include retry/help actions for denied or unusable file access.

### P2: Accessibility and interaction quality

- Audit every icon-only button for a clear accessible label.
- Check touch target size, focus order, keyboard behavior, and 200%/large-text rendering.
- Ensure contrast remains WCAG AA in every skin and artwork palette.
- Remove unnecessary animation for Reduce Effects and Battery Saver.
- Ensure all gesture controls have visible or accessible alternatives.
- Avoid hiding primary actions behind gestures.
- Confirm that every modal, sheet, timer, and settings control can be dismissed predictably.
- Avoid toast-only confirmation for destructive or important actions.

### P2: Design consistency

Use the existing design system as the source of truth:

- `docs/DESIGN_SYSTEM.md`
- `flutter_app/lib/core/theme/`
- `flutter_app/lib/core/widgets/aura_components.dart`
- `flutter_app/lib/features/design_gallery/`

Do not introduce a new visual language when an existing component, token, or skin already covers it. Prioritize:

1. Readability
2. Consistent spacing and radii
3. Predictable hierarchy
4. Smooth but restrained motion
5. Strong empty, loading, error, and offline states

### P3: Product polish

After blockers and regressions are fixed:

- Improve first-run onboarding with actual permission feedback and no dead ends.
- Make library scanning progress and rescan status obvious.
- Improve queue editing and timeline information.
- Improve equaliser preset discovery and explain volume matching/loudness effects.
- Make lyrics loading and fallback states clearer.
- Make voice control show a reason before and after permission/speech failures.
- Improve insight and recap screens for both phone and tablet layouts.
- Add a robust backup/restore status flow with validation and cancellation.
- Provide clear offline behavior for every screen.

## Security and privacy review

Because LULAMA's promise is private and offline:

- Remove unused network dependencies and credentials from both prototypes.
- Confirm no analytics, trackers, runtime telemetry, or AI calls exist.
- Confirm voice control uses only the platform speech service and state that behavior clearly.
- Audit all external intents, file sharing, export, and backup paths for accidental data exposure.
- Keep listening history and library data on-device unless the user explicitly exports/shares it.
- Ensure error logs do not contain file paths or track metadata that could be sensitive.

## Required execution plan

Work in this order:

### 1. Baseline

- Record `flutter analyze` and `flutter test` results.
- Record `npm run build` result.
- Scan for placeholder values, TODOs, unused prototypes, and release blockers.
- Confirm no mock audio or demo playback exists in the Android app.

### 2. Fix blockers

- Replace placeholders and prepare the real release configuration.
- Fix concrete Android crashes or edge-case failures.
- Remove the unused web dependencies and Expo stub only if confirmed safe.

### 3. Add tests

- Add focused tests around each changed behavior.
- Include empty states, permission failures, deleted files, queue persistence, and accessibility-sensitive layouts.

### 4. Improve UX

- Fix the empty-library desktop/mobile duplication.
- Improve loading, error, denied-permission, and success states.
- Improve consistency between Flutter and the design document.

### 5. Final verification

- Run analysis and the full test suite.
- Run a web production build.
- Produce release APK/app bundle instructions only after checking signing configuration.
- Summarize changed files, test evidence, remaining hardware-dependent checks, and any unresolved items.

## Expected deliverables

Return a concise implementation report with:

1. Completed fixes
2. Files changed
3. Tests added or updated
4. Verification commands and results
5. Known remaining issues
6. A real-device checklist that has not yet been completed

Do not describe a fix as complete until it is implemented and verified.

---

## Implementation status (2026-12-15)

Checked against the repository after commits d626c5c, d67095e and ef5bb3f.

| Item | Status |
|---|---|
| P0 Placeholder support email | **Needs you.** `support@example.com` is still in `app_info.dart`, `PRIVACY_POLICY.md`, `STORE_LISTING.md`, `RELEASE_GUIDE.md`. A real address must come from the owner. |
| P0 Upload key / `key.properties` | **Needs you.** Not created: it needs your own passwords and must never be committed. Without it, release builds are debug-signed (the build warns). Steps in `docs/RELEASE_GUIDE.md`. |
| P0 Hosted privacy policy URL | **Needs you** (publish `docs/PRIVACY_POLICY.md` somewhere public, add the URL in Play Console). |
| P0 Release build | Done: `flutter build apk --release` (R8 on). Real-phone release playback check still to do. |
| P1 Broken / deleted / unmounted files | Fixed: with Repeat all and every file gone the player now stops with a message instead of skipping for ever (`core/logic/broken_songs.dart`). Single broken songs were already skipped. Messages never contain file paths. |
| P1 Permission denied once / for good | Already handled (Permissions screen: Allow, then "Open LULAMA in phone settings"). |
| P1 Calls, headphones, Bluetooth, focus | Already handled by just_audio/audio_session; hardware check still needed. |
| P1 Long / multilingual / emoji titles | Covered by the new accessibility test data; on-phone check in TESTING.md. |
| P1 Large text, TalkBack | Fixed: song rows no longer expose an extra empty button. New `test/accessibility_test.dart` checks labelled controls and 48 dp targets on nine screens. |
| P1 Web prototype cleanup | Done: `@google/genai`, `express`, `dotenv` removed; Gemini key gone from `.env.example`; `vite.config.ts` without `__dirname`; labelled non-production; `npm run build` and `tsc` pass. |
| P1 `expo_app/` stub | Removed (config and tokens only, no code). |
| P2 `+9 dB` quick bass | Web prototype now starts at 0 dB ("Off"). The Android app had no boosted default. |
| P2 Touch targets | Fixed: labelled pills, links, switches and fields answer to 48 dp without changing their look. |
| P2 Contrast in every skin | Tested for every palette and for custom HEX accents (`test/palettes_test.dart`). |
| P2 Destructive actions confirmed | Import backup now asks first (shows what the file holds); playlist delete already did. |
| P3 Backup restore validation | Done: the whole file is checked before anything is replaced; a damaged file changes nothing. |
| Security: network / analytics / AI | Confirmed none in the Android app; enforced by `test/privacy_backup_test.dart` (no INTERNET permission, no network or analytics packages). |
| Security: data leaving the phone | Android cloud backup turned off (`allowBackup="false"`). Old exported backups are cleared from the cache on the next export. Sharing only happens when the user taps Share. |
| Voice control | Uses the phone's speech service only; the screen already says Android may process speech on its own servers. |
| Desktop empty-state duplication | Not changed: applies only to the web prototype, which is now labelled non-production. |
| P3 queue/EQ/lyrics/insights polish | Mostly present already (scan progress, new-song count, EQ presets, lyrics fallbacks); no further changes this pass. |

Still to check on a real phone: release playback with R8, screen-off playback, calls and
Bluetooth/car controls, SD-card removal, force-stop restore, TalkBack and largest text.
