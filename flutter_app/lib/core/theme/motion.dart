import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// LULAMA's motion system: one place for every animation's timing and feel,
/// tuned in Settings → Motion Studio.
///
/// Durations and curves are read at build time through [Motion] (and the
/// [LulamaTokens] getters that forward to it), so changing a preference
/// takes effect on the next frame without restarting anything. Motion never
/// touches audio: playback runs in the background service regardless.
enum MotionStyle { minimal, subtle, balanced, expressive, cinematic, retro }

extension MotionStyleInfo on MotionStyle {
  String get label => switch (this) {
        MotionStyle.minimal => 'Minimal',
        MotionStyle.subtle => 'Subtle',
        MotionStyle.balanced => 'Balanced',
        MotionStyle.expressive => 'Expressive',
        MotionStyle.cinematic => 'Cinematic',
        MotionStyle.retro => 'Retro',
      };

  String get about => switch (this) {
        MotionStyle.minimal => 'Almost no animation. Instant and calm.',
        MotionStyle.subtle => 'Quick, light fades. Barely noticed.',
        MotionStyle.balanced => 'The default: smooth and quick.',
        MotionStyle.expressive => 'A little bounce and more movement.',
        MotionStyle.cinematic => 'Slower, sweeping transitions.',
        MotionStyle.retro => 'Snappy, mechanical, like a tape deck.',
      };

  /// Multiplier applied to every duration.
  double get timeScale => switch (this) {
        MotionStyle.minimal => 0,
        MotionStyle.subtle => 0.8,
        MotionStyle.balanced => 1,
        MotionStyle.expressive => 1.15,
        MotionStyle.cinematic => 1.45,
        MotionStyle.retro => 0.75,
      };

  /// The curve for things arriving on screen.
  Curve get enter => switch (this) {
        MotionStyle.minimal || MotionStyle.subtle => Curves.easeOut,
        MotionStyle.balanced => Curves.easeOutCubic,
        MotionStyle.expressive => Curves.easeOutBack,
        MotionStyle.cinematic => Curves.easeInOutCubic,
        MotionStyle.retro => const _Stepped(6),
      };
}

/// What the person chose in Motion Studio.
@immutable
class MotionPrefs {
  const MotionPrefs({
    this.style = MotionStyle.balanced,
    this.pace = 1,
    this.artwork = true,
    this.background = true,
    this.navigation = true,
    this.haptics = true,
    this.reduce = false,
  });

  final MotionStyle style;

  /// 0.7 (faster) … 1.4 (slower), on top of the style.
  final double pace;

  /// Spinning vinyl, artwork crossfades and entrances.
  final bool artwork;

  /// Colour shifts in the atmosphere background.
  final bool background;

  /// Tab bar indicator and screen transitions.
  final bool navigation;
  final bool haptics;

  /// Turns almost every animation off (also follows the phone's setting).
  final bool reduce;

  MotionPrefs copyWith({MotionStyle? style, double? pace, bool? artwork, bool? background, bool? navigation, bool? haptics, bool? reduce}) =>
      MotionPrefs(
        style: style ?? this.style,
        pace: pace ?? this.pace,
        artwork: artwork ?? this.artwork,
        background: background ?? this.background,
        navigation: navigation ?? this.navigation,
        haptics: haptics ?? this.haptics,
        reduce: reduce ?? this.reduce,
      );

  Map<String, Object?> toJson() => {
        'style': style.name,
        'pace': pace,
        'artwork': artwork,
        'background': background,
        'navigation': navigation,
        'haptics': haptics,
        'reduce': reduce,
      };

  static MotionPrefs fromJson(Object? j) {
    if (j is! Map) return const MotionPrefs();
    return MotionPrefs(
      style: MotionStyle.values.asNameMap()[j['style']] ?? MotionStyle.balanced,
      pace: ((j['pace'] as num?)?.toDouble() ?? 1).clamp(0.7, 1.4),
      artwork: j['artwork'] as bool? ?? true,
      background: j['background'] as bool? ?? true,
      navigation: j['navigation'] as bool? ?? true,
      haptics: j['haptics'] as bool? ?? true,
      reduce: j['reduce'] as bool? ?? false,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MotionPrefs &&
      other.style == style &&
      other.pace == pace &&
      other.artwork == artwork &&
      other.background == background &&
      other.navigation == navigation &&
      other.haptics == haptics &&
      other.reduce == reduce;

  @override
  int get hashCode => Object.hash(style, pace, artwork, background, navigation, haptics, reduce);
}

/// Current motion values. [prefs] and [systemReduce] are kept up to date by
/// the app root; everything else reads from here.
abstract final class Motion {
  static MotionPrefs prefs = const MotionPrefs();

  /// The phone's "Remove animations" accessibility setting.
  static bool systemReduce = false;

  /// "Reduce effects" (by hand or with Battery Saver): no decorative motion.
  static bool reduceEffects = false;

  static bool get reduced => prefs.reduce || systemReduce || reduceEffects || prefs.style == MotionStyle.minimal;
  static double get _scale => reduced ? 0 : prefs.style.timeScale * prefs.pace;
  static Duration _d(int ms) => Duration(milliseconds: (ms * _scale).round());

  /// Taps, toggles, presses (≈150 ms).
  static Duration get fast => _d(150);

  /// Most UI changes (≈260 ms).
  static Duration get standard => _d(260);

  /// Big moments: screens, artwork, sheets (≈420 ms).
  static Duration get expressive => _d(420);

  /// Atmosphere colour shifts (≈600 ms), or instant when background motion is off.
  static Duration get background => prefs.background ? _d(600) : Duration.zero;

  /// Tab indicator and page transitions.
  static Duration get navigation => prefs.navigation ? _d(280) : Duration.zero;

  static Curve get curve => reduced ? Curves.linear : prefs.style.enter;

  /// Gentle curve for things that must not overshoot (colours, opacity).
  static Curve get smooth => Curves.easeOutCubic;

  /// Decorative artwork motion allowed (vinyl spin, entrances, parallax).
  static bool get artwork => prefs.artwork && !reduced;

  // ── Haptics ──
  static void tick() {
    if (prefs.haptics) HapticFeedback.selectionClick();
  }

  static void tap() {
    if (prefs.haptics) HapticFeedback.lightImpact();
  }

  static void thud() {
    if (prefs.haptics) HapticFeedback.mediumImpact();
  }
}

/// Retro motion: moves in a few visible steps, like a mechanical counter.
class _Stepped extends Curve {
  const _Stepped(this.steps);
  final int steps;

  @override
  double transformInternal(double t) => (Curves.easeOut.transform(t) * steps).ceil() / steps;
}
