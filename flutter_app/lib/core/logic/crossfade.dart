import 'dart:math' as math;

/// True when a crossfade of [seconds] should start now.
///
/// Off for: crossfade disabled, paused, Repeat one, the last song with
/// nothing after it, songs too short to overlap (< 2 × fade + 5 s), and the
/// final 0.8 s (too late to hand over cleanly).
bool crossfadeDue({
  required int seconds,
  required bool playing,
  required bool repeatOne,
  required bool hasNext,
  required Duration? duration,
  required Duration position,
}) {
  if (seconds <= 0 || !playing || repeatOne || !hasNext || duration == null) return false;
  final xf = Duration(seconds: seconds);
  if (duration < xf * 2 + const Duration(seconds: 5)) return false;
  final left = duration - position;
  return left <= xf && left >= const Duration(milliseconds: 800);
}

/// Equal-power gains at fade progress [f] (0 → 1): (incoming, outgoing).
/// in² + out² = 1, so the overlap doesn't dip or bulge in loudness.
(double, double) crossfadeGains(double f) {
  final t = f.clamp(0.0, 1.0);
  return (math.sin(t * math.pi / 2), math.cos(t * math.pi / 2));
}
