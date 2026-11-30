import 'dart:math' as math;

import '../../data/models/track.dart';

/// Smart Mix: a generated queue built only from what's on the phone and how
/// you listen to it. Plain rules, no AI, nothing leaves the device.
///
/// Four pools, blended in a repeating pattern so the mix feels varied:
/// - favourites  · liked songs, most played, most listened in the last 30 days
/// - artists     · other songs by the artists you play most
/// - discovery   · songs you have never played
/// - rediscover  · songs you played before but not in the last 30 days
///
/// Rules: no duplicates, and the same artist is not played twice in a row
/// when the pools allow it. Empty pools are skipped, so a new library gets a
/// mix of mostly discovery and a long-time library mostly favourites.
enum MixSource { favourite, artist, discovery, rediscover }

class SmartMix {
  const SmartMix(this.tracks, this.sources);
  final List<Track> tracks;

  /// Why each song is in the mix (same order as [tracks]).
  final List<MixSource> sources;

  bool get isEmpty => tracks.isEmpty;
}

/// Pattern per 10 songs: 4 favourites, 3 by favourite artists, 2 new, 1 rediscover.
const _pattern = [
  MixSource.favourite,
  MixSource.artist,
  MixSource.discovery,
  MixSource.favourite,
  MixSource.artist,
  MixSource.rediscover,
  MixSource.favourite,
  MixSource.discovery,
  MixSource.artist,
  MixSource.favourite,
];

SmartMix buildSmartMix({
  required List<Track> tracks,
  Map<int, int> recentSeconds = const {},
  int length = 50,
  DateTime? now,
  math.Random? rng,
}) {
  if (tracks.isEmpty || length <= 0) return const SmartMix([], []);
  final random = rng ?? math.Random();
  final cutoff = (now ?? DateTime.now()).subtract(const Duration(days: 30)).millisecondsSinceEpoch;
  bool playedRecently(Track t) => (t.lastPlayedMs ?? 0) >= cutoff;

  // Favourite score: likes count most, then recent listening, then plays.
  double score(Track t) =>
      (t.liked ? 50 : 0) + (recentSeconds[t.id] ?? 0) / 60 + t.playCount * 2 + (playedRecently(t) ? 10 : 0);

  final favourites = tracks.where((t) => t.liked || t.playCount > 0 || (recentSeconds[t.id] ?? 0) > 0).toList()
    ..sort((a, b) => score(b).compareTo(score(a)));
  // Top of the list, lightly shuffled so each mix isn't identical.
  final favPool = _shuffleTop(favourites.take(math.max(length, 60)).toList(), random);

  // Favourite artists: rank by the sum of their songs' scores.
  final artistScore = <String, double>{};
  for (final t in favourites) {
    artistScore[t.artist] = (artistScore[t.artist] ?? 0) + score(t);
  }
  final topArtists = (artistScore.keys.toList()..sort((a, b) => artistScore[b]!.compareTo(artistScore[a]!)))
      .where((a) => a != 'Unknown artist')
      .take(8)
      .toSet();
  final artistPool = tracks.where((t) => topArtists.contains(t.artist)).toList()..shuffle(random);

  final discoveryPool = tracks.where((t) => t.playCount == 0 && !t.liked).toList()..shuffle(random);

  final rediscoverPool = tracks.where((t) => t.playCount > 0 && !playedRecently(t)).toList()
    ..sort((a, b) => b.playCount.compareTo(a.playCount));
  final rediscover = _shuffleTop(rediscoverPool, random);

  final pools = {
    MixSource.favourite: favPool,
    MixSource.artist: artistPool,
    MixSource.discovery: discoveryPool,
    MixSource.rediscover: rediscover,
  };

  final out = <Track>[];
  final why = <MixSource>[];
  final used = <int>{};
  final target = math.min(length, tracks.length);
  var step = 0;
  var misses = 0;

  // Take the first unused song from [pool], preferring a different artist
  // from the previous song.
  Track? take(List<Track> pool) {
    final last = out.isEmpty ? null : out.last.artist;
    int? fallback;
    for (var i = 0; i < pool.length; i++) {
      final t = pool[i];
      if (used.contains(t.id)) continue;
      if (t.artist != last) return pool.removeAt(i);
      fallback ??= i;
    }
    return fallback == null ? null : pool.removeAt(fallback);
  }

  while (out.length < target && misses < _pattern.length) {
    final source = _pattern[step % _pattern.length];
    step++;
    final t = take(pools[source]!);
    if (t == null) {
      misses++;
      continue;
    }
    misses = 0;
    used.add(t.id);
    out.add(t);
    why.add(source);
  }

  // Pools ran dry (small library): top up with anything not yet used.
  if (out.length < target) {
    final rest = tracks.where((t) => !used.contains(t.id)).toList()..shuffle(random);
    for (final t in rest.take(target - out.length)) {
      out.add(t);
      why.add(MixSource.discovery);
    }
  }
  return SmartMix(out, why);
}

/// Shuffles within windows of 8, so better-ranked songs still come first
/// but each mix comes out a little different.
List<Track> _shuffleTop(List<Track> ranked, math.Random random) {
  final out = <Track>[];
  for (var i = 0; i < ranked.length; i += 8) {
    out.addAll(ranked.sublist(i, math.min(i + 8, ranked.length))..shuffle(random));
  }
  return out;
}
