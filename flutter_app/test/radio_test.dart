import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:lulama/core/logic/radio.dart';
import 'package:lulama/data/models/track.dart';

Track _t(int id, String artist, {String? genre, int year = 0, int album = 0}) => Track(
    id: id, uri: 'u$id', title: 'T$id', artist: artist, album: 'A$album', albumId: album, durationMs: 1000,
    genre: genre, year: year);

void main() {
  // Seed artist "Seed" (jazz, 2010); a jazz neighbour; a rock band; filler.
  final lib = [
    for (var i = 0; i < 15; i++) _t(i, 'Seed', genre: 'Jazz', year: 2010, album: 1),
    for (var i = 15; i < 35; i++) _t(i, 'Neighbour ${i % 4}', genre: 'jazz', year: 2011, album: 2),
    for (var i = 35; i < 55; i++) _t(i, 'Rock ${i % 3}', genre: 'Rock', year: 1990, album: 3),
  ];
  final seed = RadioSeed.song(lib.first);

  test('scores same artist and genre above unrelated songs', () {
    expect(radioScore(lib[1], seed), greaterThan(radioScore(lib[20], seed)));
    expect(radioScore(lib[20], seed), greaterThan(0));
    expect(radioScore(lib[40], seed), 0);
  });

  test('batch stays on theme, has no repeats, limits the seed artist', () {
    final b = radioBatch(seed: seed, tracks: lib, exclude: {0}, count: 20, rng: math.Random(1));
    expect(b, hasLength(20));
    expect(b.map((t) => t.id).toSet(), hasLength(20));
    expect(b.any((t) => t.id == 0), isFalse);
    expect(b.where((t) => t.artist == 'Seed').length, lessThanOrEqualTo(7));
    expect(b.where((t) => t.genre == 'Rock'), isEmpty, reason: 'enough jazz to fill it');
  });

  test('no artist twice in a row while others are available', () {
    final b = radioBatch(seed: seed, tracks: lib, count: 20, lastArtist: 'Seed', rng: math.Random(2));
    expect(b.first.artist, isNot('Seed'));
    for (var i = 1; i < b.length; i++) {
      expect(b[i].artist, isNot(b[i - 1].artist));
    }
  });

  test('artists played on the same days count as related', () {
    final log = [(0, 'd1'), (0, 'd2'), (40, 'd1'), (40, 'd2'), (41, 'd3')];
    final co = coListenedArtists('Seed', log, (id) => lib[id].artist);
    expect(co['Rock 1'], 1.0);
    expect(co.containsKey('Rock 2'), isFalse);
    expect(radioScore(lib[40], RadioSeed.artist('Seed'), coArtists: co), greaterThan(0));
  });

  test('falls back to the rest of the library when matches run out', () {
    final b = radioBatch(seed: seed, tracks: lib, exclude: {for (var i = 0; i < 35; i++) i}, count: 5);
    expect(b, hasLength(5));
  });
}
