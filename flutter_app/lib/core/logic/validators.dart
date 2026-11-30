import 'dart:math' as math;
import 'dart:ui';

/// App name rule (R4): 1–15 characters after trimming.
const appNameMax = 15;

class NameCheck {
  const NameCheck(this.value, this.error);
  final String value;
  final String? error;
  bool get ok => error == null;
}

NameCheck validateAppName(String raw) {
  final v = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (v.isEmpty) return const NameCheck('', 'The name can\'t be empty.');
  if (v.characters.length > appNameMax) {
    return NameCheck(v, 'Up to $appNameMax letters.');
  }
  return NameCheck(v, null);
}

/// Spaced wordmark used in headers: "LULAMA" → "L U L A M A".
String spacedName(String name) => name.toUpperCase();

// ── Colour contrast (WCAG) ────────────────────────────────────────────────

double _channel(double c) => c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

double relativeLuminance(Color c) =>
    0.2126 * _channel(c.r) + 0.7152 * _channel(c.g) + 0.0722 * _channel(c.b);

double contrastRatio(Color a, Color b) {
  final la = relativeLuminance(a);
  final lb = relativeLuminance(b);
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

/// White or midnight text, whichever reads better on [bg].
Color onColor(Color bg, {Color dark = const Color(0xFF030407), Color light = const Color(0xFFFFFFFF)}) =>
    contrastRatio(bg, light) >= contrastRatio(bg, dark) ? light : dark;

Color? parseHex(String raw) {
  var s = raw.trim().replaceFirst('#', '');
  if (s.length == 3) s = s.split('').map((c) => '$c$c').join();
  if (s.length != 6 || !RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(s)) return null;
  return Color(0xFF000000 | int.parse(s, radix: 16));
}

String toHex(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

extension on String {
  Iterable<String> get characters => runes.map(String.fromCharCode);
}
