import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/logic/queue_model.dart';
import 'settings_repository.dart';

/// Where playback resumes after a restart: the queue, index, position,
/// which songs were added by hand, and where the queue came from.
///
/// Kept out of [AppSettings] on purpose. It changes every few seconds while
/// music plays, and putting it in settings rebuilt every screen that watches
/// settings and re-encoded the whole settings JSON on each tick. This store
/// is plain (not reactive) and writes only what changed.
class ResumeStore {
  ResumeStore(this._prefs);
  final SharedPreferences _prefs;

  static const _kQueue = 'lulama_resume_queue';
  static const _kIndex = 'lulama_resume_index';
  static const _kPos = 'lulama_resume_pos';
  static const _kManual = 'lulama_resume_manual';
  static const _kSource = 'lulama_resume_source';

  /// Upper bound on remembered queue length.
  static const maxQueue = 500;

  List<int>? _lastQueue;

  List<int> get queue => (_prefs.getStringList(_kQueue) ?? const []).map(int.tryParse).whereType<int>().toList();
  int get index => _prefs.getInt(_kIndex) ?? 0;
  int get positionMs => _prefs.getInt(_kPos) ?? 0;
  String? get source => _prefs.getString(_kSource);

  /// Hand-added flags, one per saved queue entry (all false if missing).
  List<bool> get manual {
    final raw = _prefs.getString(_kManual) ?? '';
    final n = queue.length;
    return raw.length == n ? [for (var i = 0; i < n; i++) raw[i] == '1'] : List.filled(n, false);
  }

  /// Saves the resume point. A long queue keeps a window around the playing
  /// song (up to 100 played before it), so the right song comes back. The
  /// queue is only rewritten when it changed.
  void save({required List<int> queue, required int index, required int positionMs, List<bool>? manual, String? source}) {
    final start = resumeWindowStart(queue.length, index, max: maxQueue);
    final end = (start + maxQueue).clamp(0, queue.length);
    final q = queue.sublist(start, end);
    if (!_sameIds(q, _lastQueue)) {
      _lastQueue = List.of(q);
      _prefs.setStringList(_kQueue, [for (final id in q) '$id']);
    }
    final flags = manual != null && manual.length == queue.length ? manual.sublist(start, end) : List.filled(q.length, false);
    final encoded = flags.map((m) => m ? '1' : '0').join();
    if (_prefs.getString(_kManual) != encoded) _prefs.setString(_kManual, encoded);
    if (source == null) {
      if (_prefs.containsKey(_kSource)) _prefs.remove(_kSource);
    } else if (_prefs.getString(_kSource) != source) {
      _prefs.setString(_kSource, source);
    }
    final i = (index - start).clamp(0, q.isEmpty ? 0 : q.length - 1);
    if (_prefs.getInt(_kIndex) != i) _prefs.setInt(_kIndex, i);
    if (_prefs.getInt(_kPos) != positionMs) _prefs.setInt(_kPos, positionMs);
  }

  /// One-time move of the resume point from the old settings blob.
  void migrateFrom(AppSettings s) {
    if (_prefs.containsKey(_kQueue) || s.lastQueue.isEmpty) return;
    save(queue: s.lastQueue, index: s.lastIndex, positionMs: s.lastPositionMs);
  }

  static bool _sameIds(List<int> a, List<int>? b) {
    if (b == null || a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

final resumeStoreProvider = Provider<ResumeStore>((ref) => ResumeStore(ref.watch(prefsProvider)));
