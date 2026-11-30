import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'settings_repository.dart';

/// Where playback resumes after a restart: the queue, index and position.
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

  /// Upper bound on remembered queue length.
  static const maxQueue = 500;

  List<int>? _lastQueue;

  List<int> get queue => (_prefs.getStringList(_kQueue) ?? const []).map(int.tryParse).whereType<int>().toList();
  int get index => _prefs.getInt(_kIndex) ?? 0;
  int get positionMs => _prefs.getInt(_kPos) ?? 0;

  /// Saves the resume point. The queue is only rewritten when it changed.
  void save({required List<int> queue, required int index, required int positionMs}) {
    final q = queue.length > maxQueue ? queue.sublist(0, maxQueue) : queue;
    if (!_sameIds(q, _lastQueue)) {
      _lastQueue = List.of(q);
      _prefs.setStringList(_kQueue, [for (final id in q) '$id']);
    }
    final i = index.clamp(0, maxQueue - 1);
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
