import 'package:flutter_test/flutter_test.dart';
import 'package:lulama/data/models/track.dart';
import 'package:lulama/data/repositories/library_repository.dart';
import 'package:lulama/data/repositories/resume_store.dart';
import 'package:lulama/data/repositories/settings_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

Track _t(int id, String title, {String artist = 'A', int album = 1}) => Track(
      id: id, uri: 'u$id', title: title, artist: artist, album: 'Al$album', albumId: album, durationMs: 1000);

void main() {
  group('LibraryState', () {
    final lib = LibraryState.from([_t(1, 'b'), _t(2, 'A', artist: 'Z', album: 2), _t(3, 'c', artist: 'm')]);

    test('sorts case-insensitively and indexes albums and artists', () {
      expect(lib.tracks.map((t) => t.id), [2, 1, 3]);
      expect(lib.album(2)?.tracks.single.id, 2);
      expect(lib.artist('m')?.tracks.single.id, 3);
      expect(lib.album(99), isNull);
    });

    test('patched swaps a song everywhere without re-sorting', () {
      final p = lib.patched({1: lib.byId[1]!.copyWith(liked: true)});
      expect(p.tracks.map((t) => t.id), [2, 1, 3]);
      expect(p.byId[1]!.liked, isTrue);
      expect(p.album(1)!.tracks.firstWhere((t) => t.id == 1).liked, isTrue);
      expect(p.artist('A')!.tracks.single.liked, isTrue);
      expect(identical(p.album(2), lib.album(2)), isTrue, reason: 'untouched albums are reused');
    });

    test('artist sort keeps title order within an artist', () {
      final l = LibraryState.from([_t(1, 'z', artist: 'b'), _t(2, 'a', artist: 'B'), _t(3, 'm', artist: 'a')]);
      expect(sortTracks(l.tracks, SortMode.artist).map((t) => t.id), [3, 2, 1]);
    });
  });

  group('Song length', () {
    Track len(int id, int sec) => Track(id: id, uri: 'u', title: 'T$id', artist: 'A', album: 'B', albumId: 1, durationMs: sec * 1000);
    final songs = [len(1, 100), len(2, 180), len(3, 299), len(4, 300), len(5, 900)];

    test('shortest and longest sorts', () {
      expect(sortTracks(songs, SortMode.shortest).map((t) => t.id), [1, 2, 3, 4, 5]);
      expect(sortTracks(songs, SortMode.longest).map((t) => t.id), [5, 4, 3, 2, 1]);
    });

    test('each song falls in exactly one length range', () {
      expect(filterByDuration(songs, DurationFilter.under3).map((t) => t.id), [1]);
      expect(filterByDuration(songs, DurationFilter.from3to5).map((t) => t.id), [2, 3]);
      expect(filterByDuration(songs, DurationFilter.from5to10).map((t) => t.id), [4]);
      expect(filterByDuration(songs, DurationFilter.over10).map((t) => t.id), [5]);
      expect(filterByDuration(songs, DurationFilter.any), hasLength(5));
    });
  });

  group('ResumeStore', () {
    test('saves, reads back and migrates the old settings fields once', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = ResumeStore(prefs)
        ..migrateFrom(const AppSettings(lastQueue: [5, 6], lastIndex: 1, lastPositionMs: 900));
      expect(store.queue, [5, 6]);
      expect(store.index, 1);
      expect(store.positionMs, 900);

      store.save(queue: [7], index: 0, positionMs: 10);
      store.migrateFrom(const AppSettings(lastQueue: [1]));
      expect(store.queue, [7], reason: 'migration never overwrites newer data');
      expect(store.positionMs, 10);
    });
  });
}
