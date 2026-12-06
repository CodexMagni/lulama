import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/play_event.dart';
import '../models/track.dart';

/// Local SQLite store: library, play stats, playlists, palettes, lyrics,
/// listening log. Nothing leaves the phone.
class LulamaDb {
  LulamaDb._(this.db);
  final Database db;

  static Future<LulamaDb> open() async {
    final dir = await getDatabasesPath();
    final db = await openDatabase(
      p.join(dir, 'lulama.db'),
      version: 3,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, _) async {
        final b = db.batch();
        b.execute('''CREATE TABLE tracks(
          id INTEGER PRIMARY KEY, uri TEXT NOT NULL, path TEXT, title TEXT NOT NULL,
          artist TEXT NOT NULL, album TEXT NOT NULL, album_id INTEGER NOT NULL,
          duration_ms INTEGER NOT NULL, track_no INTEGER, year INTEGER, date_added INTEGER,
          genre TEXT, mime TEXT, size INTEGER, source TEXT NOT NULL DEFAULT 'media',
          modified INTEGER NOT NULL DEFAULT 0)''');
        // Stats live apart from tracks so a rescan never wipes them.
        b.execute('''CREATE TABLE stats(
          track_id INTEGER PRIMARY KEY, play_count INTEGER NOT NULL DEFAULT 0,
          last_played INTEGER, liked INTEGER NOT NULL DEFAULT 0)''');
        b.execute('''CREATE TABLE tag_edits(
          track_id INTEGER PRIMARY KEY, t_title TEXT, t_artist TEXT, t_album TEXT)''');
        b.execute('''CREATE TABLE playlists(
          id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, created INTEGER NOT NULL,
          liked INTEGER NOT NULL DEFAULT 0, sort INTEGER NOT NULL DEFAULT 0)''');
        b.execute('''CREATE TABLE playlist_items(
          playlist_id INTEGER NOT NULL REFERENCES playlists(id) ON DELETE CASCADE,
          track_id INTEGER NOT NULL, pos INTEGER NOT NULL)''');
        b.execute('CREATE INDEX pi_pl ON playlist_items(playlist_id, pos)');
        b.execute('''CREATE TABLE palettes(
          album_id INTEGER PRIMARY KEY, dominant INTEGER, vibrant INTEGER, dark INTEGER)''');
        b.execute('''CREATE TABLE lyrics(track_id INTEGER PRIMARY KEY, lrc TEXT NOT NULL, source TEXT)''');
        b.execute('''CREATE TABLE listen_log(
          track_id INTEGER NOT NULL, day TEXT NOT NULL, seconds INTEGER NOT NULL,
          PRIMARY KEY(track_id, day))''');
        _indexes(b);
        _history(b);
        await b.commit(noResult: true);
      },
      // Version 2: when each file last changed (for quick rescans) and
      // indexes. Adds to the existing tables; no data is touched.
      onUpgrade: (db, from, to) async {
        final b = db.batch();
        if (from < 2) {
          b.execute('ALTER TABLE tracks ADD COLUMN modified INTEGER NOT NULL DEFAULT 0');
          _indexes(b);
        }
        // Version 3: play history (each play with its time), for Up Next
        // history, stats, "On this day" and the yearly recap.
        if (from < 3) _history(b);
        await b.commit(noResult: true);
      },
    );
    return LulamaDb._(db);
  }

  static void _history(Batch b) {
    b.execute('''CREATE TABLE IF NOT EXISTS play_history(
      id INTEGER PRIMARY KEY AUTOINCREMENT, track_id INTEGER NOT NULL,
      started INTEGER NOT NULL, listened_ms INTEGER NOT NULL, completed INTEGER NOT NULL)''');
    b.execute('CREATE INDEX IF NOT EXISTS history_started ON play_history(started)');
  }

  /// How long play history is kept: a little over two years, enough for
  /// "On this day" last year and a full yearly recap.
  static const historyDays = 800;

  Future<void> addPlay(PlayEvent e) async {
    await db.insert('play_history', e.toRow());
    // Trim now and then (about one insert in 50), not every time.
    if (e.startedMs % 50 == 0) {
      final cutoff = e.startedMs - const Duration(days: historyDays).inMilliseconds;
      await db.delete('play_history', where: 'started < ?', whereArgs: [cutoff]);
    }
  }

  /// Plays from [fromMs] (inclusive) to [toMs] (exclusive), oldest first.
  Future<List<PlayEvent>> playsBetween(int fromMs, int toMs) async {
    final rows = await db.query('play_history', where: 'started >= ? AND started < ?', whereArgs: [fromMs, toMs], orderBy: 'started');
    return rows.map(PlayEvent.fromRow).toList(growable: false);
  }

  /// Lookups used by album pages, sorting, Home's sections and rescans.
  static void _indexes(Batch b) {
    b.execute('CREATE INDEX IF NOT EXISTS tracks_album ON tracks(album_id)');
    b.execute('CREATE INDEX IF NOT EXISTS tracks_artist ON tracks(artist)');
    b.execute('CREATE INDEX IF NOT EXISTS tracks_source ON tracks(source)');
    b.execute('CREATE INDEX IF NOT EXISTS stats_last_played ON stats(last_played)');
    b.execute('CREATE INDEX IF NOT EXISTS stats_liked ON stats(liked)');
  }

  static const _trackSelect = '''
    SELECT t.*, s.play_count, s.last_played, s.liked, e.t_title, e.t_artist, e.t_album
    FROM tracks t
    LEFT JOIN stats s ON s.track_id = t.id
    LEFT JOIN tag_edits e ON e.track_id = t.id''';

  Future<List<Track>> allTracks() async {
    final rows = await db.rawQuery(_trackSelect);
    return rows.map(Track.fromRow).toList(growable: false);
  }

  /// Only the given songs, in the given order (missing ids are skipped).
  /// Used at start-up to restore the queue without loading the whole library.
  Future<List<Track>> tracksByIds(List<int> ids) async {
    if (ids.isEmpty) return const [];
    final found = <int, Track>{};
    // SQLite caps bound parameters; 500 per query is well under the limit.
    for (var i = 0; i < ids.length; i += 500) {
      final chunk = ids.sublist(i, i + 500 > ids.length ? ids.length : i + 500);
      final rows = await db.rawQuery('$_trackSelect WHERE t.id IN (${List.filled(chunk.length, '?').join(',')})', chunk);
      for (final r in rows) {
        final t = Track.fromRow(r);
        found[t.id] = t;
      }
    }
    return [for (final id in ids) ?found[id]];
  }

  /// Scanned songs as last stored, raw (no tag edits or stats), by id.
  Future<Map<int, Track>> storedScan() async {
    final rows = await db.rawQuery("SELECT * FROM tracks WHERE source = 'media'");
    return {for (final r in rows) r['id'] as int: Track.fromRow(r)};
  }

  /// Writes only what a rescan changed, in one transaction and one batch.
  Future<void> applyScan({required List<Track> upserts, required List<int> removedIds}) async {
    if (upserts.isEmpty && removedIds.isEmpty) return;
    await db.transaction((txn) async {
      final b = txn.batch();
      for (final id in removedIds) {
        b.delete('tracks', where: "id = ? AND source = 'media'", whereArgs: [id]);
      }
      for (final t in upserts) {
        b.insert('tracks', {...t.toRow(), 'source': 'media'}, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await b.commit(noResult: true);
    });
  }

  /// Several imported files in one transaction.
  Future<void> insertImportedAll(List<Track> tracks) async {
    if (tracks.isEmpty) return;
    await db.transaction((txn) async {
      final b = txn.batch();
      for (final t in tracks) {
        b.insert('tracks', {...t.toRow(), 'source': 'import'}, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await b.commit(noResult: true);
    });
  }

  Future<void> recordPlay(int trackId, int atMs) => db.rawInsert('''
      INSERT INTO stats(track_id, play_count, last_played) VALUES(?, 1, ?)
      ON CONFLICT(track_id) DO UPDATE SET play_count = play_count + 1, last_played = excluded.last_played''',
      [trackId, atMs]);

  Future<void> setLiked(int trackId, bool liked) => db.rawInsert('''
      INSERT INTO stats(track_id, liked) VALUES(?, ?)
      ON CONFLICT(track_id) DO UPDATE SET liked = excluded.liked''', [trackId, liked ? 1 : 0]);

  Future<void> addListenSeconds(int trackId, String day, int seconds) => db.rawInsert('''
      INSERT INTO listen_log(track_id, day, seconds) VALUES(?, ?, ?)
      ON CONFLICT(track_id, day) DO UPDATE SET seconds = seconds + excluded.seconds''', [trackId, day, seconds]);

  /// Adds several tracks' listening seconds in one batch.
  Future<void> addListenSecondsBatch(String day, Map<int, int> secondsByTrack) async {
    if (secondsByTrack.isEmpty) return;
    final b = db.batch();
    secondsByTrack.forEach((id, s) => b.rawInsert('''
      INSERT INTO listen_log(track_id, day, seconds) VALUES(?, ?, ?)
      ON CONFLICT(track_id, day) DO UPDATE SET seconds = seconds + excluded.seconds''', [id, day, s]));
    await b.commit(noResult: true);
  }

  /// (track id, day) pairs listened to since [fromDay], for Radio.
  Future<List<(int, String)>> listenDaysSince(String fromDay) async {
    final rows = await db.rawQuery('SELECT track_id, day FROM listen_log WHERE day >= ?', [fromDay]);
    return [for (final r in rows) (r['track_id'] as int, r['day'] as String)];
  }

  /// Seconds listened per track since [fromDay] (yyyy-MM-dd).
  Future<Map<int, int>> listenSecondsSince(String fromDay) async {
    final rows = await db.rawQuery(
        'SELECT track_id, SUM(seconds) s FROM listen_log WHERE day >= ? GROUP BY track_id', [fromDay]);
    return {for (final r in rows) r['track_id'] as int: (r['s'] as num).toInt()};
  }

  Future<void> saveTagEdit(int trackId, {String? title, String? artist, String? album}) => db.insert(
        'tag_edits',
        {'track_id': trackId, 't_title': title, 't_artist': artist, 't_album': album},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  // ── Palettes ──
  Future<List<int>?> palette(int albumId) async {
    final r = await db.query('palettes', where: 'album_id = ?', whereArgs: [albumId], limit: 1);
    if (r.isEmpty) return null;
    return [r.first['dominant'] as int, r.first['vibrant'] as int, r.first['dark'] as int];
  }

  Future<void> savePalette(int albumId, List<int> colors) => db.insert(
        'palettes',
        {'album_id': albumId, 'dominant': colors[0], 'vibrant': colors[1], 'dark': colors[2]},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  // ── Lyrics ──
  Future<String?> lyrics(int trackId) async {
    final r = await db.query('lyrics', where: 'track_id = ?', whereArgs: [trackId], limit: 1);
    return r.isEmpty ? null : r.first['lrc'] as String;
  }

  /// Every saved lyric, for searching inside lyrics.
  Future<Map<int, String>> allLyrics() async {
    final rows = await db.query('lyrics', columns: ['track_id', 'lrc']);
    return {for (final r in rows) r['track_id']! as int: r['lrc']! as String};
  }

  Future<String?> lyricsSource(int trackId) async {
    final r = await db.query('lyrics', columns: ['source'], where: 'track_id = ?', whereArgs: [trackId], limit: 1);
    return r.isEmpty ? null : r.first['source'] as String?;
  }

  Future<void> saveLyrics(int trackId, String lrc, String source) => db.insert(
        'lyrics',
        {'track_id': trackId, 'lrc': lrc, 'source': source},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  Future<void> deleteLyrics(int trackId) => db.delete('lyrics', where: 'track_id = ?', whereArgs: [trackId]);

  // ── Playlists ──
  Future<List<Playlist>> playlists() async {
    final pls = await db.query('playlists', orderBy: 'sort, created');
    final items = await db.query('playlist_items', orderBy: 'playlist_id, pos');
    final byPl = <int, List<int>>{};
    for (final i in items) {
      (byPl[i['playlist_id'] as int] ??= []).add(i['track_id'] as int);
    }
    return [
      for (final p in pls)
        Playlist(
          id: p['id'] as int,
          name: p['name'] as String,
          trackIds: byPl[p['id']] ?? const [],
          liked: (p['liked'] as int) == 1,
        ),
    ];
  }

  Future<int> createPlaylist(String name, [List<int> trackIds = const []]) async {
    final id = await db.insert('playlists', {'name': name, 'created': DateTime.now().millisecondsSinceEpoch});
    await setPlaylistTracks(id, trackIds);
    return id;
  }

  Future<void> renamePlaylist(int id, String name) =>
      db.update('playlists', {'name': name}, where: 'id = ?', whereArgs: [id]);

  Future<void> likePlaylist(int id, bool liked) =>
      db.update('playlists', {'liked': liked ? 1 : 0}, where: 'id = ?', whereArgs: [id]);

  Future<void> deletePlaylist(int id) => db.delete('playlists', where: 'id = ?', whereArgs: [id]);

  Future<void> setPlaylistTracks(int id, List<int> trackIds) => db.transaction((txn) async {
        await txn.delete('playlist_items', where: 'playlist_id = ?', whereArgs: [id]);
        final b = txn.batch();
        for (var i = 0; i < trackIds.length; i++) {
          b.insert('playlist_items', {'playlist_id': id, 'track_id': trackIds[i], 'pos': i});
        }
        await b.commit(noResult: true);
      });

  Future<void> reorderPlaylists(List<int> ids) => db.transaction((txn) async {
        for (var i = 0; i < ids.length; i++) {
          await txn.update('playlists', {'sort': i}, where: 'id = ?', whereArgs: [ids[i]]);
        }
      });

  // ── Backup ──
  Future<Map<String, Object?>> exportBackup() async => {
        'stats': await db.query('stats'),
        'tag_edits': await db.query('tag_edits'),
        'playlists': await db.query('playlists'),
        'playlist_items': await db.query('playlist_items'),
        'lyrics': await db.query('lyrics'),
        'listen_log': await db.query('listen_log'),
        'play_history': await db.query('play_history'),
      };

  Future<void> importBackup(Map<String, Object?> data) => db.transaction((txn) async {
        for (final table in ['stats', 'tag_edits', 'playlists', 'playlist_items', 'lyrics', 'listen_log', 'play_history']) {
          final rows = data[table];
          // Older backups have no play history: keep the phone's own.
          if (rows is! List) continue;
          await txn.delete(table);
          final b = txn.batch();
          for (final r in rows) {
            if (r is Map) b.insert(table, Map<String, Object?>.from(r), conflictAlgorithm: ConflictAlgorithm.replace);
          }
          await b.commit(noResult: true);
        }
      });
}
