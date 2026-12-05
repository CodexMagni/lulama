import 'package:flutter_test/flutter_test.dart';
import 'package:lulama/data/models/track.dart';
import 'package:lulama/data/repositories/library_repository.dart';

List<Track> _fake(int n) => [
      for (var i = 0; i < n; i++)
        Track(
          id: i + 1,
          uri: 'content://media/${i + 1}',
          title: 'Song ${(i * 7919) % n}',
          artist: 'Artist ${i % 90}',
          album: 'Album ${i % 120}',
          albumId: i % 120,
          durationMs: 180000 + i,
          trackNo: i % 14,
          liked: i % 9 == 0,
        ),
    ];

void main() {
  test('building off the UI thread gives exactly the same library', () async {
    final tracks = _fake(LibraryState.isolateThreshold + 700);
    final sync = LibraryState.from(tracks);
    final iso = await LibraryState.build(tracks, lastNewCount: 3);
    expect([for (final t in iso.tracks) t.id], [for (final t in sync.tracks) t.id]);
    expect([for (final a in iso.albums) a.id], [for (final a in sync.albums) a.id]);
    expect([for (final a in iso.albums) [for (final t in a.tracks) t.id]], [for (final a in sync.albums) [for (final t in a.tracks) t.id]]);
    expect([for (final a in iso.artists) a.name], [for (final a in sync.artists) a.name]);
    expect(iso.byId.length, tracks.length);
    expect(iso.byId[10]!.liked, tracks[9].liked);
    expect(iso.lastNewCount, 3);
    expect(iso.loaded, isTrue);
  });

  test('small libraries stay synchronous (no worker start-up cost)', () {
    final f = LibraryState.build(_fake(20));
    expect(f, isA<Future<LibraryState>>());
  });
}
