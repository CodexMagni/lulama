import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';

import 'aura.dart';

/// LULAMA's icons: one SF-Symbols-style family (the bundled, offline
/// CupertinoIcons font), with a regular glyph for resting states and a
/// filled twin for active ones. One place maps names → glyphs; screens only
/// ever say `LI.something`.
abstract final class LI {
  // ── Transport: always solid, like the reference players ──────────────────
  static const IconData play = CupertinoIcons.play_fill;
  static const IconData pause = CupertinoIcons.pause_fill;
  static const IconData stop = CupertinoIcons.stop_fill;
  static const IconData next = CupertinoIcons.forward_end_fill;
  static const IconData prev = CupertinoIcons.backward_end_fill;
  static const IconData ffwd = CupertinoIcons.forward_fill;
  static const IconData rewind = CupertinoIcons.backward_fill;
  static const IconData skipTo = CupertinoIcons.forward_end;

  // ── Modes ────────────────────────────────────────────────────────────────
  static const IconData shuffle = CupertinoIcons.shuffle;
  static const IconData repeat = CupertinoIcons.repeat;
  static const IconData repeat1 = CupertinoIcons.repeat_1;
  static const IconData radio = CupertinoIcons.dot_radiowaves_left_right;

  // ── Tabs (regular / filled) ──────────────────────────────────────────────
  static const IconData home = CupertinoIcons.house;
  static const IconData homeFill = CupertinoIcons.house_fill;
  static const IconData library = CupertinoIcons.music_albums;
  static const IconData libraryFill = CupertinoIcons.music_albums_fill;
  static const IconData playlists = CupertinoIcons.music_note_list;
  static const IconData playlistsFill = CupertinoIcons.music_note_list;
  static const IconData search = CupertinoIcons.search;
  static const IconData searchBold = CupertinoIcons.search;
  static const IconData settings = CupertinoIcons.gear_alt;
  static const IconData settingsFill = CupertinoIcons.gear_alt_fill;

  // ── Favourites ───────────────────────────────────────────────────────────
  static const IconData heart = CupertinoIcons.heart;
  static const IconData heartFill = CupertinoIcons.heart_fill;
  static const IconData star = CupertinoIcons.star;
  static const IconData starFill = CupertinoIcons.star_fill;

  // ── Navigation & chrome ──────────────────────────────────────────────────
  static const IconData menu = CupertinoIcons.line_horizontal_3;
  static const IconData down = CupertinoIcons.chevron_down;
  static const IconData up = CupertinoIcons.chevron_up;
  static const IconData back = CupertinoIcons.chevron_left;
  static const IconData forward = CupertinoIcons.chevron_right;
  static const IconData close = CupertinoIcons.xmark;
  static const IconData more = CupertinoIcons.ellipsis;
  static const IconData share = CupertinoIcons.square_arrow_up;
  static const IconData shareIos = CupertinoIcons.square_arrow_up;
  static const IconData info = CupertinoIcons.info;
  static const IconData infoFill = CupertinoIcons.info_circle_fill;
  static const IconData plus = CupertinoIcons.plus;
  static const IconData check = CupertinoIcons.checkmark_alt;

  // ── Now Playing utility trio ─────────────────────────────────────────────
  static const IconData lyrics = CupertinoIcons.quote_bubble;
  static const IconData lyricsFill = CupertinoIcons.quote_bubble_fill;
  static const IconData audioOutput = CupertinoIcons.dot_radiowaves_left_right;
  static const IconData queue = CupertinoIcons.list_bullet;
  static const IconData queueFill = CupertinoIcons.list_bullet_indent;
  static const IconData eq = CupertinoIcons.slider_horizontal_3;
  static const IconData volumeLow = CupertinoIcons.speaker_1_fill;
  static const IconData volume = CupertinoIcons.speaker_3_fill;
  static const IconData mute = CupertinoIcons.speaker_slash_fill;
  static const IconData waveform = CupertinoIcons.waveform;

  // ── Everything else ──────────────────────────────────────────────────────
  static const IconData booklet = CupertinoIcons.book;
  static const IconData music = CupertinoIcons.music_note_2;
  static const IconData mic = CupertinoIcons.mic;
  static const IconData micFill = CupertinoIcons.mic_fill;
  static const IconData bell = CupertinoIcons.bell;
  static const IconData battery = CupertinoIcons.battery_charging;
  static const IconData shield = CupertinoIcons.checkmark_shield;
  static const IconData mail = CupertinoIcons.envelope;
  static const IconData phone = CupertinoIcons.device_phone_portrait;
  static const IconData moon = CupertinoIcons.moon;
  static const IconData moonFill = CupertinoIcons.moon_fill;
  static const IconData lock = CupertinoIcons.lock;
  static const IconData lockFill = CupertinoIcons.lock_fill;
  static const IconData trash = CupertinoIcons.trash;
  static const IconData sort = CupertinoIcons.arrow_up_arrow_down;
  static const IconData clock = CupertinoIcons.clock;
  static const IconData chart = CupertinoIcons.chart_bar;
  static const IconData drag = CupertinoIcons.line_horizontal_3;
  static const IconData edit = CupertinoIcons.pencil;
  static const IconData disc = CupertinoIcons.smallcircle_circle;
  static const IconData user = CupertinoIcons.person;
  static const IconData folder = CupertinoIcons.folder;
  static const IconData folderFill = CupertinoIcons.folder_fill;
  static const IconData image = CupertinoIcons.photo;
  static const IconData refresh = CupertinoIcons.arrow_clockwise;
  static const IconData download = CupertinoIcons.arrow_down_to_line;
  static const IconData upload = CupertinoIcons.arrow_up_to_line;
  static const IconData pin = CupertinoIcons.pin;
  static const IconData listPlus = CupertinoIcons.text_badge_plus;
  static const IconData listEnd = CupertinoIcons.text_append;
  static const IconData arrowUp = CupertinoIcons.arrow_up;
  static const IconData arrowDown = CupertinoIcons.arrow_down;
  static const IconData sparkles = CupertinoIcons.sparkles;
  static const IconData palette = CupertinoIcons.paintbrush;
  static const IconData paletteFill = CupertinoIcons.paintbrush_fill;
  static const IconData sun = CupertinoIcons.sun_max;
  static const IconData zap = CupertinoIcons.bolt;
  static const IconData history = CupertinoIcons.clock;
  static const IconData calendar = CupertinoIcons.calendar;
  static const IconData folderTree = CupertinoIcons.folder_badge_plus;
  static const IconData eyeOff = CupertinoIcons.eye_slash;
}

/// An icon that swaps between its regular and filled glyph with a small
/// spring pop (instant when motion is reduced).
class PremiumIcon extends StatelessWidget {
  const PremiumIcon({super.key, required this.icon, required this.activeIcon, required this.active, this.size = AuraIcon.large, this.color});
  final IconData icon;
  final IconData activeIcon;
  final bool active;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: AuraMotion.of(context, AuraMotion.fast),
        switchInCurve: AuraMotion.spring,
        transitionBuilder: (c, a) => ScaleTransition(scale: Tween(begin: 0.8, end: 1.0).animate(a), child: FadeTransition(opacity: a, child: c)),
        child: Icon(active ? activeIcon : icon, key: ValueKey(active), size: size, color: color),
      );
}
