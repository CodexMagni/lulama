import '../../data/models/track.dart';

/// Album facts worked out from the files on the phone and your listening.
/// Plain rules, no internet: descriptions come only from local tags.

/// Songs grouped by disc, in disc order. One entry for single-disc albums.
List<(int, List<Track>)> discsOf(Album a) {
  final byDisc = <int, List<Track>>{};
  for (final t in a.tracks) {
    (byDisc[t.disc] ??= []).add(t);
  }
  final keys = byDisc.keys.toList()..sort();
  return [for (final k in keys) (k, byDisc[k]!)];
}

/// Share of the album's songs you have played at least once (0..1).
double albumCompletion(Album a) {
  if (a.tracks.isEmpty) return 0;
  return a.tracks.where((t) => t.playCount > 0).length / a.tracks.length;
}

/// A short description from the album's own tags, e.g.
/// "Released 2019 · Jazz · 12 songs, 48 minutes on 2 discs. Lossless FLAC.
/// Featuring Ama and Sipho."
String albumDescription(Album a) {
  final parts = <String>[];
  final head = <String>[
    if (a.year > 0) 'Released ${a.year}',
    ..._topGenres(a),
  ];
  final mins = (a.totalMs / 60000).round();
  final discs = discsOf(a).length;
  final size = '${a.tracks.length} song${a.tracks.length == 1 ? '' : 's'}, $mins minute${mins == 1 ? '' : 's'}'
      '${discs > 1 ? ' on $discs discs' : ''}';
  parts.add([...head, size].join(' · '));

  final formats = {for (final t in a.tracks) if (t.format != 'AUDIO') t.format}; // AUDIO = unknown
  if (formats.length == 1) {
    final f = formats.single;
    parts.add(a.tracks.first.isLossless ? 'Lossless $f' : f);
  } else if (formats.isNotEmpty) {
    parts.add('Mixed formats: ${(formats.toList()..sort()).join(', ')}');
  }

  final guests = <String>{
    for (final t in a.tracks)
      if (t.artist != a.artist && t.artist != 'Unknown artist') t.artist,
  }.toList();
  if (a.artist != 'Various artists' && guests.isNotEmpty) {
    parts.add('Featuring ${_joinNames(guests.take(3).toList())}${guests.length > 3 ? ' and others' : ''}');
  }
  return '${parts.join('. ')}.';
}

List<String> _topGenres(Album a) {
  final counts = <String, int>{};
  for (final t in a.tracks) {
    final g = t.genre?.trim();
    if (g != null && g.isNotEmpty) counts[g] = (counts[g] ?? 0) + 1;
  }
  final sorted = counts.keys.toList()..sort((x, y) => counts[y]!.compareTo(counts[x]!));
  return sorted.take(2).toList();
}

String _joinNames(List<String> n) =>
    n.length <= 1 ? n.join() : '${n.sublist(0, n.length - 1).join(', ')} and ${n.last}';

/// Your history with one album.
class AlbumHistory {
  const AlbumHistory({
    required this.listenedSeconds,
    required this.plays,
    required this.songsHeard,
    required this.totalSongs,
    this.lastPlayed,
    this.favouriteTrack,
  });

  final int listenedSeconds;
  final int plays;
  final int songsHeard;
  final int totalSongs;
  final DateTime? lastPlayed;

  /// Most played song on the album (null if nothing played).
  final Track? favouriteTrack;

  bool get isEmpty => plays == 0 && listenedSeconds == 0;
}

/// [secondsByTrack] is all-time listening time per track id.
AlbumHistory albumHistory(Album a, Map<int, int> secondsByTrack) {
  var secs = 0;
  var plays = 0;
  var last = 0;
  Track? fav;
  for (final t in a.tracks) {
    secs += secondsByTrack[t.id] ?? 0;
    plays += t.playCount;
    if ((t.lastPlayedMs ?? 0) > last) last = t.lastPlayedMs!;
    if (t.playCount > 0 && (fav == null || t.playCount > fav.playCount)) fav = t;
  }
  return AlbumHistory(
    listenedSeconds: secs,
    plays: plays,
    songsHeard: a.tracks.where((t) => t.playCount > 0).length,
    totalSongs: a.tracks.length,
    lastPlayed: last == 0 ? null : DateTime.fromMillisecondsSinceEpoch(last),
    favouriteTrack: fav,
  );
}

/// "today", "yesterday", "3 days ago", "2 weeks ago", "5 months ago".
String agoLabel(DateTime when, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final days = DateTime(n.year, n.month, n.day).difference(DateTime(when.year, when.month, when.day)).inDays;
  if (days <= 0) return 'today';
  if (days == 1) return 'yesterday';
  if (days < 14) return '$days days ago';
  if (days < 60) return '${days ~/ 7} weeks ago';
  if (days < 730) return '${days ~/ 30} months ago';
  return '${days ~/ 365} years ago';
}

/// "2 h 14 min", "38 min", "under a minute".
String listenTimeLabel(int seconds) {
  if (seconds < 60) return 'under a minute';
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  return h > 0 ? '$h h $m min' : '$m min';
}
