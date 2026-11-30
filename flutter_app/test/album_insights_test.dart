import 'package:flutter_test/flutter_test.dart';
import 'package:lulama/core/logic/album_insights.dart';
import 'package:lulama/data/models/track.dart';

Track _t(int id, int trackNo, {String artist = 'Ama', int plays = 0, String? genre, int? lastMs, String mime = 'audio/flac'}) =>
    Track(
      id: id, uri: 'u$id', title: 'Song $id', artist: artist, album: 'Rivers', albumId: 7,
      durationMs: 240000, trackNo: trackNo, year: 2019, genre: genre, playCount: plays,
      lastPlayedMs: lastMs, mime: mime, path: '/m/$id.flac',
    );

void main() {
  final album = Album(id: 7, title: 'Rivers', artist: 'Ama', tracks: [
    _t(1, 1001, plays: 3, genre: 'Jazz', lastMs: DateTime(2026, 11, 20).millisecondsSinceEpoch),
    _t(2, 1002, genre: 'Jazz', artist: 'Sipho'),
    _t(3, 2001, plays: 1, genre: 'Soul'),
    _t(4, 2002, genre: 'Jazz'),
  ]);

  test('disc and track number come from the packed MediaStore value', () {
    expect(album.tracks[2].disc, 2);
    expect(album.tracks[2].number, 1);
    expect(_t(9, 7).disc, 1);
    expect(_t(9, 7).number, 7);
  });

  test('groups songs by disc', () {
    final d = discsOf(album);
    expect(d.map((e) => e.$1), [1, 2]);
    expect(d[1].$2.map((t) => t.id), [3, 4]);
  });

  test('completion is the share of songs heard', () {
    expect(albumCompletion(album), 0.5);
  });

  test('description uses only local tags', () {
    final s = albumDescription(album);
    expect(s, contains('Released 2019'));
    expect(s, contains('Jazz'));
    expect(s, contains('4 songs, 16 minutes on 2 discs'));
    expect(s, contains('Lossless FLAC'));
    expect(s, contains('Featuring Sipho'));
  });

  test('history adds up listening time, plays and favourite song', () {
    final h = albumHistory(album, {1: 600, 3: 200, 99: 5000});
    expect(h.listenedSeconds, 800);
    expect(h.plays, 4);
    expect(h.songsHeard, 2);
    expect(h.favouriteTrack!.id, 1);
    expect(h.lastPlayed, DateTime(2026, 11, 20));
  });

  test('friendly labels', () {
    final now = DateTime(2026, 11, 28, 15);
    expect(agoLabel(DateTime(2026, 11, 28, 1), now: now), 'today');
    expect(agoLabel(DateTime(2026, 11, 27), now: now), 'yesterday');
    expect(agoLabel(DateTime(2026, 11, 20), now: now), '8 days ago');
    expect(listenTimeLabel(30), 'under a minute');
    expect(listenTimeLabel(8040), '2 h 14 min');
  });
}
