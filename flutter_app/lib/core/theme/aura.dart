import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// AURA: LULAMA's one design system. Out of the box it wears Violet + Peach
/// ([AuraColors.violetPeach]); with "Colour from artwork" on, the playing
/// song's artwork gives the accent instead.
///
/// Every screen takes colour, type, spacing, radius, motion and icon sizes
/// from here, and nowhere else. See docs/DESIGN_SYSTEM.md.

// ── Spacing ────────────────────────────────────────────────────────────────

/// The only spacing values: 4, 8, 12, 16, 24, 32, 48.
abstract final class AuraSpace {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;
  static const all = [xxs, xs, sm, md, lg, xl, xxl];

  /// Left and right edge of every screen.
  static const double page = lg;
}

// ── Corner radius ──────────────────────────────────────────────────────────

abstract final class AuraRadius {
  static const double small = 8;
  static const double medium = 16;
  static const double large = 28;
  static const double full = 999;
  static const all = [small, medium, large, full];
}

// ── Icons ──────────────────────────────────────────────────────────────────

/// One icon set (SF-style CupertinoIcons, bundled), two sizes.
abstract final class AuraIcon {
  static const double small = 20;
  static const double large = 24;

  /// Smallest touch target around any tappable thing.
  static const double target = 48;
}

// ── Motion ─────────────────────────────────────────────────────────────────

abstract final class AuraMotion {
  static const fast = Duration(milliseconds: 150);
  static const normal = Duration(milliseconds: 250);
  static const slow = Duration(milliseconds: 450);

  /// Accent colour change between songs.
  static const colour = Duration(milliseconds: 600);

  /// The standard curve for everything.
  static const Curve standard = Curves.easeOutCubic;

  /// The playful one: a small overshoot (likes, squishy buttons).
  static const Curve spring = Curves.easeOutBack;

  /// [d], or zero when the phone's "Remove animations" or LULAMA's
  /// Reduce effects / reduce motion is on.
  static Duration of(BuildContext context, Duration d) => reduced(context) ? Duration.zero : d;

  static bool reduced(BuildContext context) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return true;
    return Aura.maybeOf(context)?.reduceMotion ?? false;
  }
}

// ── Colour ─────────────────────────────────────────────────────────────────

enum AuraBase { dark, light }

/// LULAMA's fixed colour sets. [ambientGlass] is the signature look: the
/// artwork melting into a frosted, colour-matched wash with white type and
/// liquid-glass chrome. [crispLight] is its daytime twin on a white canvas.
enum AuraPalette {
  ambientGlass('Ambient Glass'),
  crispLight('Crisp Light'),
  monochrome('Monochrome'),
  midnight('Midnight'),
  graphite('Graphite'),
  ocean('Ocean'),
  sunset('Sunset'),
  forest('Forest'),
  videoViolet('Video Violet'),
  violetPeach('Violet + Peach'),
  monteAmber('Monte Amber'),
  meshSky('Mesh Sky'),
  orchid('Orchid Aura');

  const AuraPalette(this.label);
  final String label;

  static AuraPalette byName(Object? name) =>
      values.firstWhere((p) => p.name == name, orElse: () => ambientGlass);

  /// The two looks whose canvas follows the artwork as an ambient wash.
  bool get ambient => this == ambientGlass || this == crispLight;

  AuraBase get base => this == crispLight ? AuraBase.light : AuraBase.dark;
}

/// Text and surface colours for one base, plus the accent and a faint
/// artwork tint. Built by [AuraColors.resolve]; animate with [lerp].
@immutable
class AuraColors {
  const AuraColors({
    required this.base,
    required this.background,
    required this.card,
    required this.raised,
    required this.text,
    required this.text2,
    required this.text3,
    required this.hairline,
    required this.accent,
    required this.onAccent,
    required this.tint,
    required this.danger,
    Color? primary,
    Color? onPrimary,
    this.warm,
    this.editorial = true,
  })  : primary = primary ?? accent,
        onPrimary = onPrimary ?? onAccent;

  final AuraBase base;

  /// Headlines may set one word in the serif italic accent. Off for the
  /// Ambient Glass and Crisp Light looks (clean bold type, no italics).
  final bool editorial;

  /// Level 1: the page.
  final Color background;

  /// Level 2: cards and rows (frosted, faintly tinted by the artwork).
  final Color card;

  /// Level 3: sheets, menus, dialogs.
  final Color raised;

  /// Primary, secondary and quiet text. text and text2 pass WCAG AA (4.5:1)
  /// on all three surfaces; text3 is for decoration only, never for words.
  final Color text;
  final Color text2;
  final Color text3;
  final Color hairline;

  /// From the artwork, adjusted to 4.5:1 on [background] (and on [card]).
  final Color accent;

  /// Text and icons on [accent].
  final Color onAccent;

  /// The artwork's colour, softened: glows and gradients behind content.
  final Color tint;
  final Color danger;

  /// Main buttons, the selected chip and the play button. The accent when
  /// colours follow the artwork; cream in Violet + Peach.
  final Color primary;
  final Color onPrimary;

  /// The second, warm light in backgrounds (Peach Fuzz in Violet + Peach).
  /// Null: worked out from [tint].
  final Color? warm;

  bool get isDark => base == AuraBase.dark;

  /// Near-black (never pure black) and a soft off-white.
  static const darkBackground = Color(0xFF121114);
  static const lightBackground = Color(0xFFF6F4F2);

  /// LULAMA's own colour when nothing is playing or the art is greyscale.
  static const brandSeed = Color(0xFF64165D);

  // Violet + Peach (PANTONE 17-3938 Violet, 15-1547 Peach Fuzz).
  static const plumBase = Color(0xFF120A19);
  static const violet = Color(0xFF7E649E);
  static const peach = Color(0xFFFFBE98);
  static const cream = Color(0xFFFFF8F4);
  static const plumInk = Color(0xFF140B1C);
  static const lavender = Color(0xFFE5D9F2);

  /// LULAMA's own look: deep aubergine, a violet glow, a Peach Fuzz accent
  /// and cream for the main buttons. The same on every song.
  static AuraColors violetPeach() {
    const background = plumBase;
    final card = Color.alphaBlend(violet.withValues(alpha: 0.16), Color.alphaBlend(cream.withValues(alpha: 0.04), background));
    final raised = Color.alphaBlend(violet.withValues(alpha: 0.18), const Color(0xFF1C1124));
    final text2 = Color.alphaBlend(lavender.withValues(alpha: 0.8), background);
    return AuraColors(
      base: AuraBase.dark,
      background: background,
      card: card,
      raised: raised,
      text: cream,
      text2: text2,
      text3: cream.withValues(alpha: 0.38),
      hairline: const Color(0xFFFFE5D6).withValues(alpha: 0.16),
      accent: peach,
      onAccent: plumInk,
      tint: _quietTint(violet, background, text2),
      danger: const Color(0xFFFF8A7A),
      primary: cream,
      onPrimary: plumInk,
      warm: peach,
    );
  }

  // Video Violet: royal violet light on violet-black, lavender and rose.
  static const violetNight = Color(0xFF0D0819);
  static const royalViolet = Color(0xFF6D28D9);
  static const softLavender = Color(0xFFA78BFA);
  static const rose = Color(0xFFF472B6);

  /// A fixed look: [background], a [glow] behind content, an [accent], the
  /// [primary] colour of main buttons and a [warm] second light.
  static AuraColors _fixed({
    required Color background,
    required Color glow,
    required Color accent,
    required Color onAccent,
    required Color primary,
    required Color onPrimary,
    required Color warm,
    required Color text,
    required Color text2Ink,
    Color raisedBase = const Color(0xFF1C1A22),
  }) {
    final card = Color.alphaBlend(glow.withValues(alpha: 0.16), Color.alphaBlend(text.withValues(alpha: 0.04), background));
    final raised = Color.alphaBlend(glow.withValues(alpha: 0.18), raisedBase);
    final text2 = Color.alphaBlend(text2Ink.withValues(alpha: 0.8), background);
    return AuraColors(
      base: AuraBase.dark,
      background: background,
      card: card,
      raised: raised,
      text: text,
      text2: text2,
      text3: text.withValues(alpha: 0.38),
      hairline: text.withValues(alpha: 0.16),
      accent: accent,
      onAccent: onAccent,
      tint: _quietTint(glow, background, text2),
      danger: const Color(0xFFFF8A7A),
      primary: primary,
      onPrimary: onPrimary,
      warm: warm,
    );
  }

  /// The signature red of the reference design (Search orb, badges).
  static const signatureRed = Color(0xFFFA243C);

  /// Neutral deep charcoal behind the ambient artwork wash.
  static const ambientCharcoal = Color(0xFF1A1A1E);
  static const ambientInk = Color(0xFF141416);

  /// Ambient Glass: white type over a frosted, colour-matched wash of the
  /// artwork; a solid white hero button with a dark glyph; red for the
  /// Search orb. [seed] (the artwork's colour) tints the canvas when
  /// "Colour from artwork" is on.
  static AuraColors ambientGlass({Color? seed}) {
    final background = seed == null ? ambientCharcoal : _ambientCanvas(seed);
    final card = Color.alphaBlend(Colors.white.withValues(alpha: 0.10), background);
    final raised = Color.alphaBlend(Colors.white.withValues(alpha: 0.07), Color.lerp(background, Colors.black, 0.25)!);
    final text2 = Color.alphaBlend(Colors.white.withValues(alpha: 0.72), background);
    final accent = readableOn(readableOn(const Color(0xFFFF3B53), background), card);
    return AuraColors(
      base: AuraBase.dark,
      background: background,
      card: card,
      raised: raised,
      text: Colors.white,
      text2: readableOn(readableOn(text2, card), raised),
      text3: Colors.white.withValues(alpha: 0.42),
      hairline: Colors.white.withValues(alpha: 0.16),
      accent: accent,
      onAccent: contrast(accent, Colors.white) >= contrast(accent, ambientInk) ? Colors.white : ambientInk,
      tint: _quietTint(seed == null ? const Color(0xFF3C3C46) : _soft(seed, true), background, text2),
      danger: const Color(0xFFFF8A7A),
      primary: Colors.white,
      onPrimary: ambientInk,
      warm: signatureRed,
      editorial: false,
    );
  }

  /// The artwork colour as a calm page: desaturated and deep, so white text
  /// always reads (the sage / olive haze under the reference players).
  static Color _ambientCanvas(Color seed) {
    final h = HSLColor.fromColor(seed);
    return h.withSaturation(math.min(h.saturation, 0.32)).withLightness(0.13).toColor();
  }

  /// Crisp Light: the hero melts onto a pure white editorial canvas; dark
  /// type, light grey cards and a red hero button.
  static AuraColors crispLight({Color? seed}) {
    const background = Colors.white;
    const card = Color(0xFFF5F5F7);
    const text2 = Color(0xFF5F5F66);
    final accent = readableOn(readableOn(signatureRed, background), card);
    final primary = readableOn(signatureRed, Colors.white);
    return AuraColors(
      base: AuraBase.light,
      background: background,
      card: card,
      raised: Colors.white,
      text: const Color(0xFF111113),
      text2: text2,
      text3: Colors.black.withValues(alpha: 0.38),
      hairline: Colors.black.withValues(alpha: 0.08),
      accent: accent,
      onAccent: Colors.white,
      tint: _quietTint(seed == null ? const Color(0xFFE4E4EA) : _soft(seed, false), background, text2),
      danger: const Color(0xFFB3261E),
      primary: primary,
      onPrimary: Colors.white,
      warm: signatureRed,
      editorial: false,
    );
  }

  // ── Liquid glass surfaces (both bases) ────────────────────────────────────

  /// Frosted card fill (featured cards, grouped settings).
  Color get glassFill => isDark ? Colors.white.withValues(alpha: 0.12) : Colors.white.withValues(alpha: 0.80);

  /// Floating chrome (mini player, dock, round top buttons): frosted and a
  /// touch darker so it reads over bright art.
  Color get chromeFill => isDark
      ? Color.alphaBlend(Colors.white.withValues(alpha: 0.16), const Color(0x52141418))
      : Colors.white.withValues(alpha: 0.78);

  /// The lit capsule behind the open tab.
  Color get activePill => isDark ? Colors.white.withValues(alpha: 0.20) : Colors.black.withValues(alpha: 0.06);

  /// Specular rim: bright edge (top-left) and soft edge (bottom-right).
  Color get rimBright => isDark ? Colors.white.withValues(alpha: 0.46) : Colors.white.withValues(alpha: 0.95);
  Color get rimSoft => isDark ? Colors.white.withValues(alpha: 0.12) : Colors.black.withValues(alpha: 0.08);

  /// Soft drop shadow under floating chrome.
  List<BoxShadow> get chromeShadow => isDark
      ? [BoxShadow(color: Colors.black.withValues(alpha: 0.28), blurRadius: 28, offset: const Offset(0, 12))]
      : [BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 24, offset: const Offset(0, 8))];

  /// Hero play button (big white circle on Ambient Glass, red on Crisp Light).
  Color get hero => primary;
  Color get onHero => onPrimary;

  // Monochrome: pure black, white and three greys.
  static const monoBlack = Color(0xFF080808);
  static const monoSurface = Color(0xFF111111);
  static const monoRaised = Color(0xFF1C1C1C);
  static const monoBorder = Color(0xFF292929);

  /// Secondary text. Lighter than the #777 in the brief, which reads at
  /// only 4.4:1 on black and 3.6:1 on raised cards; this passes AA on all.
  static const monoGrey = Color(0xFFA3A3A3);

  /// LULAMA's own look: luxury minimalism in black and white. The album
  /// art (in the blurred background) is the only colour.
  static AuraColors monochrome() => AuraColors(
        base: AuraBase.dark,
        background: monoBlack,
        card: monoSurface,
        raised: monoRaised,
        text: Colors.white,
        text2: monoGrey,
        text3: Colors.white.withValues(alpha: 0.38),
        hairline: monoBorder,
        accent: Colors.white,
        onAccent: monoBlack,
        tint: _quietTint(const Color(0xFF3A3A3A), monoBlack, monoGrey),
        danger: const Color(0xFFFF8A7A),
        primary: Colors.white,
        onPrimary: monoBlack,
        warm: const Color(0xFF6B6B6B),
      );

  /// These colours with [c] as the accent (the user's own HEX colour): made
  /// readable on the page and cards, and used for the glow behind content.
  AuraColors withAccent(Color c) {
    final a = readableOn(readableOn(c.withValues(alpha: 1), background), card);
    final on = contrast(a, Colors.white) >= contrast(a, const Color(0xFF111111)) ? Colors.white : const Color(0xFF111111);
    final primaryFollows = primary == accent;
    return AuraColors(
      base: base,
      background: background,
      card: card,
      raised: raised,
      text: text,
      text2: text2,
      text3: text3,
      hairline: hairline,
      accent: a,
      onAccent: on,
      tint: _quietTint(_soft(c, isDark), background, text2),
      danger: danger,
      primary: primaryFollows ? a : primary,
      onPrimary: primaryFollows ? on : onPrimary,
      warm: warm,
      editorial: editorial,
    );
  }

  /// The colours of one of LULAMA's fixed looks.
  static AuraColors palette(AuraPalette p) => switch (p) {
        AuraPalette.ambientGlass => ambientGlass(),
        AuraPalette.crispLight => crispLight(),
        AuraPalette.monochrome => monochrome(),
        AuraPalette.midnight => _fixed(
            background: const Color(0xFF070B14),
            glow: const Color(0xFF1E3A8A),
            accent: const Color(0xFF93C5FD),
            onAccent: const Color(0xFF07152B),
            primary: const Color(0xFFF1F5FF),
            onPrimary: const Color(0xFF070B14),
            warm: const Color(0xFFA5B4FC),
            text: const Color(0xFFF5F8FF),
            text2Ink: const Color(0xFFD3DCF0),
            raisedBase: const Color(0xFF111827),
          ),
        AuraPalette.graphite => _fixed(
            background: const Color(0xFF121214),
            glow: const Color(0xFF52525B),
            accent: const Color(0xFFD4D4D8),
            onAccent: const Color(0xFF121214),
            primary: const Color(0xFFFAFAFA),
            onPrimary: const Color(0xFF121214),
            warm: const Color(0xFFA1A1AA),
            text: const Color(0xFFFAFAFA),
            text2Ink: const Color(0xFFE4E4E7),
            raisedBase: const Color(0xFF1E1E21),
          ),
        AuraPalette.ocean => _fixed(
            background: const Color(0xFF041417),
            glow: const Color(0xFF0E7490),
            accent: const Color(0xFF5EEAD4),
            onAccent: const Color(0xFF04201C),
            primary: const Color(0xFFF0FDFA),
            onPrimary: const Color(0xFF041417),
            warm: const Color(0xFF7DD3FC),
            text: const Color(0xFFF0FDFA),
            text2Ink: const Color(0xFFCCEDEA),
            raisedBase: const Color(0xFF0B2227),
          ),
        AuraPalette.sunset => _fixed(
            background: const Color(0xFF140A0C),
            glow: const Color(0xFFE11D48),
            accent: const Color(0xFFFDBA74),
            onAccent: const Color(0xFF2A1205),
            primary: const Color(0xFFFFF7ED),
            onPrimary: const Color(0xFF140A0C),
            warm: const Color(0xFFF472B6),
            text: const Color(0xFFFFF7F3),
            text2Ink: const Color(0xFFF5DDD5),
            raisedBase: const Color(0xFF22141A),
          ),
        AuraPalette.forest => _fixed(
            background: const Color(0xFF08120C),
            glow: const Color(0xFF166534),
            accent: const Color(0xFF86EFAC),
            onAccent: const Color(0xFF052012),
            primary: const Color(0xFFF0FDF4),
            onPrimary: const Color(0xFF08120C),
            warm: const Color(0xFFD9F99D),
            text: const Color(0xFFF3FBF5),
            text2Ink: const Color(0xFFD3EBDB),
            raisedBase: const Color(0xFF102018),
          ),
        AuraPalette.videoViolet => _fixed(
            background: violetNight,
            glow: royalViolet,
            accent: softLavender,
            onAccent: const Color(0xFF160B2E),
            primary: Colors.white,
            onPrimary: const Color(0xFF160B2E),
            warm: rose,
            text: const Color(0xFFFBF8FF),
            text2Ink: const Color(0xFFE4DCFF),
            raisedBase: const Color(0xFF1A1030),
          ),
        AuraPalette.violetPeach => violetPeach(),
        AuraPalette.monteAmber => _fixed(
            background: const Color(0xFF09090D),
            glow: const Color(0xFFFB923C),
            accent: const Color(0xFFFB923C),
            onAccent: const Color(0xFF1A0F05),
            primary: const Color(0xFFFFF7ED),
            onPrimary: const Color(0xFF1A0F05),
            warm: const Color(0xFFFDE68A),
            text: const Color(0xFFFFF9F2),
            text2Ink: const Color(0xFFF3E4D2),
            raisedBase: const Color(0xFF17151A),
          ),
        AuraPalette.meshSky => _fixed(
            background: const Color(0xFF0A1020),
            glow: const Color(0xFF60A5FA),
            accent: const Color(0xFF60A5FA),
            onAccent: const Color(0xFF06101F),
            primary: const Color(0xFFF8FAFC),
            onPrimary: const Color(0xFF0A1020),
            warm: const Color(0xFFFCD34D),
            text: const Color(0xFFF8FAFC),
            text2Ink: const Color(0xFFD6E4F5),
            raisedBase: const Color(0xFF121A2C),
          ),
        AuraPalette.orchid => _fixed(
            background: const Color(0xFF171317),
            glow: brandSeed,
            accent: const Color(0xFFA7E8D7),
            onAccent: const Color(0xFF171317),
            primary: const Color(0xFFA7E8D7),
            onPrimary: const Color(0xFF171317),
            warm: const Color(0xFFC2389F),
            text: const Color(0xFFF7F2F6),
            text2Ink: const Color(0xFFE6D8E3),
            raisedBase: const Color(0xFF221C22),
          ),
      };

  static AuraColors resolve({required AuraBase base, Color? artwork}) {
    final dark = base == AuraBase.dark;
    final seed = artwork ?? brandSeed;
    final background = dark ? darkBackground : lightBackground;
    final white = dark ? Colors.white : Colors.black;
    // A whisper of the artwork in each surface: same family, calm.
    final cardBase = Color.alphaBlend(white.withValues(alpha: dark ? 0.07 : 0.045), background);
    final card = Color.alphaBlend(seed.withValues(alpha: dark ? 0.06 : 0.04), cardBase);
    final raisedBase = dark ? const Color(0xFF221F25) : Colors.white;
    final raised = Color.alphaBlend(seed.withValues(alpha: dark ? 0.07 : 0.03), raisedBase);
    final text = dark ? const Color(0xFFF4F2F5) : const Color(0xFF16141A);
    final text2 = dark ? const Color(0xFFB9B4BD) : const Color(0xFF55505B);
    final accent = readableOn(readableOn(seed, background), card);
    return AuraColors(
      base: base,
      background: background,
      card: card,
      raised: raised,
      text: text,
      text2: text2,
      text3: text.withValues(alpha: 0.38),
      hairline: text.withValues(alpha: dark ? 0.12 : 0.1),
      accent: accent,
      onAccent: contrast(accent, Colors.white) >= contrast(accent, const Color(0xFF111111)) ? Colors.white : const Color(0xFF111111),
      tint: _quietTint(_soft(seed, dark), background, text2),
      danger: dark ? const Color(0xFFFF8A7A) : const Color(0xFFB3261E),
    );
  }

  static AuraColors lerp(AuraColors a, AuraColors b, double t) => AuraColors(
        base: t < 0.5 ? a.base : b.base,
        background: Color.lerp(a.background, b.background, t)!,
        card: Color.lerp(a.card, b.card, t)!,
        raised: Color.lerp(a.raised, b.raised, t)!,
        text: Color.lerp(a.text, b.text, t)!,
        text2: Color.lerp(a.text2, b.text2, t)!,
        text3: Color.lerp(a.text3, b.text3, t)!,
        hairline: Color.lerp(a.hairline, b.hairline, t)!,
        accent: Color.lerp(a.accent, b.accent, t)!,
        onAccent: t < 0.5 ? a.onAccent : b.onAccent,
        tint: Color.lerp(a.tint, b.tint, t)!,
        danger: Color.lerp(a.danger, b.danger, t)!,
        primary: Color.lerp(a.primary, b.primary, t)!,
        onPrimary: t < 0.5 ? a.onPrimary : b.onPrimary,
        warm: a.warm == null && b.warm == null ? null : Color.lerp(a.warm ?? b.warm, b.warm ?? a.warm, t),
        editorial: t < 0.5 ? a.editorial : b.editorial,
      );

  @override
  bool operator ==(Object other) =>
      other is AuraColors &&
      other.base == base &&
      other.background == background &&
      other.card == card &&
      other.raised == raised &&
      other.accent == accent &&
      other.tint == tint &&
      other.text == text &&
      other.primary == primary &&
      other.warm == warm &&
      other.editorial == editorial;

  @override
  int get hashCode => Object.hash(base, background, card, raised, accent, tint, text, primary, warm, editorial);
}

/// Glow colour: the artwork hue, kept deep on dark and light on light.
Color _soft(Color seed, bool dark) {
  final h = HSLColor.fromColor(seed);
  return dark
      ? h.withLightness(h.lightness.clamp(0.22, 0.42)).toColor()
      : h.withLightness(h.lightness.clamp(0.72, 0.86)).withSaturation(math.min(h.saturation, 0.7)).toColor();
}

/// Strongest glow behind text (headers): the tint at this opacity.
const headerGlow = 0.6;

/// Darkens (on dark) or lightens (on light) the tint until secondary text
/// still reads at 4.5:1 where the glow is strongest.
Color _quietTint(Color tint, Color background, Color text2) {
  final dark = _lum(background) < 0.5;
  var h = HSLColor.fromColor(tint);
  bool ok() => contrast(text2, Color.alphaBlend(h.toColor().withValues(alpha: headerGlow), background)) >= 4.6;
  for (var i = 0; i < 60 && !ok(); i++) {
    h = h.withLightness((h.lightness + (dark ? -0.01 : 0.01)).clamp(0.0, 1.0));
  }
  return h.toColor();
}

double _lum(Color c) {
  double ch(double v) => v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

/// WCAG contrast ratio, 1 … 21.
double contrast(Color a, Color b) {
  final la = _lum(a), lb = _lum(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// [c] with its lightness moved (keeping its hue) until it reaches [min]
/// contrast on [bg]: lighter on dark backgrounds, darker on light ones.
Color readableOn(Color c, Color bg, {double min = 4.5}) {
  if (contrast(c, bg) >= min) return c;
  final lighten = _lum(bg) < 0.5;
  var h = HSLColor.fromColor(c.withValues(alpha: 1));
  for (var i = 0; i < 100 && contrast(h.toColor(), bg) < min; i++) {
    final l = (h.lightness + (lighten ? 0.01 : -0.01)).clamp(0.0, 1.0);
    h = h.withLightness(l);
    if (l == 0 || l == 1) break;
  }
  return h.toColor();
}

// ── Type ───────────────────────────────────────────────────────────────────

/// The one type scale. Inter Tight for display/title/heading, Inter for
/// body/caption. Sizes follow the phone's text size (TextScaler).
abstract final class AuraType {
  static List<FontVariation> _w(FontWeight w) => [FontVariation('wght', w.value.toDouble())];

  static TextStyle _tight(double size, FontWeight w, double tracking, double height) => TextStyle(
        fontFamily: 'InterTight',
        fontSize: size,
        fontWeight: w,
        fontVariations: _w(w),
        letterSpacing: size * tracking,
        height: height,
      );

  static TextStyle _inter(double size, FontWeight w, double height) => TextStyle(
        fontFamily: 'Inter',
        fontSize: size,
        fontWeight: w,
        fontVariations: _w(w),
        height: height,
      );

  /// Screen titles and hero text.
  static final display = _tight(28, FontWeight.w700, -0.03, 1.1);

  /// Big names (Now Playing title, album name).
  static final title = _tight(20, FontWeight.w600, -0.02, 1.2);

  /// Section headers and card titles.
  static final heading = _tight(16, FontWeight.w600, -0.01, 1.25);

  /// Lists, buttons, paragraphs.
  static final body = _inter(15, FontWeight.w400, 1.35);

  /// Secondary lines, labels, times.
  static final caption = _inter(12.5, FontWeight.w400, 1.3);

  static const all = ['display', 'title', 'heading', 'body', 'caption'];

  /// The editorial accent: the phone's own serif, in italics, for one or
  /// two words in a headline ("Hi, *Sam*", "Up *next*"). Built into
  /// Android, so nothing is downloaded. Give it the size of the line it sits in.
  static TextStyle editorial(double size) => TextStyle(
        fontFamily: 'serif',
        fontStyle: FontStyle.italic,
        fontWeight: FontWeight.w400,
        fontSize: size,
        letterSpacing: 0,
        height: 1.1,
      );

  static const tabular = [FontFeature.tabularFigures()];
}

// ── Scope ──────────────────────────────────────────────────────────────────

/// Gives every widget below it the current [AuraColors], fading to new
/// colours over [AuraMotion.colour] when the song (or base) changes.
class AuraScope extends StatelessWidget {
  const AuraScope({super.key, required this.colors, this.reduceMotion = false, required this.child});
  final AuraColors colors;
  final bool reduceMotion;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final still = reduceMotion || (MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    return TweenAnimationBuilder<AuraColors>(
      tween: _AuraTween(end: colors),
      duration: still ? Duration.zero : AuraMotion.colour,
      curve: AuraMotion.standard,
      builder: (_, c, child) => Aura(colors: c, reduceMotion: reduceMotion, child: child!),
      child: child,
    );
  }
}

class _AuraTween extends Tween<AuraColors> {
  _AuraTween({super.end});
  @override
  AuraColors lerp(double t) => AuraColors.lerp(begin ?? end!, end!, t);
}

class Aura extends InheritedWidget {
  const Aura({super.key, required this.colors, this.reduceMotion = false, required super.child});
  final AuraColors colors;
  final bool reduceMotion;

  static final _fallback = AuraColors.palette(AuraPalette.ambientGlass);

  static Aura? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<Aura>();

  /// The current colours (Ambient Glass outside an [AuraScope]).
  static AuraColors of(BuildContext context) => maybeOf(context)?.colors ?? _fallback;

  @override
  bool updateShouldNotify(Aura old) => old.colors != colors || old.reduceMotion != reduceMotion;
}
