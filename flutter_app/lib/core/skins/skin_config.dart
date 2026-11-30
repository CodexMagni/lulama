import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../logic/validators.dart';
import '../theme/tokens.dart';

enum NowPlayingLayout { orb, vinylArc, cinematic, capsule }

enum ButtonStyleKind { glass, solid }

enum NavStyle { glassPill, iconsOnly, orbit }

enum HomeCardStyle { artFilledFrame, glassCard }

extension NowPlayingLayoutLabel on NowPlayingLayout {
  String get label => switch (this) {
        NowPlayingLayout.vinylArc => 'Vinyl Arc',
        NowPlayingLayout.cinematic => 'Cinematic',
        NowPlayingLayout.capsule => 'Capsule',
        NowPlayingLayout.orb => 'Orb',
      };
}

/// A full set of look choices. Every slot can be changed on its own (section 6).
@immutable
class SkinConfig {
  const SkinConfig({
    required this.name,
    this.tone = LulamaTokens.midnight,
    this.glow = LulamaTokens.cobalt,
    this.accent = LulamaTokens.lime,
    this.player = NowPlayingLayout.vinylArc,
    this.buttons = ButtonStyleKind.glass,
    this.nav = NavStyle.glassPill,
    this.homeCard = HomeCardStyle.artFilledFrame,
    this.atmosphereIntensity = 0.75,
    this.cornerScale = 1.0,
  });

  final String name;
  final Color tone;
  final Color glow;
  final Color accent;
  final NowPlayingLayout player;
  final ButtonStyleKind buttons;
  final NavStyle nav;
  final HomeCardStyle homeCard;
  final double atmosphereIntensity;
  final double cornerScale;

  /// Raised surface (cards, rows, sheets): the background, lifted 8 %.
  Color get surface => Color.alphaBlend(const Color(0x15FFFFFF), tone);

  /// Text/icon colour that sits on the accent (midnight on lime).
  Color get onAccent => onColor(accent, dark: tone.computeLuminance() < 0.1 ? tone : LulamaTokens.midnight);

  SkinConfig copyWith({
    String? name,
    Color? tone,
    Color? glow,
    Color? accent,
    NowPlayingLayout? player,
    ButtonStyleKind? buttons,
    NavStyle? nav,
    HomeCardStyle? homeCard,
    double? atmosphereIntensity,
    double? cornerScale,
  }) =>
      SkinConfig(
        name: name ?? this.name,
        tone: tone ?? this.tone,
        glow: glow ?? this.glow,
        accent: accent ?? this.accent,
        player: player ?? this.player,
        buttons: buttons ?? this.buttons,
        nav: nav ?? this.nav,
        homeCard: homeCard ?? this.homeCard,
        atmosphereIntensity: atmosphereIntensity ?? this.atmosphereIntensity,
        cornerScale: cornerScale ?? this.cornerScale,
      );

  Map<String, Object?> toJson() => {
        'v': 1,
        'n': name,
        't': toHex(tone),
        'g': toHex(glow),
        'a': toHex(accent),
        'p': player.name,
        'b': buttons.name,
        'nv': nav.name,
        'hc': homeCard.name,
        'ai': double.parse(atmosphereIntensity.toStringAsFixed(2)),
        'cs': double.parse(cornerScale.toStringAsFixed(2)),
      };

  static SkinConfig? fromJson(Map<String, Object?> j) {
    final tone = parseHex('${j['t']}');
    final glow = parseHex('${j['g']}');
    final accent = parseHex('${j['a']}');
    if (tone == null || glow == null || accent == null) return null;
    T pick<T extends Enum>(List<T> values, Object? raw, T fallback) =>
        values.firstWhere((e) => e.name == raw, orElse: () => fallback);
    final rawName = (j['n'] as String?)?.trim() ?? '';
    return SkinConfig(
      name: rawName.isEmpty ? 'Shared skin' : (rawName.length > 24 ? rawName.substring(0, 24) : rawName),
      tone: tone,
      glow: glow,
      accent: accent,
      player: pick(NowPlayingLayout.values, j['p'], NowPlayingLayout.vinylArc),
      buttons: pick(ButtonStyleKind.values, j['b'], ButtonStyleKind.glass),
      nav: pick(NavStyle.values, j['nv'], NavStyle.glassPill),
      homeCard: pick(HomeCardStyle.values, j['hc'], HomeCardStyle.artFilledFrame),
      atmosphereIntensity: ((j['ai'] as num?)?.toDouble() ?? 0.75).clamp(0.0, 1.0),
      cornerScale: ((j['cs'] as num?)?.toDouble() ?? 1.0).clamp(0.6, 1.4),
    );
  }

  @override
  bool operator ==(Object other) => identical(this, other) || other is SkinConfig && jsonEncode(other.toJson()) == jsonEncode(toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;
}

/// Ink: ink, deep cobalt and one burnt-orange accent, with the floating
/// Orbit navigation. An optional skin in Design Studio.
const inkSkin = SkinConfig(
  name: 'Ink',
  tone: LulamaTokens.ink,
  glow: LulamaTokens.deepCobalt,
  accent: LulamaTokens.ember,
  nav: NavStyle.orbit,
  atmosphereIntensity: 0.7,
  cornerScale: 1.1,
);

/// LULAMA Teal: charcoal, teal and white. The default look.
const tealSkin = SkinConfig(
  name: 'LULAMA Teal',
  tone: LulamaTokens.charcoal,
  glow: LulamaTokens.deepTeal,
  accent: LulamaTokens.teal,
  player: NowPlayingLayout.orb,
  // Artwork still tints the app, but the palette stays in charge.
  atmosphereIntensity: 0.3,
  cornerScale: 1.1,
);

/// LULAMA Midnight: black, with orange as light rather than paint, and
/// the Orb player.
const midnightSkin = SkinConfig(
  name: 'LULAMA Midnight',
  tone: LulamaTokens.night,
  glow: LulamaTokens.flame,
  accent: LulamaTokens.flame,
  player: NowPlayingLayout.orb,
  atmosphereIntensity: 0.55,
  cornerScale: 1.1,
);

const skinPresets = <SkinConfig>[
  tealSkin,
  midnightSkin,
  SkinConfig(
    name: 'Pure Monochrome',
    tone: Color(0xFF080808),
    glow: Color(0xFF3A3A3A),
    accent: Color(0xFFFFFFFF),
    player: NowPlayingLayout.orb,
    atmosphereIntensity: 0.3,
  ),
  SkinConfig(
    name: 'Graphite',
    tone: Color(0xFF141518),
    glow: Color(0xFF5A6270),
    accent: Color(0xFFE6E6E6),
    player: NowPlayingLayout.orb,
    atmosphereIntensity: 0.5,
  ),
  SkinConfig(
    name: 'Sunset',
    tone: Color(0xFF120806),
    glow: Color(0xFFE0482A),
    accent: Color(0xFFFF8A3D),
    player: NowPlayingLayout.orb,
    atmosphereIntensity: 0.75,
  ),
  SkinConfig(
    name: 'Ocean',
    tone: Color(0xFF04111A),
    glow: Color(0xFF0E6FA8),
    accent: Color(0xFF4FD1E8),
    player: NowPlayingLayout.orb,
    atmosphereIntensity: 0.7,
  ),
  SkinConfig(
    name: 'Forest',
    tone: Color(0xFF07110B),
    glow: Color(0xFF1F7A4A),
    accent: Color(0xFF9BE37A),
    player: NowPlayingLayout.orb,
    atmosphereIntensity: 0.7,
  ),
  SkinConfig(
    name: 'Purple',
    tone: Color(0xFF0E0814),
    glow: Color(0xFF6E3BD1),
    accent: Color(0xFFC79BFF),
    player: NowPlayingLayout.orb,
    atmosphereIntensity: 0.75,
  ),
  SkinConfig(name: 'Midnight Cobalt'),
  inkSkin,
  SkinConfig(name: 'Vinyl Arc', tone: Color(0xFF07090F), glow: Color(0xFF1E6AE6), atmosphereIntensity: 0.85),
  SkinConfig(
    name: 'Velvet',
    tone: Color(0xFF12070C),
    glow: Color(0xFF9F1842),
    player: NowPlayingLayout.cinematic,
    atmosphereIntensity: 0.8,
    cornerScale: 1.05,
  ),
  SkinConfig(
    name: 'Capsule',
    tone: Color(0xFF0B1119),
    glow: Color(0xFF1B7B8C),
    player: NowPlayingLayout.capsule,
    nav: NavStyle.iconsOnly,
    homeCard: HomeCardStyle.glassCard,
    atmosphereIntensity: 0.7,
    cornerScale: 1.15,
  ),
  SkinConfig(
    name: 'Ember',
    tone: Color(0xFF120A06),
    glow: Color(0xFFD14F16),
    player: NowPlayingLayout.cinematic,
    buttons: ButtonStyleKind.solid,
    atmosphereIntensity: 0.85,
    cornerScale: 0.95,
  ),
];

const toneSwatches = <Color>[
  LulamaTokens.charcoal,
  LulamaTokens.night,
  LulamaTokens.ink,
  LulamaTokens.deepCobalt,
  LulamaTokens.plum,
  Color(0xFF030407),
  Color(0xFF3A3A38),
  Color(0xFF3A1F27),
  Color(0xFF1F2A36),
  Color(0xFF3A2318),
  Color(0xFF0B2A6B),
];

// ── Share codes ────────────────────────────────────────────────────────────

const _prefix = 'LULAMA1:';

String encodeSkinCode(SkinConfig s) => '$_prefix${base64Url.encode(utf8.encode(jsonEncode(s.toJson())))}';

SkinConfig? decodeSkinCode(String code) {
  try {
    var raw = code.trim();
    if (raw.startsWith(_prefix)) raw = raw.substring(_prefix.length);
    raw = raw.replaceAll('+', '-').replaceAll('/', '_');
    final json = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(raw))));
    if (json is! Map<String, Object?>) return null;
    return SkinConfig.fromJson(json);
  } catch (_) {
    return null;
  }
}
