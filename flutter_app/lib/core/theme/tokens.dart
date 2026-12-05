import 'package:material_ui/material_ui.dart';

import 'motion.dart';

/// LULAMA design tokens. Screens take colours from the current skin
/// (SkinConfig); these are the fixed building blocks.
abstract final class LulamaTokens {
  static const Color midnight = Color(0xFF030407);
  static const Color cobalt = Color(0xFF1558C9);
  static const Color lime = Color(0xFFD4FF24);
  static const Color white = Color(0xFFFFFFFF);
  // Secondary text: at least 4.5:1 on black and on LULAMA Teal's raised cards.
  static const Color text2 = Color(0xFFB8C0C0);
  static const Color text3 = Color(0x9EFFFFFF); // 62 % (never below 0.6 on midnight)
  static const Color glassFill = Color(0x1FFFFFFF); // 12 %
  static const Color glassFillStrong = Color(0x29FFFFFF);
  static const Color glassStroke = Color(0x59FFFFFF); // 35 %
  static const Color hairline = Color(0x29FFFFFF); // ≈ #292929 on black
  static const Color surface = Color(0xFF1C1C1C);
  static const Color salmon = Color(0xFFFF8A7A);

  // ── LULAMA Orchid (the default identity): the VIO cup ──
  /// Near-black with a plum cast: the page.
  static const Color orchidInk = Color(0xFF171317);

  /// Plum: glows and gradients.
  static const Color plum = Color(0xFF64165D);

  /// Mint (the cup's lid): buttons and highlights.
  static const Color mint = Color(0xFFA7E8D7);

  // ── LULAMA Teal: charcoal, teal, white ──
  static const Color charcoal = Color(0xFF313838);
  static const Color teal = Color(0xFF1CBECB);

  /// 35 % teal in charcoal: glows behind text stay readable.
  static const Color deepTeal = Color(0xFF2A676B);

  // ── LULAMA Midnight ──
  static const Color night = Color(0xFF080808);
  static const Color night2 = Color(0xFF111111);
  static const Color card = Color(0xFF1C1C1C);
  static const Color flame = Color(0xFFFF6B24);
  static const Color amber = Color(0xFFFF8A3D);

  // ── LULAMA Ink palette ──
  /// Near-black with a blue cast: the page.
  static const Color ink = Color(0xFF0A0C12);

  /// Deep cobalt: glows, gradients, the atmosphere at rest.
  static const Color deepCobalt = Color(0xFF023661);

  /// Plum-grey: raised surfaces, chips, light panels on ink.
  static const Color plumGrey = Color(0xFF3F3A42);

  /// Slate: quiet text and icons on light surfaces, dividers.
  static const Color slate = Color(0xFF76828E);

  /// Burnt orange: the one hot accent. Used sparingly.
  static const Color ember = Color(0xFFDB5227);

  /// Light "paper" panel for editorial cards (reads like the white panels
  /// in a magazine layout, warmed slightly so it sits with the orange).
  static const Color paper = Color(0xFFF2EFEC);

  static const double pagePad = 22;
  static const double radiusPill = 999;
  static const double radiusCard = 26;
  static const double radiusSheet = 34;

  // Timing follows Motion Studio (see motion.dart).
  static Duration get press => Motion.fast;
  static Duration get ui => Motion.standard;
  static Duration get atmosphere => Motion.background;
  static Curve get ease => Motion.smooth;

  static const String fallbackArt = 'assets/brand/default_artwork.jpg';
}
