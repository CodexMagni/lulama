# What's new in LULAMA

This release adds:
- a new look, AURA;
- a rebuilt Up Next;
- twelve listening features.

Everything still happens on the phone: no account, no ads, no analytics, no network calls. Each section
says what changed, why, where the code is, and how it was tested. The last section lists what could not
be tested on a computer and needs checking on a phone.

---

## Monochrome and Theme Studio colours (newest)

- **Monochrome is the default look:** black `#080808`, cards `#111111`, sheets `#1C1C1C`,
  borders `#292929`, white text and buttons. The album art is the only colour. Secondary text is
  `#A3A3A3` rather than `#777`, which failed the 4.5:1 readability rule.
- **Presets:** Midnight, Graphite, Ocean, Sunset and Forest join Video Violet (the purple one) and
  the earlier palettes in Settings → Appearance → Colours.
- **Your accent colour:** type any HEX code (like `#FF5A5F`); it is made readable on dark
  automatically. Reset brings back the palette's own accent.
- **Fixed:** Home, Album, Lock, Sleep timer and the home-screen widgets used the old saved colours
  instead of the chosen palette, and art-less songs glowed purple. They now follow the palette.
- Tests: `test/palettes_test.dart` (contrast for every palette and HEX accents, saving, the HEX
  field, glow fallback, widget colours).

## New identity: Echo Mark, Video Violet, liquid glass, Cover-Flow

LULAMA has a new face. It's built from `LULAMA_DESIGN_PROMPT.md`, in the Android app only.

**What changed**
- **Logo:** the waveform mark is replaced by the **Echo Mark**: a smile-shaped cradle, a floating
  dot and three audio bars. In the Home header its bars breathe while music plays. The name
  **lulama** is now hand-written script with thick and thin strokes. A custom app name still
  shows in type.
- **Intro:** a glass face rises and blinks, then folds into the Echo Mark. "lulama" writes itself,
  a light sweeps across it, and the tagline and a "100% offline player" pill appear. It takes
  5.4 s on first launch and 2.7 s after that. A tap skips it, and with reduced motion it's a
  still frame.
- **Colours:** **Video Violet** (royal violet, lavender, rose) is the new default. Settings →
  Appearance → Colours also offers Violet + Peach, Monte Amber, Mesh Sky and Orchid Aura.
  *Colour from artwork* still works.
- **Liquid glass:** glass surfaces have a diagonal see-through fill and a bright edge at the top
  left. The blur is stronger, but still off with Reduce effects.
- **Now Playing:** the new default is **Cover-Flow**. The songs before and after the current one
  peek in from the sides, turned and overlapping. Swipe or tap one to play it. A glass pill shows
  the lyric line being sung, and pills below give EQ, Lyrics, Sleep and Queue. Orb, Vinyl Arc,
  Cinematic and Capsule are still in Design Studio.

**Kept:** every feature, the old palette (Violet + Peach) and every player layout.

**Not done from the design prompt:**
- Apple Pearl light mode. Some screens still use fixed white text.
- The two alternative wordmark styles (Nattive bold + script, Liquid Glass Tube).
- The tilted privacy chips on onboarding, the Home bento and mix cards, and the artist-page
  Privacy Vault card.
- The HTML preview, video and pictures that the prompt refers to are not in the project folder,
  so I worked from the written spec alone.

**Changed from the prompt:** side covers turn 18°, not 6°. At 6° the overlap looked flat.

**Tested:**
- `test/palettes_test.dart`: contrast for every palette, saving, and the picker.
- `test/echo_mark_intro_test.dart`: logo geometry, the header wordmark, intro timing, skip,
  reduced motion, and a small phone.
- `test/cover_flow_test.dart`: covers, tap, drag, following the player, the lyric pill, and
  liquid glass.
- Now Playing layout tests now include Cover-Flow.
- Renders: `test_audit/logo_audit_test.dart` (logo and intro frames) and the screens audit.

**Check on a phone:**
- how the intro feels at full speed;
- that the script looks smooth at real pixel density;
- Cover-Flow swipes with real artwork and a long queue;
- the stronger blur on an older phone.

---

## Song moments, A–B loop and Slowed

**What you can do**
- **Song moments.** Open the Now Playing menu (or long-press the player) → *Song moments & A–B loop* →
  *Pin this moment*. A peach dot appears on the seek bar. Tap a moment in the list to jump to it, or
  give it a name ("the bridge") or remove it. You can keep up to 12 moments per song and 500 songs
  of moments. They're saved on the phone only.
- **A–B loop.** In the same sheet, tap once to set A, again to set B, and a third time to stop. The
  part between the two points repeats and shows as a peach band on the seek bar. The loop stops
  when the song changes, and crossfade pauses while it runs.
- **Slowed.** Playback speed has a new *Slowed · 0.85×* step. Tempo drops, but pitch stays the
  same. There is no reverb: just_audio on Android only offers EQ and loudness effects.

**Code:** `lib/core/logic/ab_loop.dart`, `lib/data/repositories/song_moments.dart`,
`lib/features/now_playing/song_moments_sheet.dart`, the marks in
`lib/core/widgets/glass_progress_bar.dart`, and the loop check in `LulamaAudioHandler._checkCrossfade`.

**Tested:** `test/song_moments_test.dart` (9 tests):
- the loop steps, the jump point and the labels;
- moment sorting, replacing a moment within 2 s, the limits, saving, and ignoring bad data;
- dot and band positions on the seek bar;
- the sheet: pin, jump, loop and remove.

**Check on a phone:** the jump back to A runs inside the real player, which a computer test can't
run. It checks about every 0.1–0.25 s, so the loop may play a fraction of a second past B.

---

## 0. Violet + Peach

**What.** LULAMA has its own colours now, taken from the Violet + Peach moodboard
(PANTONE 17-3938 Violet, 15-1547 Peach Fuzz) and the warm, layered smart-home screens
you shared:
- Deep aubergine background with a violet glow and a warm peach light.
- Cream main buttons, cream selected pills, and a floating dock whose open tab is a lit cream orb.
- One word of some headlines in serif italics and Peach Fuzz: "Hi, *name*", "What are we *playing* today?", "Up *next*", "Your *way.*".
- **Home:** a search bar with Voice and Equaliser buttons, a round profile button (opens
  Identity Studio), and Recent / Unplayed / Top as a row of pills instead of the sideways tabs.
- **Now Playing:** Equaliser, Sleep timer, Lock Mode and Lyrics float around the orb.

**Kept.** The old artwork colours are one switch away: **Settings → Appearance → Colour from
artwork** (off by default). Nothing was removed: every feature the hotspots and pills open was
already there, and Search is still a tab.

**Not copied.** The redesign plan written for the web prototype (`src/`) also listed a format pill
(FLAC · 24-bit), a spinning vinyl and new skin presets. Those weren't brought over, and the
half-finished web changes are still uncommitted.

**Tested.**
- Contrast: every text colour on every surface, cream buttons, and text on the violet glow.
- The setting: off by default, saved, and it switches the colours.
- Buttons and pills: cream with plum text.
- Serif accent: italic, peach, and read out as plain text.
- Home: the pills switch tabs, and the search bar's three buttons go to Search, Voice and the Equaliser, each reachable by TalkBack (a test found that the mic wasn't, and it was fixed).
- Hotspots: on screen and clear of the artwork at 320 and 412 dp, and they hide on short phones.
- Every screen was rendered at normal and small sizes.

**Check on your phone.** The serif comes from Android itself (usually Noto Serif). The tests
used a stand-in, so check the italic words look right on your phone.

## 1. AURA: one look, coloured by the music

**What.** Every screen takes its colours from the artwork of the song that's playing.
- Colours fade over 600 ms when the song changes.
- Text sizes, spacing, corners and animation speeds come from one shared set of values.
- Lists use one song row; Home's shelves use one album card and one artist circle.
- A hidden **Design gallery** shows everything with live contrast ratios: About → tap the version 7 times.

**Why.**
- The 15+ fixed designs gave each screen its own sizes and colours.
- Some text fell below readable contrast on bright artwork.
- AURA makes every screen consistent and keeps text readable (WCAG AA) on any cover.

**Removed (as agreed).** The fixed colour designs and Design Studio's colour pickers. Design Studio still
sets the player style, buttons, navigation and Home cards.

**Files.**
- Tokens and colour: `lib/core/theme/aura.dart`, `lib/core/atmosphere/aura_controller.dart`.
- Components: `lib/core/widgets/aura_components.dart`, `common.dart`, `like_button.dart`.
- Gallery: `lib/features/design_gallery/`.
- About 470 spacing and corner values and 106+ text colours across the screens were moved onto the tokens.

**Small phones, landscape, tablets.** Every screen was rendered at 320 × 568 dp, in landscape and on a tablet. These overflows were fixed:
- Now Playing: the orb shrinks to fit.
- Sleep timer: the dial sizes to the space and the page scrolls.
- Transport and lock-screen controls.
- Search tiles, the Smart Mix card and the Home card.

**Tested.**
- Contrast on bright, dark and grey artwork.
- A guard test that fails if old fixed colours or loose animation times come back.
- Screen-reader activation of every component.
- 1.3× text.
- Small-phone and landscape layout tests, confirmed to fail on the old layout.
- The gallery at small and tablet sizes.

See [DESIGN_SYSTEM.md](DESIGN_SYSTEM.md).

## 2. Up Next timeline

**What.** Up Next reads as a timeline:
- **Played**: the last 3 songs, with "Show all history".
- A **Now playing** card with a progress line.
- **Playing next**: songs you added.
- **From <album / playlist / search>**: the rest of the queue.

Actions:
- Tap a song to jump to it or replay it.
- Drag to reorder.
- Swipe to remove, with **Undo**.
- Shuffle, Repeat, Clear upcoming, Save as playlist.
- A "Jump to now playing" button, and the time left in the queue.

**Removed (as agreed).** The queue card deck and the full-screen artwork view.

**Why.** It was hard to see what had played, what you added and what came from the album.

**Data.**
- Every play is recorded on the phone: when it started, how long you heard it, and whether you finished it.
- The full queue, your added songs, the source and the position come back after a restart.

Two bugs were fixed along the way:
- Long queues could resume on the wrong song.
- Deleted songs could shift the restored position.

**Files.**
- `lib/core/logic/queue_model.dart`, `queue_timeline.dart`.
- `lib/features/queue/queue_screen.dart`, `lib/audio/audio_handler.dart`.
- `lib/data/models/play_event.dart`, `lib/data/repositories/resume_store.dart`.
- Database version 3 adds the `play_history` table.

**Tested.**
- History, reorder rules, remove and undo, clear, shuffle of upcoming songs only.
- Restore with deleted songs, and the 500-song window.
- The play rules: under 3 s is not a play, under 30 s is a skip, 80% counts as finished.
- The screen: sections, jump button, undo.

## 3. Listening features

| # | Feature | What it does | Files | Tested by |
|---|---|---|---|---|
| 1 | **Living Now Playing** | The orb breathes and its light drifts in colour while music plays. Swipe left/right to skip (haptic tick and a "Next" bubble), down to close, up for Up Next. **Long-press** for lyrics, sleep timer, EQ, add to playlist, album, artist, share. | `core/atmosphere/color_drift.dart`, `features/now_playing/` | `living_now_playing_test.dart`: drift maths, stepping and stopping, long-press sheet |
| 2 | **Visualiser** | Bars, Wave or Dots above the progress bar (Settings → Playback, **off by default**). It is **decorative**: it moves with playback, not with the sound. Reacting to the sound would need the microphone permission. ~30 fps, paint only, stops when paused, hidden or with reduce motion. | `features/now_playing/visualiser.dart` | `visualiser_test.dart`: patterns, no frames when paused/off/reduce motion, all styles paint |
| 3 | **Mixes for you** (Home) | Morning, Focus, Workout, Late night and Forgotten favourites, made from *when and how you* listen. A mix appears once it has 5 songs; the one for this time of day comes first. Long-press a mix to see how it's chosen. The greeting was already there. | `core/logic/listening_insights.dart`, `features/insights/` | `listening_insights_test.dart`, `insights_screens_test.dart` |
| 4 | **On this day** (Home) | What you played on today's date in earlier years. Leap days are handled. | same | same |
| 5 | **Yearly recap** | Story cards: minutes, song of the year, top artists, album, when you listened, new artists. Shown from 20 plays. **Share** turns the card into a picture and opens the phone's share sheet. Nothing is sent unless you choose where. | `features/insights/recap_screen.dart` | card order, not-enough state, share button present |
| 6 | **Listening stats** (Settings → Listening stats) | Time, plays, skip rate, best streak, minutes by hour and by weekday, top songs and artists, for this week, month, year or all time. | `features/insights/stats_screen.dart` | numbers, period switch, charts read out as text |
| 7 | **Crossfade, normalisation, gapless** | New: **Even out loudness** (Settings → Playback, off by default) uses ReplayGain tags in MP3, FLAC, Ogg and M4A files to turn loud songs down. It never boosts, untagged songs are unchanged, and a crossfade keeps each song's own level. Crossfade and gapless were already there. | `core/logic/replay_gain.dart`, `data/sources/replay_gain_reader.dart`, `audio/audio_handler.dart` | `replay_gain_test.dart`: real tag layouts for each format, a real file on disk, volume maths |
| 8 | **Resume long tracks** | Songs of 20 minutes or more (mixes, audiobooks, podcasts) start where you stopped. Finished or barely started ones start over. Up to 200 are remembered. Settings → Playback. | `data/repositories/long_track_positions.dart`, `audio/player_controller.dart` | `long_track_positions_test.dart` |
| 9 | **Folders** | Library → **Folders** browses music as it's stored. A folder can be played, hidden, or made one of the only folders shown. Settings → Your library lists the rules. Files are never touched. | `core/logic/folders.dart`, `features/library/folders_screen.dart` | `folders_test.dart`: rules, browsing, hide with Undo, settings card |
| 10 | **Search** | New: words from **saved lyrics** find the song and show the line. Typo-tolerant search and recent searches were already there. | `core/search/lyrics_search.dart`, `features/search/` | `lyrics_search_test.dart`, `search_screen_test.dart` |
| 11 | **Haptics, squishy buttons, like animation** | New: the heart pops with a six-dot burst and a firmer haptic. Haptics and press-squish were already there. | `core/widgets/like_button.dart` | `like_button_test.dart`: pop, burst, haptics, reduce motion, toggle semantics |
| 12 | **Home-screen widget** | Already there: 7 widget layouts (small, medium, large, artwork, favourites, playlist, play/pause), kept in step with the app. No change this release. | `features/widgets/`, `android/…/LulamaWidgets.kt` | `playback_widgets_test.dart` (existing) |

---

## Not tested on a computer: please check these on your phone

The automated tests run without a phone, so they can't play audio, open the database file or
draw Android home-screen widgets. These need a check by hand:

1. **Database upgrade.** Install over the previous version and confirm your library, playlists, likes and stats are all there. After a few songs, **Settings → Listening stats** should show plays. This creates the new `play_history` table.
2. **Up Next on a real queue:**
   - drag to reorder;
   - swipe to remove, then **Undo**;
   - Save as playlist;
   - close and reopen the app: the queue, your added songs and the position should come back.
3. **Even out loudness:**
   - Turn it on and play a loud tagged song next to a quiet one.
   - Try it with crossfade on: there should be no jump in volume at the overlap.
   - Untagged songs should sound unchanged.
4. **Resume long tracks:**
   - Play a mix of 20 minutes or more partway, play something else, then go back to the mix.
   - Also check that **holding the skip buttons** still seeks. Now Playing has a new long-press, and it should not take over that hold.
5. **Folders:** Library → Folders shows your real folders. Hiding one removes its songs everywhere; removing the rule (×) in Settings → Your library brings them back.
6. **Share a recap card:** the share sheet opens with a picture.
7. **Visualiser and colour drift:** these look right and the phone doesn't get warm over a long session. Both stop when paused.
8. **Haptics:** feel right on your phone (liking, swiping songs).
9. **Home-screen widgets** still update and their buttons work.
10. **TalkBack and large text:** move through Home, Up Next, Stats and Folders.

Known limits:
- The light colour scheme isn't offered yet.
- The visualiser does not react to the sound itself.
- ReplayGain in UTF-16 ID3 tags isn't read; those songs play unchanged.
