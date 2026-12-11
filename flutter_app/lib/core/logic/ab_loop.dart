import '../utils/duration_format.dart';

/// Repeat one part of a song: tap once to set A, again to set B, a third
/// time to stop. While both are set, playback jumps back to A on reaching B.
class AbLoop {
  const AbLoop({this.a, this.b});

  final Duration? a;
  final Duration? b;

  static const none = AbLoop();

  /// The shortest part that can be looped.
  static const minLength = Duration(seconds: 1);

  bool get active => a != null && b != null;
  bool get waitingForB => a != null && b == null;

  /// The next state after a tap at [pos].
  /// - off → A set at [pos];
  /// - A set → loop A–B, or A moved to [pos] if [pos] is not at least
  ///   [minLength] after A (you went back, so start again from there);
  /// - looping → off.
  AbLoop tap(Duration pos) {
    final start = a;
    if (start == null) return AbLoop(a: pos);
    if (b != null) return none;
    if (pos - start < minLength) return AbLoop(a: pos);
    return AbLoop(a: start, b: pos);
  }

  /// Where to jump back to at [pos], or null to keep playing.
  Duration? jumpFrom(Duration pos) {
    final start = a, end = b;
    if (start == null || end == null) return null;
    return pos >= end ? start : null;
  }

  /// Label for the menu action.
  String get label {
    final start = a, end = b;
    if (start == null) return 'A–B loop · set A here';
    if (end == null) return 'A–B loop · set B here (A ${fmtDuration(start)})';
    return 'Stop A–B loop (${fmtDuration(start)}–${fmtDuration(end)})';
  }

  @override
  bool operator ==(Object other) => other is AbLoop && other.a == a && other.b == b;

  @override
  int get hashCode => Object.hash(a, b);
}
