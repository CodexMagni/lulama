import 'dart:convert';
import 'dart:math' as math;

/// Loudness normalisation from ReplayGain tags. The tag says how much to turn
/// a song up or down to reach a common loudness; LULAMA only ever turns
/// down (the player can't go above full volume), and songs without a tag
/// are left as they are. Nothing here listens to or analyses the audio.

final _key = RegExp(r'replaygain_track_gain', caseSensitive: false);
final _value = RegExp(r'([-+]?\d+(?:[.,]\d+)?)\s*db', caseSensitive: false);

/// How much of the start of a file is read to find the tags.
const replayGainHeadBytes = 256 * 1024;

/// Finds REPLAYGAIN_TRACK_GAIN in the first bytes of a file: ID3v2 TXXX
/// frames (MP3), Vorbis comments (FLAC, Ogg) and iTunes freeform atoms
/// (M4A) all store it as the key followed closely by a value like
/// "-7.32 dB". Returns the gain in dB, or null when there is none.
/// (UTF-16 ID3 frames are not read.)
double? parseReplayGain(List<int> head) {
  // latin1 keeps one char per byte, so tags in any 8-bit encoding are seen.
  final text = latin1.decode(head, allowInvalid: true);
  for (final m in _key.allMatches(text)) {
    final after = text.substring(m.end, math.min(text.length, m.end + 64));
    final v = _value.firstMatch(after);
    if (v == null) continue;
    final db = double.tryParse(v.group(1)!.replaceAll(',', '.'));
    // Real tags sit well inside ±30 dB; anything else is noise.
    if (db != null && db.abs() <= 30) return db;
  }
  return null;
}

/// The volume factor for a gain: 10^(dB/20), never above 1 (no boosting,
/// so no clipping) and never below 0.1. No tag means no change.
double normalisationFactor(double? gainDb) {
  if (gainDb == null) return 1;
  return math.pow(10, gainDb / 20).toDouble().clamp(0.1, 1.0);
}
