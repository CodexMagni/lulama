import 'dart:math' as math;

import '../../data/models/track.dart';
import 'album_insights.dart';

/// LULAMA Discover: find your own music again. Plain rules over play counts,
/// likes, dates and tags already on the phone. No internet, no AI.

const _day = Duration(days: 1);

/// Songs you used to enjoy (2+ plays or liked) but haven't played in 90 days.
/// Most-loved first.
List<Track> forgottenGems(List<Track> tracks, {DateTime? now, int days = 90}) {
  final cutoff = (now ?? DateTime.now()).subtract(_day * days).millisecondsSinceEpoch;
  return tracks
      .where((t) => (t.playCount >= 2 || t.liked) && t.lastPlayedMs != null && t.lastPlayedMs! < cutoff)
      .toList()
    ..sort((a, b) => _love(b).compareTo(_love(a)));
}

int _love(Track t) => t.playCount + (t.liked ? 5 : 0);

/// Songs you keep coming back to but never pressed the heart on.
/// Needs at least [minPlays] plays; most played first.
List<Track> hiddenFavourites(List<Track> tracks, {int minPlays = 5}) =>
    tracks.where((t) => !t.liked && t.playCount >= minPlays).toList()..sort((a, b) => b.playCount.compareTo(a.playCount));

/// The artists you play most, by total plays (most first).
List<String> topArtists(List<Track> tracks, {int count = 5}) {
  final plays = <String, int>{};
  for (final t in tracks) {
    if (t.artist == 'Unknown artist') continue;
    plays[t.artist] = (plays[t.artist] ?? 0) + t.playCount;
  }
  final names = plays.keys.where((a) => plays[a]! > 0).toList()..sort((a, b) => plays[b]!.compareTo(plays[a]!));
  return names.take(count).toList();
}

/// Less-played songs (0–1 plays) by your most played artists.
List<Track> deepCuts(List<Track> tracks, {int artists = 5}) {
  final top = topArtists(tracks, count: artists);
  final rank = {for (var i = 0; i < top.length; i++) top[i]: i};
  return tracks.where((t) => rank.containsKey(t.artist) && t.playCount <= 1).toList()
    ..sort((a, b) {
      final c = rank[a.artist]!.compareTo(rank[b.artist]!);
      return c != 0 ? c : a.playCount.compareTo(b.playCount);
    });
}

/// Albums you've started but not finished (some songs heard, not all).
/// Closest to complete first: the easiest ones to finish.
List<Album> albumsToFinish(List<Album> albums) {
  final started = albums.where((a) {
    if (a.tracks.length < 3) return false; // singles aren't "albums to finish"
    final c = albumCompletion(a);
    return c > 0 && c < 1;
  }).toList();
  started.sort((a, b) => albumCompletion(b).compareTo(albumCompletion(a)));
  return started;
}

/// "1990s"-style decade label for a year, or null when unknown.
String? decadeOf(int year) => year >= 1900 && year < 2100 ? '${year ~/ 10 * 10}s' : null;

/// Songs grouped by release decade, oldest first.
Map<String, List<Track>> byDecade(List<Track> tracks) {
  final out = <String, List<Track>>{};
  for (final t in tracks) {
    final d = decadeOf(t.year);
    if (d != null) (out[d] ??= []).add(t);
  }
  final keys = out.keys.toList()..sort();
  return {for (final k in keys) k: out[k]!};
}

/// Songs grouped by genre tag (case-insensitive), biggest genre first.
Map<String, List<Track>> byGenre(List<Track> tracks) {
  final out = <String, List<Track>>{};
  final names = <String, String>{};
  for (final t in tracks) {
    final g = t.genre?.trim();
    if (g == null || g.isEmpty) continue;
    final key = g.toLowerCase();
    names[key] ??= g;
    (out[key] ??= []).add(t);
  }
  final keys = out.keys.toList()..sort((a, b) => out[b]!.length.compareTo(out[a]!.length));
  return {for (final k in keys) names[k]!: out[k]!};
}

// ── Listening Roulette ──────────────────────────────────────────────────────

enum RouletteSlice { randomSong, forgottenFavourite, randomAlbum, neverPlayed, favouriteArtist, randomDecade, randomGenre }

extension RouletteSliceLabel on RouletteSlice {
  String get label => switch (this) {
        RouletteSlice.randomSong => 'Random song',
        RouletteSlice.forgottenFavourite => 'Forgotten favourite',
        RouletteSlice.randomAlbum => 'Random album',
        RouletteSlice.neverPlayed => 'Never played',
        RouletteSlice.favouriteArtist => 'Favourite artist',
        RouletteSlice.randomDecade => 'Random decade',
        RouletteSlice.randomGenre => 'Random genre',
      };
}

/// What the wheel landed on, ready to play.
class RouletteResult {
  const RouletteResult({required this.slice, required this.title, required this.subtitle, required this.tracks, this.album});
  final RouletteSlice slice;
  final String title;
  final String subtitle;

  /// Queue to play, first song first.
  final List<Track> tracks;

  /// Set when the wheel picked a whole album (played in full-album mode).
  final Album? album;
}

/// Slices that have something to offer in this library (the wheel only
/// shows these, so a spin never lands on nothing).
List<RouletteSlice> availableSlices(List<Track> tracks, List<Album> albums, {DateTime? now}) => [
      if (tracks.isNotEmpty) RouletteSlice.randomSong,
      if (forgottenGems(tracks, now: now, days: 30).isNotEmpty) RouletteSlice.forgottenFavourite,
      if (albums.any((a) => a.tracks.length >= 3)) RouletteSlice.randomAlbum,
      if (tracks.any((t) => t.playCount == 0)) RouletteSlice.neverPlayed,
      if (topArtists(tracks, count: 1).isNotEmpty) RouletteSlice.favouriteArtist,
      if (byDecade(tracks).length >= 2) RouletteSlice.randomDecade,
      if (byGenre(tracks).length >= 2) RouletteSlice.randomGenre,
    ];

/// Picks something for [slice]. Returns null only if the slice is empty.
RouletteResult? spinSlice(
  RouletteSlice slice,
  List<Track> tracks,
  List<Album> albums, {
  DateTime? now,
  math.Random? rng,
}) {
  final random = rng ?? math.Random();
  T pick<T>(List<T> l) => l[random.nextInt(l.length)];
  List<Track> shuffled(Iterable<Track> l, [int max = 25]) => (l.toList()..shuffle(random)).take(max).toList();

  switch (slice) {
    case RouletteSlice.randomSong:
      if (tracks.isEmpty) return null;
      final t = pick(tracks);
      return RouletteResult(slice: slice, title: t.title, subtitle: t.artist, tracks: [t, ...shuffled(tracks.where((x) => x != t), 24)]);
    case RouletteSlice.forgottenFavourite:
      final gems = forgottenGems(tracks, now: now, days: 30);
      if (gems.isEmpty) return null;
      final t = pick(gems.take(30).toList());
      final last = DateTime.fromMillisecondsSinceEpoch(t.lastPlayedMs!);
      return RouletteResult(
        slice: slice,
        title: t.title,
        subtitle: '${t.artist} · last played ${agoLabel(last, now: now)}',
        tracks: [t, ...shuffled(gems.where((x) => x != t), 19)],
      );
    case RouletteSlice.randomAlbum:
      final full = albums.where((a) => a.tracks.length >= 3).toList();
      if (full.isEmpty) return null;
      final a = pick(full);
      return RouletteResult(
        slice: slice,
        title: a.title,
        subtitle: '${a.artist}${a.year > 0 ? ' · ${a.year}' : ''} · ${a.tracks.length} songs',
        tracks: a.tracks,
        album: a,
      );
    case RouletteSlice.neverPlayed:
      final fresh = tracks.where((t) => t.playCount == 0).toList();
      if (fresh.isEmpty) return null;
      final t = pick(fresh);
      return RouletteResult(slice: slice, title: t.title, subtitle: '${t.artist} · first listen', tracks: [t, ...shuffled(fresh.where((x) => x != t), 19)]);
    case RouletteSlice.favouriteArtist:
      final top = topArtists(tracks, count: 5);
      if (top.isEmpty) return null;
      final artist = pick(top);
      final songs = shuffled(tracks.where((t) => t.artist == artist), 40);
      return RouletteResult(slice: slice, title: artist, subtitle: '${songs.length} songs, shuffled', tracks: songs);
    case RouletteSlice.randomDecade:
      final decades = byDecade(tracks);
      if (decades.isEmpty) return null;
      final d = pick(decades.keys.toList());
      final songs = shuffled(decades[d]!, 30);
      return RouletteResult(slice: slice, title: 'The $d', subtitle: '${decades[d]!.length} songs from the $d', tracks: songs);
    case RouletteSlice.randomGenre:
      final genres = byGenre(tracks);
      if (genres.isEmpty) return null;
      final g = pick(genres.keys.toList());
      final songs = shuffled(genres[g]!, 30);
      return RouletteResult(slice: slice, title: g, subtitle: '${genres[g]!.length} songs', tracks: songs);
  }
}
