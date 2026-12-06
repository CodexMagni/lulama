import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/track.dart';
import 'settings_repository.dart';

/// Remembers where you stopped in long tracks (DJ mixes, audiobooks,
/// podcasts, live sets: 20 minutes or more), so starting one again picks up
/// where you left it. Kept on the phone in preferences; at most [keep] songs.
class LongTrackPositions {
  LongTrackPositions(this._prefs);
  final SharedPreferences _prefs;

  static const _key = 'longTrackPositions';
  static const minLength = Duration(minutes: 20);

  /// Too close to the start or the end to be worth resuming.
  static const margin = Duration(seconds: 30);
  static const keep = 200;

  /// What to store for [t] stopped at [pos]: a position, or null to forget it.
  static Duration? worthKeeping(Track t, Duration pos) {
    final len = Duration(milliseconds: t.durationMs);
    if (len < minLength) return null;
    if (pos < margin || pos > len - margin) return null;
    return pos;
  }

  Map<String, int> _read() {
    final raw = _prefs.getString(_key);
    if (raw == null) return {};
    try {
      return (jsonDecode(raw) as Map<String, Object?>).map((k, v) => MapEntry(k, (v as num).toInt()));
    } catch (_) {
      return {};
    }
  }

  void _write(Map<String, int> m) => _prefs.setString(_key, jsonEncode(m));

  /// Saves (or forgets) the place in [t]. Newest entries are kept last so the
  /// oldest are dropped first.
  void remember(Track t, Duration pos) {
    final m = _read();
    final id = '${t.id}';
    final keepAt = worthKeeping(t, pos);
    if (keepAt == null) {
      if (m.remove(id) != null) _write(m);
      return;
    }
    m.remove(id);
    m[id] = keepAt.inMilliseconds;
    while (m.length > keep) {
      m.remove(m.keys.first);
    }
    _write(m);
  }

  /// Where to start [t], or null to start from the beginning.
  Duration? positionFor(Track t) {
    if (Duration(milliseconds: t.durationMs) < minLength) return null;
    final ms = _read()['${t.id}'];
    return ms == null ? null : Duration(milliseconds: ms);
  }

  void forget(Track t) => remember(t, Duration.zero);
}

final longTrackPositionsProvider = Provider<LongTrackPositions>((ref) => LongTrackPositions(ref.watch(prefsProvider)));
