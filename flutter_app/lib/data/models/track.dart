/// A song on the phone. Built from MediaStore (Android), MPMediaQuery (iOS)
/// or an imported file. Play stats and tag edits are merged in by the repo.
class Track {
  const Track({
    required this.id,
    required this.uri,
    required this.title,
    required this.artist,
    required this.album,
    required this.albumId,
    required this.durationMs,
    this.path,
    this.trackNo = 0,
    this.year = 0,
    this.dateAddedSec = 0,
    this.modifiedSec = 0,
    this.genre,
    this.mime = '',
    this.sizeBytes = 0,
    this.playCount = 0,
    this.lastPlayedMs,
    this.liked = false,
  });

  final int id;
  final String uri;
  final String? path;
  final String title;
  final String artist;
  final String album;
  final int albumId;
  final int durationMs;
  final int trackNo;
  final int year;
  final int dateAddedSec;

  /// When the file last changed (MediaStore DATE_MODIFIED, seconds).
  /// A rescan only rewrites songs whose value moved.
  final int modifiedSec;
  final String? genre;
  final String mime;
  final int sizeBytes;
  final int playCount;
  final int? lastPlayedMs;
  final bool liked;

  Duration get duration => Duration(milliseconds: durationMs);

  /// Disc number (1 when the file doesn't say).
  int get disc => trackNo >= 1000 ? trackNo ~/ 1000 : 1;

  /// Track number on its disc (0 = unknown).
  int get number => trackNo % 1000;

  /// Short format badge: MP3, FLAC, WAV, AAC, OGG…
  String get format {
    final m = mime.toLowerCase();
    final p = (path ?? uri).toLowerCase();
    if (m.contains('flac') || p.endsWith('.flac')) return 'FLAC';
    if (m.contains('wav') || p.endsWith('.wav')) return 'WAV';
    if (m.contains('ogg') || m.contains('vorbis') || p.endsWith('.ogg') || p.endsWith('.opus')) return 'OGG';
    if (m.contains('mp4') || m.contains('aac') || p.endsWith('.m4a') || p.endsWith('.aac')) return 'AAC';
    if (m.contains('mpeg') || p.endsWith('.mp3')) return 'MP3';
    return m.isEmpty ? 'AUDIO' : m.split('/').last.toUpperCase();
  }

  bool get isLossless => format == 'FLAC' || format == 'WAV';

  Track copyWith({
    String? title,
    String? artist,
    String? album,
    int? playCount,
    int? lastPlayedMs,
    bool? liked,
  }) =>
      Track(
        id: id,
        uri: uri,
        path: path,
        title: title ?? this.title,
        artist: artist ?? this.artist,
        album: album ?? this.album,
        albumId: albumId,
        durationMs: durationMs,
        trackNo: trackNo,
        year: year,
        dateAddedSec: dateAddedSec,
        modifiedSec: modifiedSec,
        genre: genre,
        mime: mime,
        sizeBytes: sizeBytes,
        playCount: playCount ?? this.playCount,
        lastPlayedMs: lastPlayedMs ?? this.lastPlayedMs,
        liked: liked ?? this.liked,
      );

  Map<String, Object?> toRow() => {
        'id': id,
        'uri': uri,
        'path': path,
        'title': title,
        'artist': artist,
        'album': album,
        'album_id': albumId,
        'duration_ms': durationMs,
        'track_no': trackNo,
        'year': year,
        'date_added': dateAddedSec,
        'modified': modifiedSec,
        'genre': genre,
        'mime': mime,
        'size': sizeBytes,
      };

  static Track fromRow(Map<String, Object?> r) => Track(
        id: r['id'] as int,
        uri: r['uri'] as String,
        path: r['path'] as String?,
        title: (r['t_title'] ?? r['title']) as String,
        artist: (r['t_artist'] ?? r['artist']) as String,
        album: (r['t_album'] ?? r['album']) as String,
        albumId: r['album_id'] as int,
        durationMs: r['duration_ms'] as int,
        trackNo: (r['track_no'] as int?) ?? 0,
        year: (r['year'] as int?) ?? 0,
        dateAddedSec: (r['date_added'] as int?) ?? 0,
        modifiedSec: (r['modified'] as int?) ?? 0,
        genre: r['genre'] as String?,
        mime: (r['mime'] as String?) ?? '',
        sizeBytes: (r['size'] as int?) ?? 0,
        playCount: (r['play_count'] as int?) ?? 0,
        lastPlayedMs: r['last_played'] as int?,
        liked: ((r['liked'] as int?) ?? 0) == 1,
      );

  /// Builds a track from the native scanner's map.
  static Track fromScan(Map<dynamic, dynamic> m) {
    String clean(Object? v, String fallback) {
      final s = (v as String?)?.trim() ?? '';
      if (s.isEmpty || s == '<unknown>') return fallback;
      return s;
    }

    return Track(
      id: (m['id'] as num).toInt(),
      uri: m['uri'] as String,
      path: m['path'] as String?,
      title: clean(m['title'], 'Untitled'),
      artist: clean(m['artist'], 'Unknown artist'),
      album: clean(m['album'], 'Unknown album'),
      albumId: (m['albumId'] as num?)?.toInt() ?? 0,
      durationMs: (m['duration'] as num?)?.toInt() ?? 0,
      // MediaStore packs the disc into the thousands: disc 2, track 3 = 2003.
      // Kept whole so albums can be split into discs; see [disc] / [number].
      trackNo: (m['track'] as num?)?.toInt() ?? 0,
      year: (m['year'] as num?)?.toInt() ?? 0,
      dateAddedSec: (m['dateAdded'] as num?)?.toInt() ?? 0,
      modifiedSec: (m['dateModified'] as num?)?.toInt() ?? 0,
      genre: (m['genre'] as String?)?.trim().isEmpty ?? true ? null : (m['genre'] as String).trim(),
      mime: (m['mime'] as String?) ?? '',
      sizeBytes: (m['size'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  bool operator ==(Object other) => other is Track && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

class Album {
  Album({required this.id, required this.title, required this.artist, required this.tracks});
  final int id;
  final String title;
  final String artist;
  final List<Track> tracks;

  int get totalMs => tracks.fold(0, (a, t) => a + t.durationMs);
  int get year => tracks.map((t) => t.year).fold(0, (a, b) => b > a ? b : a);
  bool get neverPlayed => tracks.every((t) => t.playCount == 0);
  Track get cover => tracks.first;
}

class Artist {
  Artist({required this.name, required this.tracks});
  final String name;
  final List<Track> tracks;
  int get plays => tracks.fold(0, (a, t) => a + t.playCount);
  Track get cover => tracks.first;
}

class Playlist {
  const Playlist({required this.id, required this.name, required this.trackIds, this.liked = false});
  final int id;
  final String name;
  final List<int> trackIds;
  final bool liked;

  Playlist copyWith({String? name, List<int>? trackIds, bool? liked}) => Playlist(
        id: id,
        name: name ?? this.name,
        trackIds: trackIds ?? this.trackIds,
        liked: liked ?? this.liked,
      );
}

class LyricLine {
  const LyricLine(this.time, this.text);
  final Duration time;
  final String text;
}
