import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Type helpers. Fonts are bundled variable fonts, so the weight axis is set
/// explicitly with [FontVariation] as well as [FontWeight].
abstract final class T {
  static List<FontVariation> _w(FontWeight w) => [FontVariation('wght', w.value.toDouble())];

  /// Type ramp, modelled on a stock phone music app: list titles ≈ 15.5,
  /// secondary lines ≈ 13–14, headers ≈ 19–22, hero text ≈ 28. Sizes passed
  /// in by screens are design sizes; everything above the knee grows at a
  /// fraction of the rate, so big text stays big but no longer dominates.
  static double _ramp(double size, double knee, double rate) => size <= knee ? size : knee + (size - knee) * rate;
  static double bodySize(double size) => _ramp(size, 13, 0.6);
  static double displaySize(double size) => _ramp(size, 18, 0.32);

  /// Inter Tight — titles, hero text.
  static TextStyle display(
    double size, {
    FontWeight weight = FontWeight.w600,
    Color color = LulamaTokens.white,
    double tracking = -0.035,
    double height = 1.05,
  }) =>
      _display(displaySize(size), weight: weight, color: color, tracking: tracking, height: height);

  static TextStyle _display(
    double size, {
    required FontWeight weight,
    required Color color,
    required double tracking,
    required double height,
  }) =>
      TextStyle(
        fontFamily: 'InterTight',
        fontSize: size,
        fontWeight: weight,
        fontVariations: _w(weight),
        letterSpacing: size * tracking,
        height: height,
        color: color,
      );

  /// Inter — body, lists, captions.
  static TextStyle body(
    double size, {
    FontWeight weight = FontWeight.w400,
    Color color = LulamaTokens.white,
    double tracking = 0,
    double? height,
  }) =>
      _body(bodySize(size), weight: weight, color: color, tracking: tracking, height: height);

  static TextStyle _body(
    double size, {
    required FontWeight weight,
    required Color color,
    required double tracking,
    double? height,
  }) =>
      TextStyle(
        fontFamily: 'Inter',
        fontSize: size,
        fontWeight: weight,
        fontVariations: _w(weight),
        letterSpacing: size * tracking,
        height: height,
        color: color,
      );

  /// Section label: 11 px uppercase, 0.14 em.
  static TextStyle label({Color color = LulamaTokens.text2}) =>
      body(11, weight: FontWeight.w500, color: color, tracking: 0.14);

  /// Spaced wordmark "L U L A M A". Brand mark: not on the ramp.
  static TextStyle wordmark(double size, {Color color = LulamaTokens.white}) =>
      _body(size, weight: FontWeight.w300, color: color, tracking: 0.42);

  /// Lock-screen / sleep clocks: meant to be read across a room, not on the ramp.
  static TextStyle clock(double size, {FontWeight weight = FontWeight.w200}) =>
      _display(size, weight: weight, color: LulamaTokens.white, tracking: -0.05, height: 1);

  /// Editorial headline: heavy, condensed-feeling, uppercase, tight lines.
  /// Pass text already upper-cased. Not on the ramp: headlines are meant to
  /// be loud, but callers keep sizes modest (22–34).
  static TextStyle editorial(double size, {Color color = LulamaTokens.white}) =>
      _display(size, weight: FontWeight.w800, color: color, tracking: -0.02, height: 0.95);

  /// Small uppercase tag, e.g. "SMART MIX" on a chip.
  static TextStyle tag({Color color = LulamaTokens.ink}) => _body(10.5, weight: FontWeight.w700, color: color, tracking: 0.08);

  static const tabular = [FontFeature.tabularFigures()];
}
