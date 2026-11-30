import 'dart:math' as math;

import '../../data/models/track.dart';

/// Radio: an endless queue of songs like a chosen song or artist, picked from
/// the phone's own library. Plain rules, no AI, nothing leaves the device.
///
/// Each candidate gets a similarity score against the seed:
/// - same artist                       +5 (artist radio: the seed itself)
/// - artist you often play on the same days as the seed artist  +0..3
/// - same genre                        +3
/// - same album                        +1.5 (kept low so it isn't the album)
/// - released within 3 years           +1
/// - liked / played a lot              small bonus
/// Picks are drawn at random weighted by score from the best matches, so the
/// radio stays on-theme without always playing the same order.
class RadioSeed {
  const RadioSeed.song(Track this.track) : artist = null;
  const RadioSeed.artist(String this.artist) : track = null;

  final Track? track;
  final String? artist;

  String get seedArtist => track?.artist ?? artist!;
  String get label => track != null ? '${track!.title} radio' : '$artist radio';
}

double radioScore(Track t, RadioSeed seed, {Map<String, double> coArtists = const {}}) {
  final s = seed.track;
  var score = 0.0;
  if (t.artist == seed.seedArtist) score += 5;
  score += 3 * (coArtists[t.artist] ?? 0);
  if (s != null) {
    final g = s.genre?.toLowerCase();
    if (g != null && g.isNotEmpty && t.genre?.toLowerCase() == g) score += 3;
    if (t.albumId == s.albumId) score += 1.5;
    if (s.year > 0 && t.year > 0 && (s.year - t.year).abs() <= 3) score += 1;
  }
  if (score == 0) return 0; // unrelated: only used when nothing else is left
  if (t.liked) score += 1;
  score += math.min(1.5, math.log(1 + t.playCount) / 2);
  return score;
}

/// How strongly each artist goes with [artist], 0..1, from the listening log:
/// the share of days you played the seed artist on which you also played
/// them. [log] is (trackId, day) pairs; [artistOf] maps track ids to artists.
Map<String, double> coListenedArtists(
  String artist,
  Iterable<(int, String)> log,
  String? Function(int trackId) artistOf,
) {
  final daysByArtist = <String, Set<String>>{};
  for (final (id, day) in log) {
    final a = artistOf(id);
    if (a != null) (daysByArtist[a] ??= {}).add(day);
  }
  final seedDays = daysByArtist[artist];
  if (seedDays == null || seedDays.isEmpty) return const {};
  return {
    for (final e in daysByArtist.entries)
      if (e.key != artist) e.key: e.value.where(seedDays.contains).length / seedDays.length,
  }..removeWhere((_, v) => v == 0);
}

/// Next [count] songs for the radio. Never repeats anything in [exclude],
/// avoids the same artist twice in a row when possible, and keeps the seed
/// artist to about a third of the songs so it feels like a station.
List<Track> radioBatch({
  required RadioSeed seed,
  required List<Track> tracks,
  Set<int> exclude = const {},
  Map<String, double> coArtists = const {},
  int count = 20,
  String? lastArtist,
  math.Random? rng,
}) {
  final random = rng ?? math.Random();
  final pool = <(Track, double)>[
    for (final t in tracks)
      if (!exclude.contains(t.id)) (t, radioScore(t, seed, coArtists: coArtists)),
  ]..sort((a, b) => b.$2.compareTo(a.$2));
  if (pool.isEmpty) return const [];

  // Best matches first; unrelated songs only fill in when matches run out.
  final related = pool.where((p) => p.$2 > 0).toList();
  final candidates = related.length >= count ? related.take(math.max(count * 3, 60)).toList() : pool;

  final out = <Track>[];
  var prev = lastArtist;
  var seedArtistCount = 0;
  final maxSeedArtist = math.max(1, (count / 3).ceil());
  while (out.length < count && candidates.isNotEmpty) {
    bool allowed((Track, double) p) =>
        p.$1.artist != prev && (p.$1.artist != seed.seedArtist || seedArtistCount < maxSeedArtist);
    var options = candidates.where(allowed).toList();
    if (options.isEmpty) options = candidates; // only one artist left: allow it
    final pick = _weighted(options, random);
    candidates.remove(pick);
    out.add(pick.$1);
    prev = pick.$1.artist;
    if (pick.$1.artist == seed.seedArtist) seedArtistCount++;
  }
  return out;
}

(Track, double) _weighted(List<(Track, double)> options, math.Random random) {
  final total = options.fold<double>(0, (a, p) => a + p.$2 + 0.2);
  var r = random.nextDouble() * total;
  for (final p in options) {
    r -= p.$2 + 0.2;
    if (r <= 0) return p;
  }
  return options.last;
}
