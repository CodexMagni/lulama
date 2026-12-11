import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'settings_repository.dart';

/// A pinned point inside a song ("1:42 · the bridge").
class SongMoment {
  const SongMoment(this.ms, [this.label = '']);
  final int ms;
  final String label;

  Duration get at => Duration(milliseconds: ms);

  Map<String, Object> toJson() => {'ms': ms, if (label.isNotEmpty) 'l': label};

  static SongMoment? fromJson(Object? j) {
    if (j is! Map) return null;
    final ms = j['ms'];
    if (ms is! num || ms < 0) return null;
    final l = j['l'];
    return SongMoment(ms.toInt(), l is String ? l : '');
  }

  @override
  bool operator ==(Object other) => other is SongMoment && other.ms == ms && other.label == label;

  @override
  int get hashCode => Object.hash(ms, label);
}

/// Song moments, per song id, kept on the phone in preferences only.
class SongMomentsStore {
  SongMomentsStore(this._prefs);
  final SharedPreferences _prefs;

  static const key = 'songMoments';
  static const maxPerSong = 12;
  static const keepSongs = 500;
  static const maxLabel = 40;

  /// A new pin this close to an old one replaces it instead of adding.
  static const nearby = Duration(seconds: 2);

  Map<int, List<SongMoment>> read() {
    final raw = _prefs.getString(key);
    if (raw == null) return {};
    try {
      final m = jsonDecode(raw) as Map<String, Object?>;
      final out = <int, List<SongMoment>>{};
      for (final e in m.entries) {
        final id = int.tryParse(e.key);
        final list = e.value;
        if (id == null || list is! List) continue;
        final moments = [for (final j in list) ?SongMoment.fromJson(j)]..sort((x, y) => x.ms.compareTo(y.ms));
        if (moments.isNotEmpty) out[id] = moments;
      }
      return out;
    } catch (_) {
      return {};
    }
  }

  void write(Map<int, List<SongMoment>> all) {
    if (all.isEmpty) {
      _prefs.remove(key);
      return;
    }
    _prefs.setString(key, jsonEncode({for (final e in all.entries) '${e.key}': [for (final m in e.value) m.toJson()]}));
  }

  /// [list] with a pin at [at] added (or the nearby one replaced), sorted,
  /// and at most [maxPerSong] long (the newest pin always stays).
  static List<SongMoment> withPin(List<SongMoment> list, Duration at, String label) {
    final ms = at.inMilliseconds < 0 ? 0 : at.inMilliseconds;
    final clean = label.trim();
    final text = clean.length > maxLabel ? clean.substring(0, maxLabel) : clean;
    final fresh = SongMoment(ms, text);
    final kept = [for (final m in list) if ((m.ms - ms).abs() >= nearby.inMilliseconds) m];
    while (kept.length >= maxPerSong) {
      kept.removeAt(0);
    }
    return [...kept, fresh]..sort((x, y) => x.ms.compareTo(y.ms));
  }
}

/// All song moments. Songs are kept in the order last pinned, so the oldest
/// are dropped first once there are more than [SongMomentsStore.keepSongs].
class SongMomentsNotifier extends Notifier<Map<int, List<SongMoment>>> {
  late SongMomentsStore _store;

  @override
  Map<int, List<SongMoment>> build() {
    _store = SongMomentsStore(ref.watch(prefsProvider));
    return _store.read();
  }

  List<SongMoment> forSong(int id) => state[id] ?? const [];

  void pin(int songId, Duration at, {String label = ''}) {
    final next = Map.of(state)..remove(songId);
    next[songId] = SongMomentsStore.withPin(state[songId] ?? const [], at, label);
    while (next.length > SongMomentsStore.keepSongs) {
      next.remove(next.keys.first);
    }
    _save(next);
  }

  void rename(int songId, SongMoment m, String label) {
    final list = state[songId];
    if (list == null) return;
    final clean = label.trim();
    final text = clean.length > SongMomentsStore.maxLabel ? clean.substring(0, SongMomentsStore.maxLabel) : clean;
    _save(Map.of(state)..[songId] = [for (final x in list) x == m ? SongMoment(x.ms, text) : x]);
  }

  void remove(int songId, SongMoment m) {
    final list = [...?state[songId]]..remove(m);
    final next = Map.of(state);
    if (list.isEmpty) {
      next.remove(songId);
    } else {
      next[songId] = list;
    }
    _save(next);
  }

  void _save(Map<int, List<SongMoment>> next) {
    _store.write(next);
    state = next;
  }
}

final songMomentsProvider = NotifierProvider<SongMomentsNotifier, Map<int, List<SongMoment>>>(SongMomentsNotifier.new);
