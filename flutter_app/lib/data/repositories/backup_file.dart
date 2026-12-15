import 'dart:convert';

import 'settings_repository.dart';

/// A LULAMA backup that has been read and checked in full, before anything
/// on the phone is replaced.
class ParsedBackup {
  const ParsedBackup({required this.db, required this.settings, this.created});

  final Map<String, Object?> db;
  final AppSettings settings;
  final DateTime? created;

  int _rows(String table) => db[table] is List ? (db[table]! as List).length : 0;

  int get playlists => _rows('playlists');
  int get lyrics => _rows('lyrics');
  int get listens => _rows('play_history');

  /// What will be restored, for the confirmation sheet.
  String get summary {
    String n(int c, String one, String many) => '$c ${c == 1 ? one : many}';
    return [n(playlists, 'playlist', 'playlists'), n(lyrics, 'song with lyrics', 'songs with lyrics'), n(listens, 'listen', 'listens'), 'settings'].join(' · ');
  }
}

/// Reads [raw] (the backup file's text). Throws a [FormatException] with a
/// message fit to show the user if it isn't a complete LULAMA backup.
ParsedBackup parseBackup(String raw) {
  final Object? data;
  try {
    data = jsonDecode(raw);
  } on FormatException {
    throw const FormatException("That file isn't a LULAMA backup (it can't be read).");
  }
  if (data is! Map || data['lulama_backup'] != 1) {
    throw const FormatException("That file isn't a LULAMA backup.");
  }
  final db = data['db'];
  final settings = data['settings'];
  if (db is! Map || settings is! Map) {
    throw const FormatException('That backup is incomplete, so nothing was changed.');
  }
  for (final rows in db.values) {
    if (rows != null && (rows is! List || rows.any((r) => r is! Map))) {
      throw const FormatException('That backup is damaged, so nothing was changed.');
    }
  }
  final AppSettings parsed;
  try {
    parsed = AppSettings.fromJson(Map<String, dynamic>.from(settings));
  } catch (_) {
    throw const FormatException('That backup is damaged, so nothing was changed.');
  }
  return ParsedBackup(
    db: Map<String, Object?>.from(db),
    settings: parsed,
    created: DateTime.tryParse('${data['created']}'),
  );
}
