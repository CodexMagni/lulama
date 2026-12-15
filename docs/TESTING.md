# Testing LULAMA

## Automated checks

Run these from the `flutter_app` folder:

```powershell
cd "C:\Users\phath\Downloads\lulama (1)\flutter_app"
C:\Users\phath\flutter\bin\flutter.bat analyze      # must say: No issues found!
C:\Users\phath\flutter\bin\flutter.bat test         # must say: All tests passed!
```

The same two checks run on GitHub for every push (`.github/workflows/flutter.yml`).

**What the tests cover** (in `test/`):

| Area | Files |
|---|---|
| Queue edits, shuffle, discovery, LRC parsing, validators, number words | `logic_test.dart` |
| Voice command parser (50+ phrases) | `logic_test.dart` |
| Search engine: punctuation, spacing, typos, numbers, short forms, ranking, suggestions, speed | `search_engine_test.dart`, `search_screen_test.dart` |
| Library build (background worker), incremental rescan | `library_build_test.dart`, `scan_diff_test.dart`, `library_state_test.dart` |
| Equaliser volume match, crossfade timing, widget colours, settings save/restore | `eq_volume_test.dart`, `playback_widgets_test.dart` |
| Embedded lyrics (MP3, FLAC, M4A tags) | `embedded_lyrics_test.dart` |
| Designs: contrast of every skin, the one-time design move, Settings pages at two phone sizes | `design_settings_test.dart` |
| Now Playing layouts at a real phone size, Reduce effects, About screen | `now_playing_test.dart`, `reduce_effects_test.dart`, `about_test.dart` |
| Smart Mix, Radio, Rediscover, album insights, motion | `smart_mix_test.dart`, `radio_test.dart`, `rediscover_test.dart`, `album_insights_test.dart`, `motion_test.dart` |

**Screen renders and speed benchmark** (not part of the normal run):

```powershell
C:\Users\phath\flutter\bin\flutter.bat test test_audit/screens_audit_test.dart   # PNGs in build\audit\
C:\Users\phath\flutter\bin\flutter.bat test test_audit/perf_bench_test.dart      # library build timings
```

## Release builds

```powershell
C:\Users\phath\flutter\bin\flutter.bat build appbundle --release --obfuscate --split-debug-info=build/symbols
C:\Users\phath\flutter\bin\flutter.bat build apk --release --split-per-abi --obfuscate --split-debug-info=build/symbols
```

## Manual test checklist (on a real phone, release build)

Install the release APK, then work through this list. Mark each item ✅ pass or ❌ fail, and write down what happened for every fail. Items marked **🔧 hardware** can only be tested on a real phone with that hardware.

### First run
- [ ] Fresh install: the splash, then onboarding, appear
- [ ] "Find my music" shows the explanation, then Android's music permission prompt
- [ ] Allow: songs are found, and the count is shown
- [ ] Deny once: a friendly explanation is shown, and you can try again
- [ ] Deny twice ("don't ask again"): LULAMA offers to open Settings
- [ ] Name entered appears on Home ("Hi, name")
- [ ] The notification permission is asked once, after onboarding

### Library and search
- [ ] Library: songs, albums, artists and favourites tabs; sorting; length filter
- [ ] A phone with no music shows the "Add music" state, not an error
- [ ] Search "vol 10" finds "Vol. 10"; a misspelt artist shows "Did you mean"
- [ ] The search filter chips narrow the results
- [ ] Settings → Music library → Scan twice: the second scan is near-instant and finds 0 new songs
- [ ] Add a song to the phone, then scan: it appears. Delete it, then scan: it disappears

### Playback 🔧
- [ ] Play, pause, next and previous from the app, notification, lock screen and widget
- [ ] Screen off for 10 minutes: music keeps playing
- [ ] Unplug wired headphones: music pauses
- [ ] Bluetooth headphones or car: play/pause/next buttons work 🔧
- [ ] Phone call comes in: music pauses, then resumes or stays paused sensibly 🔧
- [ ] Force-stop LULAMA, reopen: the same song and position are restored
- [ ] Gapless: a live album flows with no gap
- [ ] Crossfade 6 s: songs overlap smoothly, with no jump in volume
- [ ] Sleep timer 15 min: fades out and stops
- [ ] A corrupt or unsupported file in the queue: it is skipped with a message, and there is no crash
- [ ] A file deleted while it's in the queue: it is skipped with a message

### Sound
- [ ] Equaliser on, Deep Bass: bassier and **not quieter**
- [ ] Loudness boost +6 dB: louder, no crackling
- [ ] Volume match off: the explanation updates

### Screens and design
- [ ] Every tab and Settings page opens
- [ ] Each design in Design Studio applies everywhere
- [ ] Text size Small and Large: nothing cut off on Home, Library or Now Playing
- [ ] Rotate to landscape while playing: the landscape player shows
- [ ] Reduce effects on: no blur; turn on Battery Saver with "Automatically" on: effects reduce
- [ ] TalkBack on: buttons are read with names, and double-tap activates them 🔧

### Extras
- [ ] Lyrics: a song with lyrics in its file shows them; tap-along sync saves
- [ ] Voice: "next", "volume 30", "play <artist>" 🔧 (needs a microphone and a speech service)
- [ ] Widgets: add each of the 7; buttons work; the colours follow the setting
- [ ] Lock Mode opens; "open when charging" works 🔧
- [ ] Backup → export, change something, import: restored
- [ ] Settings → About: version shown; licences open; privacy text shown

### Edge cases
- [ ] Very long song titles and names in other languages or with emoji display without overflow
- [ ] A song with no artwork shows the LULAMA artwork
- [ ] Music on an SD card is found 🔧
- [ ] Remove the SD card (or delete the files) of a queue with Repeat all on: LULAMA shows "None of the songs in this queue can be played" and stops, instead of skipping round for ever 🔧
- [ ] Delete one song's file, then play it: "Couldn't play … · skipped" and the next song plays 🔧
- [ ] Settings → Backup → Import a file that isn't a backup: a clear message and nothing changes
- [ ] Import a real backup: a "Restore this backup?" sheet lists what it holds; Cancel changes nothing, Restore replaces it
- [ ] Android Settings → Google → Backup: LULAMA is not backed up to Google Drive 🔧

### Accessibility
- [ ] TalkBack on: each song row is read once as "<title> by <artist>" (no extra empty button after it)
- [ ] Small pills (Library tabs, Cover-Flow EQ/Lyrics/Sleep/Queue, Smart Mix Play/Discover, switches) react to a tap just outside their edge
- [ ] Phone text size at the largest: Home, Library, Now Playing and Settings stay readable without overlapping
