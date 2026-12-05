import 'package:flutter_test/flutter_test.dart';
import 'package:lulama/core/search/search_engine.dart';
import 'package:lulama/core/search/search_text.dart';
import 'package:lulama/data/models/track.dart';
import 'package:lulama/data/repositories/library_repository.dart';

var _id = 0;
Track _t(String title, String artist, String album,
        {String? genre, String? path, int year = 0, int trackNo = 0, bool liked = false, int plays = 0}) =>
    Track(
      id: ++_id,
      uri: 'content://media/$_id',
      title: title,
      artist: artist,
      album: album,
      albumId: album.hashCode,
      durationMs: 200000,
      genre: genre,
      path: path,
      year: year,
      trackNo: trackNo,
      liked: liked,
      playCount: plays,
    );

final _tracks = [
  _t('Amapiano Mix Vol. 10', 'DJ Maphorisa', 'Amapiano Sessions', genre: 'Amapiano', year: 2023),
  _t('Asibe Happy', 'Kabza De Small, DJ Maphorisa', 'Scorpion Kings Live', genre: 'Amapiano', year: 2019),
  _t('Love-Song', 'Mick Man', 'Dreams', path: '/storage/emulated/0/Music/Mick Man/LoveSong.mp3'),
  _t('Track01', 'Unknown artist', 'MyDocuments', path: '/storage/emulated/0/Download/Track01.mp3', trackNo: 1),
  _t('Pure Heart (feat. Sam Deep)', 'Mick Man', 'Dreams', genre: 'Deep House'),
  _t('Mnandi', 'Maero & Djy Biza', 'The Musical Experience', genre: 'Hip-Hop'),
  _t('Volume 11 Intro', 'Somebody Else', 'Other Things'),
  _t('Ke Star', 'Focalistic', 'Sghubu Ses Excellent', genre: 'Hip Hop', liked: true),
  _t('Afraid', 'Kelvin Momo', 'Sewe', path: '/storage/emulated/0/Music/Kelvin Momo - Sewe/02 Afraid.mp3'),
  _t('Dreams', 'Some Band', 'Night Drive'),
  _t('Fetch Your Life', 'Prince Kaybee', 'Re Mmino', year: 2018),
];

SearchIndex _index([List<Track>? tracks, List<Playlist> playlists = const []]) {
  final lib = LibraryState.from(tracks ?? _tracks);
  return SearchIndex.build(tracks: lib.tracks, artists: lib.artists, albums: lib.albums, playlists: playlists);
}

List<String> _titles(SearchResults r) => [for (final t in r.songs) t.title];

void main() {
  group('normalisation', () {
    String n(String s) => normalizeText(s).text;
    String c(String s) => normalizeText(s).compact;

    test('punctuation, case and spacing', () {
      expect(n('Amapiano-Mix'), n('Amapiano Mix'));
      expect(n('Love_Song!!'), 'love song');
      expect(n('  Pure   Heart (feat. Sam Deep) '), 'pure heart feat sam deep');
      expect(c('DJ Maphorisa'), c('DJMaphorisa'));
      expect(c('Kabza De Small'), c('Kabza DeSmall'));
      expect(c('Love Song'), c('LoveSong'));
    });

    test('numbers: joined, padded, separated and written out', () {
      for (final v in ['Vol. 10', 'VOL10', 'Volume.10', 'volume 10', 'Vol 010', 'Volume Ten']) {
        expect(n(v), 'vol 10', reason: v);
      }
      expect(n('Track01'), n('Track 01'));
      expect(n('Track.01'), 'track 1');
      expect(n('1,000 Nights'), n('1000 nights'));
    });

    test('abbreviations, apostrophes, accents, & and roman numerals', () {
      expect(n('Song ft. Burna'), n('Song featuring Burna'));
      expect(n('Part II'), n('pt 2'));
      expect(n("Don't Stop"), 'dont stop');
      expect(n('Beyoncé'), 'beyonce');
      expect(n('Rock & Roll'), n('rock and roll'));
      expect(n('Mix I Love'), 'mix i love', reason: 'roman only after a numbering word');
    });

    test('typo distance counts a swap as one edit', () {
      expect(editDistance('maphorisa', 'mahporisa', 3), 1);
      expect(editDistance('kabza', 'kabsa', 3), 1);
      expect(editDistance('abc', 'xyz', 1), greaterThan(1));
    });
  });

  group('matching', () {
    final index = _index();

    test('"Volume 10" finds "Vol. 10", never "Volume 11"', () {
      final r = index.search('Volume 10');
      expect(_titles(r).first, 'Amapiano Mix Vol. 10');
      expect(_titles(r), isNot(contains('Volume 11 Intro')));
    });

    test('missing and extra spaces', () {
      expect(_titles(index.search('DJMaphorisa')), contains('Amapiano Mix Vol. 10'));
      expect(index.search('dj maphorisa').artists.first.name, 'DJ Maphorisa');
      expect(_titles(index.search('LoveSong')), contains('Love-Song'));
      expect(_titles(index.search('Love Song')).first, 'Love-Song');
      expect(_titles(index.search('Track 01')).first, 'Track01');
      expect(_titles(index.search('amapiano-mix')).first, 'Amapiano Mix Vol. 10');
    });

    test('case, partial words and typing a prefix', () {
      expect(_titles(index.search('FOCALISTIC')), contains('Ke Star'));
      expect(_titles(index.search('afra')), contains('Afraid'));
      expect(index.search('kelv').artists.single.name, 'Kelvin Momo');
    });

    test('spelling mistakes and sound-alikes', () {
      expect(index.search('Maphoriza').artists.first.name, 'DJ Maphorisa');
      expect(index.search('kabza de smal').artists.first.name, contains('Kabza De Small'));
      expect(index.search('Maforisa').artists.first.name, 'DJ Maphorisa');
      expect(_titles(index.search('Afriad')), contains('Afraid'));
      expect(index.search('Focalistc').artists.single.name, 'Focalistic');
    });

    test('word order and words from different fields', () {
      expect(_titles(index.search('happy asibe')).first, 'Asibe Happy');
      expect(_titles(index.search('momo afraid')).first, 'Afraid');
      expect(_titles(index.search('kaybee 2018')).first, 'Fetch Your Life');
    });

    test('featured artists, album, genre, folder, file name and year', () {
      expect(_titles(index.search('sam deep')), contains('Pure Heart (feat. Sam Deep)'));
      expect(_titles(index.search('Scorpion Kings')), contains('Asibe Happy'));
      expect(_titles(index.search('deep house')), contains('Pure Heart (feat. Sam Deep)'));
      expect(_titles(index.search('Kelvin Momo Sewe')).first, 'Afraid');
      expect(_titles(index.search('2019')), contains('Asibe Happy'));
      expect(index.search('hip hop').genres.single.name, anyOf('Hip-Hop', 'Hip Hop'), reason: 'one genre, two spellings');
    });

    test('playlists are searched too', () {
      final idx = _index(null, const [Playlist(id: 7, name: 'Morning Run Vol.2', trackIds: [])]);
      expect(idx.search('morning run volume 2').playlists.single.id, 7);
    });
  });

  group('ranking', () {
    test('exact title, then exact artist, then exact album', () {
      final idx = _index([
        _t('Something', 'Dreams Crew', 'Other'),
        _t('Else', 'Someone', 'Dreams'),
        _t('Dreams', 'A Singer', 'Record'),
      ]);
      final r = idx.search('dreams');
      expect(r.songs.first.title, 'Dreams');
      expect(r.order.first, 'songs');
      final albumOnly = idx.search('record');
      expect(albumOnly.albums.first.title, 'Record');
    });

    test('exact beats partial, partial beats typo, all beat related details', () {
      final idx = _index([
        _t('Star', 'X', 'A'),
        _t('Star Light', 'X', 'B'),
        _t('Stat', 'X', 'C'),
        _t('Nothing', 'X', 'D', genre: 'Star'),
      ]);
      expect(_titles(idx.search('star')), ['Star', 'Star Light', 'Nothing']);
      // A typo still finds the song when nothing matches exactly.
      expect(_titles(idx.search('stra light')).first, 'Star Light');
    });

    test('artist section first when the artist name is the exact match', () {
      final r = _index().search('Kelvin Momo');
      expect(r.order.first, 'artists');
      expect(r.artists.first.name, 'Kelvin Momo');
    });
  });

  group('suggestions and edge cases', () {
    final index = _index();

    test('"Did you mean" offers the closest real name', () {
      final r = index.search('kelvim momo');
      expect(r.isEmpty, isFalse);
      expect(r.didYouMean, anyOf('Kelvin Momo', 'Afraid'));
    });

    test('nothing close: empty, no unrelated filler', () {
      final r = index.search('zzqxw vvv');
      expect(r.isEmpty, isTrue);
      expect(r.didYouMean, isNull);
    });

    test('no duplicates, blank query is empty', () {
      final r = index.search('amapiano');
      expect(r.songs.map((t) => t.id).toSet().length, r.songs.length);
      expect(index.search('   ').isEmpty, isTrue);
      expect(index.search('...').isEmpty, isTrue);
    });

    test('short words need an exact or prefix match (no wild typos)', () {
      expect(_titles(index.search('ke')), contains('Ke Star'));
      expect(_titles(index.search('xe')), isNot(contains('Ke Star')));
      // As part of a longer phrase, one slip is fine.
      expect(_titles(index.search('xe star')), contains('Ke Star'));
    });

    test('a real library word is taken as written', () {
      final idx = _index([_t('Star', 'X', 'A'), _t('Stat', 'Y', 'B')]);
      expect(_titles(idx.search('star')), ['Star']);
      expect(_titles(idx.search('stra')), contains('Star'));
    });
  });

  test('fast on a large library (5,000 songs)', () {
    final big = [
      for (var i = 0; i < 5000; i++)
        _t('Song number $i ${['Love', 'Night', 'Dance', 'Fire', 'Rain'][i % 5]}', 'Artist ${i % 400}', 'Album ${i % 600}',
            genre: ['Amapiano', 'House', 'Jazz'][i % 3], path: '/m/Folder ${i % 50}/file_$i.mp3'),
    ];
    final built = Stopwatch()..start();
    final idx = _index(big);
    built.stop();
    final sw = Stopwatch()..start();
    for (final q in ['love', 'artist 12', 'nigth', 'album 33 fire', 'amapiano', 'song number 4999']) {
      idx.search(q);
    }
    sw.stop();
    // Generous limits for a slow test machine; a phone is in the same range.
    expect(built.elapsedMilliseconds, lessThan(4000), reason: 'index build ${built.elapsedMilliseconds} ms');
    expect(sw.elapsedMilliseconds / 6, lessThan(400), reason: 'per search ${sw.elapsedMilliseconds / 6} ms');
    expect(_titles(idx.search('song number 4999')).first, startsWith('Song number 4999'));
  });
}
