import 'package:flutter_test/flutter_test.dart';
import 'package:lulama/core/search/lyrics_search.dart';
import 'package:lulama/data/models/track.dart';

Track _t(int id, String title) => Track(id: id, uri: 'u$id', title: title, artist: 'A', album: 'B', albumId: 1, durationMs: 1000);

void main() {
  final byId = {1: _t(1, 'Zebra'), 2: _t(2, 'Apple'), 3: _t(3, 'Mango')};

  test('timestamps and headers are removed from lyric lines', () {
    expect(lyricLines('[ti:Song]\n[ar:Me]\n[00:01.00]Hello there\n\n[00:02.00][00:30.00]Chorus line\nplain line'),
        ['Hello there', 'Chorus line', 'plain line']);
  });

  test('phrase match ignores case, accents and punctuation; whole words rank first', () {
    final lyrics = {
      1: '[00:01.00]Café, au lait!',
      2: '[00:01.00]the cafeteria is closed\n[00:05.00]CAFE au lait again',
      3: '[00:01.00]cafeau nothing',
    };
    final hits = searchLyrics('cafe au lait', lyrics, byId);
    expect(hits.map((h) => h.track.id), [2, 1], reason: 'both whole-phrase; sorted by title');
    expect(hits.first.line, 'CAFE au lait again', reason: 'the matching line, not the first line');
  });

  test('partial-word matches come after whole words; one hit per song', () {
    final hits = searchLyrics('love', {1: 'lovely day\nall my love', 2: 'beloved', 3: 'nothing here'}, byId);
    expect(hits.map((h) => h.track.id), [1, 2]);
    expect(hits.first.line, 'all my love');
  });

  test('short queries and unknown songs give nothing', () {
    expect(searchLyrics('la', {1: 'la la la'}, byId), isEmpty);
    expect(searchLyrics('hello', {99: 'hello'}, byId), isEmpty);
  });
}
