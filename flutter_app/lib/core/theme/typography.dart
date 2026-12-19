import 'package:material_ui/material_ui.dart';

import 'aura.dart';
import 'tokens.dart';

/// Type helpers. Fonts are bundled variable fonts, so the weight axis is set
/// explicitly with [FontVariation] as well as [FontWeight].
abstract final class T {
  static List<FontVariation> _w(FontWeight w) => [FontVariation('wght', w.value.toDouble())];

  /// AURA has one type scale: display 28, title 20, heading 16 (Inter
  /// Tight) and body 15, caption 12.5 (Inter). Screens still pass the size
  /// they were designed with; it is snapped to the nearest step, so no
  /// other size can appear. (Brand marks below are the only exceptions.)
  static double _ramp(double size, double knee, double rate) => size <= knee ? size : knee + (size - knee) * rate;
  static double bodySize(double size) => _ramp(size, 13, 0.6) < 13.8 ? AuraType.caption.fontSize! : AuraType.body.fontSize!;
  static double displaySize(double size) {
    final r = _ramp(size, 18, 0.32);
    return r >= 24 ? AuraType.display.fontSize! : (r >= 18.5 ? AuraType.title.fontSize! : AuraType.heading.fontSize!);
  }

  /// Inter Tight — titles, hero text.
  ///
  /// Colours default to null: the text then takes the theme's text colour
  /// (white on the dark looks, near-black on Crisp Light).
  static TextStyle display(
    double size, {
    FontWeight weight = FontWeight.w600,
    Color? color,
    double tracking = -0.035,
    double height = 1.05,
  }) =>
      _display(displaySize(size), weight: weight, color: color, tracking: tracking, height: height);

  static TextStyle _display(
    double size, {
    required FontWeight weight,
    required Color? color,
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
    Color? color,
    double tracking = 0,
    double? height,
  }) =>
      _body(bodySize(size), weight: weight, color: color, tracking: tracking, height: height);

  static TextStyle _body(
    double size, {
    required FontWeight weight,
    required Color? color,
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

  /// Section label: caption, uppercase, spaced.
  static TextStyle label({Color? color}) =>
      body(11, weight: FontWeight.w600, color: color, tracking: 0.11);

  /// Spaced wordmark "L U L A M A". Brand mark: not on the ramp.
  static TextStyle wordmark(double size, {Color? color}) =>
      _body(size, weight: FontWeight.w300, color: color, tracking: 0.42);

  /// Lock-screen / sleep clocks: meant to be read across a room, not on the ramp.
  static TextStyle clock(double size, {FontWeight weight = FontWeight.w200, Color? color}) =>
      _display(size, weight: weight, color: color, tracking: -0.05, height: 1);

  /// Editorial headline: heavy, uppercase, tight lines, on the display step.
  static TextStyle editorial(double size, {Color? color}) =>
      _display(displaySize(size), weight: FontWeight.w800, color: color, tracking: -0.02, height: 0.95);

  /// Small uppercase tag, e.g. "SMART MIX" on a chip (caption step).
  static TextStyle tag({Color color = LulamaTokens.ink}) => _body(AuraType.caption.fontSize!, weight: FontWeight.w700, color: color, tracking: 0.06);

  /// Section heading on the reference screens ("Top Songs >"): bold, tight.
  static TextStyle section({Color? color}) =>
      _display(AuraType.title.fontSize!, weight: FontWeight.w700, color: color, tracking: -0.02, height: 1.15);

  /// Big hero names (artist, album, screen titles): bold, tight tracking.
  static TextStyle hero({Color? color}) =>
      _display(AuraType.display.fontSize!, weight: FontWeight.w700, color: color, tracking: -0.03, height: 1.08);

  /// Small uppercase overline on featured cards ("LATEST RELEASE · 2024").
  static TextStyle overline({Color? color}) => _body(11, weight: FontWeight.w600, color: color, tracking: 0.06);

  static const tabular = [FontFeature.tabularFigures()];
}
