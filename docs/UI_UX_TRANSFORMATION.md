# LULAMA: UI/UX transformation (Orchid Editorial)

This records the December 2026 design pass: what was assessed, which direction was chosen and why, what changed, and what is still to do. The app is the Flutter project in `flutter_app/`.

## 1. Original design assessment

All screens were rendered at a real phone size (720×1604 px, 424×944 dp) with the real fonts before any change was made. The renderer is `flutter_app/test_audit/screens_audit_test.dart`.

**What already worked:**
- A coherent dark design with glass surfaces, a floating pill navigation and a mini player.
- An artwork-driven "atmosphere": the playing song's colours tint the app.
- A compact type scale.
- An Orb player and editorial cards.

**What was weak:**

| Problem | Where |
|---|---|
| Every screen used the same flat glow at the top fading to black, so screens felt identical | All 20+ screens with the shared background |
| On a phone with no music yet, the onboarding orbit showed empty outlined squares | Onboarding (the first screen a new user sees) |
| Voice control was two thin circles around a mic, with no sense of "listening" | Voice |
| Empty states were a grey icon and text, and looked like an error | No lyrics, nothing playing, no songs, not found |
| Search before typing was one tile and a lot of empty space | Search |
| Page titles were plain single-weight words | Library, Playlists, Search, Settings |
| Primary buttons were flat, so nothing read as "the main action" | Every primary button |

## 2. References analysed

| Reference | Strongest ideas taken |
|---|---|
| "Find What Inspires You" search screens | Filter chips under the search bar; two-tone headline; glowing active nav item |
| "Space" social feed | Large rounded image cards; dark surfaces with one bold colour field |
| "The Batman" card | Full-bleed artwork card with a play pill; floating "continue" bar |
| "My story" screens | Story-style typography and dashed-path storytelling (kept for the yearly recap) |
| Looped onboarding | Big confident headline; lit primary button over a dark page; outline secondary button |
| AI orb screens (orange) | A radiant orb as the "listening" state; warm light blooms instead of flat fills |
| Wellness / meditation | Calm hierarchy and generous spacing |
| Headphones store (pink) | Soft light, rounded product framing (direction considered, see C) |
| Palettes: VIO, Pink Noise, Crimson Noir, Sky Blue, Red, Charcoal, Minimal Green, Orchid, Moon Road, Mustard & Deep Teal, Neon Navy, Whites, Yellows | Became the default (VIO) and 12 selectable skins |

## 3. Concepts and the direction chosen

| Concept | Idea | Decision |
|---|---|---|
| **A. Noir Cinema** | Graphite black, orange light blooms, full-bleed art, orange gradient buttons | Strong, but would discard the plum/mint identity chosen the day before |
| **B. Orchid Editorial** | VIO plum and mint identity, plus A's cinematic techniques: layered light blooms, two-tone editorial headlines, a radiant orb, lit primary buttons | **Chosen**: keeps the brand and uses the strongest idea from each reference |
| **C. Soft Studio** | Light blush and peach, airy whitespace | Rejected: LULAMA is dark-first for night listening, and every screen would need light-background versions |

## 4. Colour system

**Default skin: LULAMA Orchid** (from the VIO cup). Every skin passes WCAG 4.5:1 for text; this is checked by a test.

| Role | Colour | Use |
|---|---|---|
| Page | `#171317` near-black plum | Backgrounds |
| Glow (main light) | `#64165D` plum | Light bloom, headers, Now Playing |
| Glow 2 (far light) | Derived: glow's neighbouring hue, slightly brighter (magenta for Orchid) | Second light, orb highlights, tiles |
| Accent | `#A7E8D7` mint (the cup's lid) | Primary buttons, selected chips, active nav. Text on it is dark (13:1) |
| Surface | Page + 8 % white | Cards, rows, sheets |
| Text | White; secondary `#B8C0C0` | Secondary text keeps 4.5:1 on cards and under the lights |

**Rules:**
- One accent per screen: mint is for actions only.
- Glow colours are light, not paint: they are never used as text.
- Song artwork can tint the lights (Settings → Appearance → Colour from artwork). It does this at 30 % strength by default, so the skin stays in charge.

**Skins in Design Studio (from the reference palettes):** Pink Noise, Looped Orange, Crimson Noir, Red Silk, Sky Blue, Neon Navy, Minimal Green, Mustard & Deep Teal, Golden, Orchid Mist, Moon Road and Charcoal Pearl, plus the earlier ones.

**Adjustments for readability, all within each palette:**
- Pink Noise buttons use `#F25BAA` (pure `#E0218A` is just under 4.5:1 for button text).
- Neon Navy's glow is a brighter navy.
- LULAMA Midnight's header glow is `#D9561A` (its bright orange left grey text at 3.7:1).

## 5. Typography

- **Display:** Inter Tight. **Body:** Inter. Both are bundled variable fonts.
- **Compact type ramp:** the user asked for Samsung-Music-like sizes, so large headings grow slowly (`T.displaySize` and `T.bodySize` in `typography.dart`).
- **New: two-tone headlines (`DuoTitle`).** A bold first part and a light, quieter second part, e.g. "**Your** library" or "**Search** your music". Screen readers hear one heading.

## 6. Design system: components

| Component | File | What it is |
|---|---|---|
| `AtmosphereBackground` (rebuilt) | `core/widgets/atmosphere_background.dart` | Layered light: a main bloom from a chosen direction (`light:`), a faint far light in glow 2, and a settle into the page colour. Each screen picks its own light direction. |
| `SkinConfig.glow2` (new) | `core/skins/skin_config.dart` | The second light, derived from any skin |
| `DuoTitle` (new) | `core/widgets/editorial.dart` | Two-tone editorial headline |
| `RadiantOrb` / `BreathingOrb` (new) | `core/widgets/editorial.dart` | Glowing sphere in skin colours. It breathes while active and stays still when motion is reduced. |
| `EditorialHeading` (new) | `core/widgets/editorial.dart` | Section title with a quiet count |
| `LimePill` (upgraded) | `core/widgets/glass.dart` | Primary button with a top-lit sheen and a low glow in its own colour. The glow is off under Reduce effects. |
| `EmptyState` (rebuilt) | `core/widgets/common.dart` | Icon inside a radiant orb, bold title, friendly message, actions |
| Settings building blocks | `features/settings/settings_widgets.dart` | Card, row, toggle, choices, slider and note, all in skin colours |
| Search filter chips | `features/search/search_screen.dart` | All / Songs / Artists / Albums / Playlists / Genres |
| `ReduceEffects` | `core/widgets/reduce_effects.dart` | Turns off blur, glows and decorative motion. It turns on with Battery Saver if allowed. |

**Existing, kept:** glass surfaces, pill navigation with a springy active pill, `Pressable` (press scale and haptics), `Entrance` (first-time section fade-in), Motion Studio presets.

## 7. Screens

**Bespoke** = the screen itself was redesigned. **System** = it changed through the shared components above. **Unchanged** = not touched in this pass.

| Screen | Status | What changed |
|---|---|---|
| Onboarding | Bespoke | Empty orbit squares became lit tiles in the skin's two lights; lit primary button |
| Home | System | Light bloom from the top-left; lit buttons |
| Library | Bespoke + system | "**Your** library" headline; light from the top-right |
| Search | Bespoke | "**Search** your music"; filter chips; browse grid (Liked songs, Recently added, genres, Albums, Artists, Hi-Res) in skin-derived colours |
| Playlists | Bespoke + system | "**Your** playlists"; light from the top centre |
| Settings (hub + 7 pages) | Bespoke (earlier pass) + system | Home-style hub; "**Settings** make it yours"; categories with live values |
| Voice | Bespoke | Breathing radiant orb with the mic at its heart; light centred behind it |
| Lyrics | System | Light from the left behind the disc; new empty state with orb |
| Sleep timer, Equaliser | System | Light centred behind their dials; lit buttons |
| Now Playing (Orb, Vinyl, Cinematic, Capsule) | System | Lit buttons. The Orb player already matched the direction |
| Discover, Permissions, Motion Studio | System | Own light directions; lit buttons; empty states |
| Album, Artist, Playlist detail, Collections, Booklet | System | Lit buttons; empty and not-found states |
| Design Studio, Identity Studio | System | Lit buttons and new skins |
| Lock Mode, Landscape player, Album complete, Queue | Unchanged | Not redesigned in this pass |

## 8. Motion

- **New:** the breathing orb on Voice, which swells and brightens while listening, and the lit-button glow.
- **Kept:** springy navigation pill, splash animation, first-time entrances, sheet and page transitions, the Orb player's breathing.
- **All motion respects** Android "Remove animations", Motion Studio "Reduced", and Reduce effects / Battery Saver.

## 9. UX improvements in this pass (and the passes it builds on)

- Search finds anything with typos, missing spaces and abbreviations, offers "Did you mean", and now has type filters.
- Settings is a short hub instead of one long list.
- Empty states explain what to do next instead of looking broken.
- Fixes found while reviewing:
  - TalkBack buttons had no tap action.
  - Tap ripples were invisible in sheets and lists.
  - Midnight's glow failed contrast.

## 10. Files

**Created:**
- `lib/core/widgets/editorial.dart`
- `docs/UI_UX_TRANSFORMATION.md`

**Modified:**
- Core: `lib/core/skins/skin_config.dart`, `lib/core/widgets/atmosphere_background.dart`, `lib/core/widgets/glass.dart`, `lib/core/widgets/common.dart`
- Features: `lib/features/voice/voice_screen.dart`, `lib/features/onboarding/splash_onboarding.dart`, `lib/features/search/search_screen.dart`, `lib/features/library/library_screen.dart`, `lib/features/playlists/playlists_screen.dart`, `lib/features/settings/settings_screen.dart`, plus the light direction on the Sleep, Equaliser, Lyrics, Permissions, Settings pages, Motion Studio and Discover screens
- Tests and audit: `test/design_settings_test.dart`, `test_audit/screens_audit_test.dart`

**Removed:** none.

## 11. Testing

- `flutter analyze`: no issues.
- `flutter test`: all tests pass, including:
  - contrast for every skin on the page, cards, header light, the overlap of both lights, and buttons;
  - all 7 Settings pages opening at 320 dp and 424 dp without overflow;
  - TalkBack labels and tap actions;
  - search typing, filters and "Did you mean".
- Rendered 29 of 30 screens before and after, and compared them on contact sheets. Lock Mode can't render on a PC: it needs the phone's keep-awake plugin.
- **Not yet checked on a phone:**
  - the new lights with real album art;
  - the orb animation's smoothness on the device;
  - Album and Queue, which need the real music database and only render on the phone.

## 12. Remaining limitations and next steps

- **Not redesigned yet:** Lock Mode, the landscape player, the album-complete screen and Queue still use the previous look (with the new shared components).
- **Album, Artist and Playlist detail** use centred small headers. A cinematic full-bleed artwork hero (the "Batman card" idea) is the next most valuable change.
- **Memory Lane's yearly recap** should use the story-screen style from the references when it is built.
- **There is no light theme.** The app is dark-first by design (concept C rejected).
- **The new lights should be checked on a low-end phone.** They are plain gradients (no blur), and Reduce effects removes the glows.
