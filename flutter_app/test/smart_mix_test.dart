import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:lulama/core/logic/smart_mix.dart';
import 'package:lulama/data/models/track.dart';

final _now = DateTime(2026, 11, 27);

Track _t(int id, String artist, {int plays = 0, bool liked = false, int? daysAgo}) => Track(
      id: id,
      uri: 'u$id',
      title: 'T$id',
      artist: artist,
      album: 'A',
      albumId: 1,
      durationMs: 1000,
      playCount: plays,
      liked: liked,
      lastPlayedMs: daysAgo == null ? null : _now.subtract(Duration(days: daysAgo)).millisecondsSinceEpoch,
    );

void main() {
  // 12 artists × 10 songs, with a mix of liked, recent, old and unplayed.
  final lib = [
    for (var a = 0; a < 12; a++)
      for (var s = 0; s < 10; s++)
        _t(a * 10 + s, 'Artist $a',
            plays: a < 3 ? 20 - s : (a < 6 && s < 3 ? 2 : 0),
            liked: a == 0 && s < 4,
            daysAgo: a < 3 ? 2 : (a < 6 && s < 3 ? 90 : null)),
  ];

  SmartMix mix([int seed = 1]) =>
      buildSmartMix(tracks: lib, recentSeconds: {5: 3600}, now: _now, rng: math.Random(seed));

  test('makes 50 unique songs from all four sources', () {
    final m = mix();
    expect(m.tracks, hasLength(50));
    expect(m.tracks.map((t) => t.id).toSet(), hasLength(50));
    expect(m.sources.toSet(), MixSource.values.toSet());
  });

  test('the same artist never plays twice in a row here', () {
    final m = mix();
    for (var i = 1; i < m.tracks.length; i++) {
      expect(m.tracks[i].artist, isNot(m.tracks[i - 1].artist), reason: 'at $i');
    }
  });

  test('discovery picks are unplayed and rediscover picks are not recent', () {
    final m = mix();
    final cutoff = _now.subtract(const Duration(days: 30)).millisecondsSinceEpoch;
    for (var i = 0; i < m.tracks.length; i++) {
      final t = m.tracks[i];
      if (m.sources[i] == MixSource.discovery) expect(t.playCount, 0);
      if (m.sources[i] == MixSource.rediscover) expect(t.lastPlayedMs! < cutoff, isTrue);
    }
  });

  test('each mix is different', () {
    expect(mix(1).tracks.map((t) => t.id), isNot(mix(2).tracks.map((t) => t.id)));
  });

  test('a new, never-played library still gets a full mix', () {
    final fresh = [for (var i = 0; i < 30; i++) _t(i, 'A${i % 5}')];
    final m = buildSmartMix(tracks: fresh, now: _now, rng: math.Random(3));
    expect(m.tracks, hasLength(30));
    expect(m.tracks.map((t) => t.id).toSet(), hasLength(30));
  });

  test('empty library gives an empty mix', () {
    expect(buildSmartMix(tracks: const []).isEmpty, isTrue);
  });
}
