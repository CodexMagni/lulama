# AURA: LULAMA's design system

AURA is the one look every LULAMA screen uses. Out of the box it wears
**Violet + Peach**: a deep aubergine base, a violet glow, a Peach Fuzz accent and
cream buttons. With **Settings → Appearance → Colour from artwork** on, the colours
come from the artwork of the song that's playing instead. Type, spacing, corners
and motion come from a small set of tokens, so no screen picks its own values.

- Tokens: [`lib/core/theme/aura.dart`](../flutter_app/lib/core/theme/aura.dart)
- Colour from the artwork: [`lib/core/atmosphere/aura_controller.dart`](../flutter_app/lib/core/atmosphere/aura_controller.dart)
- Components: [`lib/core/widgets/aura_components.dart`](../flutter_app/lib/core/widgets/aura_components.dart),
  [`common.dart`](../flutter_app/lib/core/widgets/common.dart) (older names that now draw AURA),
  [`like_button.dart`](../flutter_app/lib/core/widgets/like_button.dart)
- To see all of it on a phone, open **About** and tap the version line 7 times. That opens the
  **Design gallery** ([`design_gallery_screen.dart`](../flutter_app/lib/features/design_gallery/design_gallery_screen.dart)).

## Colour

### Violet + Peach (the default)

`AuraColors.violetPeach()`, after PANTONE 17-3938 Violet and 15-1547 Peach Fuzz
("bold. soft. you."):

| Token | Value | Use |
|---|---|---|
| `background` | `#120A19` deep aubergine | page |
| `card`, `raised` | violet-tinted lifts of the base | cards, sheets |
| `text` | `#FFF8F4` cream | main text |
| `text2` | lavender mist `#E5D9F2` at 80 % | secondary text, at least 4.5:1 everywhere |
| `accent` | `#FFBE98` Peach Fuzz | the playing song, progress, links, the italic words |
| `primary` / `onPrimary` | `#FFF8F4` cream / `#140B1C` plum ink | main buttons, the selected pill, the open tab in the dock |
| `tint` | `#7E649E` Pantone Violet, darkened for text | the glow behind headers |
| `warm` | `#FFBE98` | the second, warm light in backgrounds; the switch track runs violet → peach |

### Colour from artwork

`AuraColors.resolve(base:, artwork:)` turns one artwork colour into the whole palette.
Here `primary` is the accent and there is no `warm` light, so it looks as before:

| Token | What it's for | Rule |
|---|---|---|
| `background` | page | dark `#121114`, light `#F6F4F2` |
| `card`, `raised` | the 3 surfaces: page, card, sheet/dialog | slightly lifted from the background, with a hint of the artwork colour |
| `text` | main text | at least 4.5:1 on every surface |
| `text2` | secondary text | at least 4.5:1 on every surface **and** on the header glow |
| `text3` | decoration only (dots, dividers) | never used for words |
| `hairline` | borders | |
| `accent` | buttons, selected state, progress | the artwork colour, adjusted until it is at least 4.5:1 on the background |
| `onAccent` | text and icons on the accent | at least 4.5:1 on the accent |
| `tint` | the soft glow behind headers | darkened until `text2` stays at least 4.6:1 on it |
| `danger` | delete and remove | |

Artwork with no real colour (greys) uses the brand plum `#64165D`.

**Changing songs** fades every colour over 600 ms (`AuraScope`). With reduce motion on, colours change at once.

**While a song plays**, the orb's light drifts slowly in hue, up to ±10°
([`color_drift.dart`](../flutter_app/lib/core/atmosphere/color_drift.dart)):
- It moves one small step every 6 seconds, not every frame, to save battery.
- Only the hue moves, so contrast doesn't change.
- It stops when paused or with reduce motion.

**Light base:** the light colours exist and are tested. The app still ships dark only: some
screens draw text and icons over artwork in white, and these need a review before a light
setting can be offered.

## Type

Two fonts: Inter for reading and Inter Tight for display, plus an **editorial accent**:
one or two words of a headline in the phone's own serif, in italics and Peach Fuzz
(`EditorialText`, `AuraType.editorial`). Examples: "Hi, *Sam*", "Up *next*", "Your *way.*".
It's built into Android, so nothing is downloaded. Five sizes:

| Token | Size / weight | Use |
|---|---|---|
| `AuraType.display` | Inter Tight 28 / 700 | screen titles |
| `AuraType.title` | 20 / 600 | sheet titles, big numbers |
| `AuraType.heading` | 16 / 600 | section headers, card titles |
| `AuraType.body` | Inter 15 | song titles, rows, buttons |
| `AuraType.caption` | 12.5 | artist lines, times, labels |

`AuraType.tabular` gives numbers that line up (times, counts). The older `T.body(n)` and
`T.display(n)` helpers round to the nearest of these sizes, so older code follows the scale too.

## Spacing, corners, icons

- **Spacing** (`AuraSpace`): 4 · 8 · 12 · 16 · 24 · 32 · 48 (`xxs` … `xxl`). Page margins are `AuraSpace.page` (24).
- **Corners** (`AuraRadius`): `small` 8 (artwork in rows) · `medium` 16 (cards) · `large` 28 (big cards, sheets) · `full` (pills, round buttons).
- **Icons** (`AuraIcon`): lucide icons at `small` 20 or `large` 24. Every tap target is at least `target` 48 dp.

## Motion

| Token | Time | Use |
|---|---|---|
| `AuraMotion.fast` | 150 ms | presses, small state changes |
| `AuraMotion.normal` | 250 ms | toggles, chips, page dots |
| `AuraMotion.slow` | 450 ms | bigger moves, scroll-to, the like pop |
| colour | 600 ms | colour fade between songs |

- **Curves:** `AuraMotion.standard` is ease-out cubic. `AuraMotion.spring` is a small overshoot for things that arrive.
- **Reduce motion:** `AuraMotion.of(context, d)` returns zero when the phone's "remove animations" setting or
  LULAMA's own reduce-effects setting is on. `AuraMotion.reduced(context)` tells a widget to skip
  decorative motion: the colour drift, the visualiser, the like burst.

## Components

| Component | What it is |
|---|---|
| `AuraSongRow` | The one song row used on every list. 64 dp tall, 48 dp artwork, title and artist, then time and a ⋯ menu. Options: `playing` (accent title), `dimmed` (already played), `leading` (track number), `trailing` (drag handle). |
| `AuraAlbumCard` | Square cover, title and a quiet line under it. `heightFor(width, textScale)` sizes shelves for large text. |
| `AuraArtistCircle` | Round portrait with the name below. |
| `AuraSectionHeader` | Heading, optional subtitle, optional action on the right. |
| `AuraIconButton` | Icon in a 48 dp target. Variants: `small`, `filled`, `selected`. |
| `AuraButton.primary` / `.secondary` | Pill buttons, with optional icon and `expand`. Primary is cream with plum text and a soft peach halo. |
| `AuraChip` | A choice chip (filters, periods). Selected is cream. |
| `EditorialText` | A headline with one serif-italic word. Read out as plain text. |
| `HotspotRing` / `HotspotNode` | Round glass buttons floating around the Now Playing orb (Equaliser, Sleep timer, Lock Mode, Lyrics). They hide when the orb is under 150 dp. |
| `HomeSearchBar`, `HomeFilterPills`, `ProfileOrb` | Home's search bar (with Voice and Equaliser), the Recent / Unplayed / Top pills, and the round profile button. |
| Dock | The default navigation: a floating capsule of round icons; the open tab is a lit cream orb. |
| `AuraCard` | Card surface. |
| `showAuraSheet` | Bottom sheet on the `raised` surface. |
| `showAuraToast` | Short message with an optional action (e.g. **Undo**). |
| `AuraEmptyState`, `AuraErrorState`, `AuraSkeleton` | Nothing yet, something went wrong (with Try again), loading. |
| `AuraLikeButton` | Pops with a spring and a six-dot burst on like, with a firmer haptic. A light tap on unlike. Spoken as a toggle. |
| Mini-player | `MiniPlayer` in [`app_shell.dart`](../flutter_app/lib/features/shell/app_shell.dart). |

## Layout rules

- **Thumb reach:** main actions sit low on the screen (Up Next actions, the player controls,
  **Start timer**). Headers hold back and close.
- **Targets:** at least 48 dp. The transport row and the lock-screen controls shrink the play button first
  (not below 64 dp), then scale the row slightly, keeping about 48 dp.
- **Screen readers:** every component is one node with a spoken label and a tap action. A song
  row's ⋯ button stays a separate node. Charts are read out as text (e.g. "7 am 90 min, …").
- **Large text:** shelves size themselves by the text scale. Pills that share a row shrink their words
  rather than cutting them off.
- **Small phones (320 × 568 dp), landscape and tablets:** every screen is rendered at these sizes
  with no overflow (see *How it's checked*). Pages that can't fit scroll; the Now Playing orb shrinks to fit.

## Do and don't

- Use `Aura.of(context).text2`, not a fixed grey. Use `AuraSpace.md`, not `16`. Use `AuraMotion.normal`, not `Duration(milliseconds: 250)`.
- Put text on the accent in `onAccent`.
- Don't use `text3` for words.
- A dark scrim over a photo is fine as a fixed colour, because it keeps white text readable whatever the artwork.

## How it's checked

| Test | What it checks |
|---|---|
| `test/aura_test.dart` | Contrast for accent, text and text2 on many artwork colours (bright, dark, grey); token values; type-scale rounding; the 600 ms fade. |
| `test/aura_guard_test.dart` | Fails if a screen uses the old fixed grey, hairline or danger colours, or a loose animation duration under 600 ms. |
| `test/aura_components_test.dart` | Each component is a labelled button that TalkBack can activate, with a 48 dp target. The album card and artist circle fit at 1.3× text. |
| `test/design_gallery_test.dart` | Seven taps open the gallery; it renders on a small phone and a tablet; live contrast ratios. |
| `test/violet_peach_test.dart` | Violet + Peach values and contrast, the Colour from artwork setting, cream buttons and chips. |
| `test/violet_peach_screens_test.dart` | Serif accent and its screen-reader label, Home pills, search bar buttons (each reachable by TalkBack), profile orb, hotspots on screen and off the artwork at 320 and 412 dp. |
| `test/small_screens_test.dart` | Sleep timer and transport controls at 320 × 568 and in landscape. These tests failed before the layout fixes. |
| `test_audit/screens_audit_test.dart` | Renders every screen to `build/audit/*.png` for a visual check. `AUDIT_SIZE=small`, `landscape` or `tablet` render other sizes. |
