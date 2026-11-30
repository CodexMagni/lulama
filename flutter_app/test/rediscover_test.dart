import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:lulama/core/logic/rediscover.dart';
import 'package:lulama/data/models/track.dart';

final _now = DateTime(2026, 11, 28);
int _ago(int days) => _now.subtract(Duration(days: days)).millisecondsSinceEpoch;

Track _t(int id, {String artist = 'A', int plays = 0, bool liked = false, int? daysAgo, int year = 0, String? genre, int album = 1}) => Track(
    id: id, uri: 'u$id', title: 'T$id', artist: artist, album: 'Al$album', albumId: album, durationMs: 1000,
    playCount: plays, liked: liked, lastPlayedMs: daysAgo == null ? null : _ago(daysAgo), year: year, genre: genre);

void main() {
  final lib = [
    _t(1, artist: 'Ama', plays: 9, daysAgo: 120, year: 1995, genre: 'Jazz'), // forgotten gem, hidden fav
    _t(2, artist: 'Ama', plays: 0, year: 1998, genre: 'jazz'), // deep cut
    _t(3, artist: 'Ama', plays: 1, daysAgo: 3, year: 2005, genre: 'Soul'), // deep cut
    _t(4, artist: 'Bo', plays: 6, liked: true, daysAgo: 2, year: 2010), // liked, recent
    _t(5, artist: 'Bo', plays: 1, liked: true, daysAgo: 200), // forgotten (liked)
    _t(6, artist: 'Cy', plays: 0), // never played, no tags
  ];

  test('forgotten gems: loved songs not played in 90 days', () {
    expect(forgottenGems(lib, now: _now).map((t) => t.id), [1, 5]);
  });

  test('hidden favourites: 5+ plays and not liked', () {
    expect(hiddenFavourites(lib).map((t) => t.id), [1]);
  });

  test('deep cuts: barely played songs by top artists', () {
    expect(topArtists(lib), ['Ama', 'Bo']);
    expect(deepCuts(lib).map((t) => t.id), [2, 3, 5]);
  });

  test('decades and genres group case-insensitively', () {
    expect(byDecade(lib).keys, ['1990s', '2000s', '2010s']);
    expect(byDecade(lib)['1990s']!.map((t) => t.id), [1, 2]);
    expect(byGenre(lib).keys.first, 'Jazz');
    expect(byGenre(lib)['Jazz'], hasLength(2));
  });

  test('albums to finish: started but not complete, nearest first', () {
    final a = Album(id: 1, title: 'X', artist: 'A', tracks: [_t(10, plays: 1), _t(11, plays: 1), _t(12)]);
    final b = Album(id: 2, title: 'Y', artist: 'A', tracks: [_t(13, plays: 1), _t(14), _t(15)]);
    final done = Album(id: 3, title: 'Z', artist: 'A', tracks: [_t(16, plays: 1), _t(17, plays: 1), _t(18, plays: 1)]);
    expect(albumsToFinish([b, done, a]).map((x) => x.id), [1, 2]);
  });

  test('roulette only offers slices with something in them', () {
    final s = availableSlices(lib, const [], now: _now);
    expect(s, containsAll([RouletteSlice.randomSong, RouletteSlice.neverPlayed, RouletteSlice.favouriteArtist, RouletteSlice.randomDecade, RouletteSlice.randomGenre]));
    expect(s, isNot(contains(RouletteSlice.randomAlbum)));
  });

  test('every available slice gives something playable', () {
    final albums = [Album(id: 1, title: 'X', artist: 'Ama', tracks: lib.take(3).toList())];
    for (final slice in availableSlices(lib, albums, now: _now)) {
      final r = spinSlice(slice, lib, albums, now: _now, rng: math.Random(4));
      expect(r, isNotNull, reason: slice.name);
      expect(r!.tracks, isNotEmpty, reason: slice.name);
      expect(r.tracks.map((t) => t.id).toSet(), hasLength(r.tracks.length), reason: 'no repeats in ${slice.name}');
    }
  });
}
