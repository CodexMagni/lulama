import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../logic/validators.dart';
import '../theme/tokens.dart';

enum NowPlayingLayout { ambientGlass, coverFlow, orb, vinylArc, cinematic, capsule }

enum ButtonStyleKind { glass, solid }

enum NavStyle { liquidDock, glassPill, iconsOnly, orbit }

enum HomeCardStyle { artFilledFrame, glassCard }

extension NowPlayingLayoutLabel on NowPlayingLayout {
  String get label => switch (this) {
        NowPlayingLayout.ambientGlass => 'Ambient Glass',
        NowPlayingLayout.vinylArc => 'Vinyl Arc',
        NowPlayingLayout.cinematic => 'Cinematic',
        NowPlayingLayout.capsule => 'Capsule',
        NowPlayingLayout.orb => 'Orb',
        NowPlayingLayout.coverFlow => 'Cover-Flow',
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
    this.player = NowPlayingLayout.ambientGlass,
    this.buttons = ButtonStyleKind.glass,
    this.nav = NavStyle.liquidDock,
    this.homeCard = HomeCardStyle.glassCard,
    this.atmosphereIntensity = 0.75,
    this.cornerScale = 1.0,
    this.warm,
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

  /// The second light, when the colours set it (Peach Fuzz). Not saved.
  final Color? warm;

  /// Raised surface (cards, rows, sheets): the background, lifted 8 %.
  Color get surface => Color.alphaBlend(const Color(0x15FFFFFF), tone);

  /// Second light: the glow's neighbour on the colour wheel, a touch
  /// brighter (plum → magenta for LULAMA Orchid). Used sparingly, as the
  /// far "light leak" in backgrounds, so screens get depth without new hues.
  Color get glow2 {
    if (warm != null) return warm!;
    final h = HSLColor.fromColor(glow);
    return h
        .withHue((h.hue + 28) % 360)
        .withSaturation((h.saturation * 1.05).clamp(0.0, 1.0))
        .withLightness((h.lightness + 0.06).clamp(0.0, 0.55))
        .toColor();
  }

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
    Color? warm,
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
        warm: warm ?? this.warm,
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
      player: pick(NowPlayingLayout.values, j['p'], NowPlayingLayout.ambientGlass),
      buttons: pick(ButtonStyleKind.values, j['b'], ButtonStyleKind.glass),
      nav: pick(NavStyle.values, j['nv'], NavStyle.liquidDock),
      homeCard: pick(HomeCardStyle.values, j['hc'], HomeCardStyle.glassCard),
      atmosphereIntensity: ((j['ai'] as num?)?.toDouble() ?? 0.75).clamp(0.0, 1.0),
      cornerScale: ((j['cs'] as num?)?.toDouble() ?? 1.0).clamp(0.6, 1.4),
    );
  }

  @override
  bool operator ==(Object other) => identical(this, other) || other is SkinConfig && jsonEncode(other.toJson()) == jsonEncode(toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;
}

/// The default layout: the Ambient Glass player (full-bleed artwork melting
/// into its own colour), glass buttons, glass home cards and the Liquid
/// Dock (a floating four-tab glass pill plus a detached round Search
/// button). Its colours are only a starting point: [skinProvider] always
/// replaces them with Aura's.
const defaultLook = SkinConfig(
  name: 'LULAMA',
  tone: Color(0xFF1A1A1E),
  glow: Color(0xFF3C3C46),
  accent: Color(0xFFFFFFFF),
  player: NowPlayingLayout.ambientGlass,
  nav: NavStyle.liquidDock,
  homeCard: HomeCardStyle.glassCard,
);
