import 'dart:io';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:lulama/core/logic/replay_gain.dart';
import 'package:lulama/core/logic/volume.dart';
import 'package:lulama/data/models/track.dart';
import 'package:lulama/data/repositories/settings_repository.dart';
import 'package:lulama/data/sources/replay_gain_reader.dart';

List<int> _be32(int n) => [(n >> 24) & 255, (n >> 16) & 255, (n >> 8) & 255, n & 255];
List<int> _le32(int n) => [n & 255, (n >> 8) & 255, (n >> 16) & 255, (n >> 24) & 255];
List<int> _syncsafe(int n) => [(n >> 21) & 127, (n >> 14) & 127, (n >> 7) & 127, n & 127];

/// ID3v2.4 tag with one TXXX frame (latin-1), then fake MP3 frames.
List<int> _id3(String desc, String value) {
  final body = [0, ...latin1.encode(desc), 0, ...latin1.encode(value)];
  final frame = [...ascii.encode('TXXX'), ..._syncsafe(body.length), 0, 0, ...body];
  return [...ascii.encode('ID3'), 4, 0, 0, ..._syncsafe(frame.length), ...frame, 0xFF, 0xFB, ...List.filled(400, 0x55)];
}

/// FLAC with a STREAMINFO block and a VORBIS_COMMENT block.
List<int> _flac(List<String> comments) {
  final vendor = utf8.encode('reference libFLAC 1.4.3');
  final vc = [
    ..._le32(vendor.length), ...vendor, ..._le32(comments.length),
    for (final c in comments) ...[..._le32(utf8.encode(c).length), ...utf8.encode(c)],
  ];
  return [
    ...ascii.encode('fLaC'),
    0x00, 0, 0, 34, ...List.filled(34, 7), // STREAMINFO
    0x84, (vc.length >> 16) & 255, (vc.length >> 8) & 255, vc.length & 255, ...vc, // last block, type 4
    ...List.filled(200, 0x11),
  ];
}

/// M4A iTunes freeform atom: ---- / mean / name / data.
List<int> _m4a(String name, String value) {
  List<int> atom(String type, List<int> body) => [..._be32(body.length + 8), ...ascii.encode(type), ...body];
  final free = atom('----', [
    ...atom('mean', [0, 0, 0, 0, ...ascii.encode('com.apple.iTunes')]),
    ...atom('name', [0, 0, 0, 0, ...ascii.encode(name)]),
    ...atom('data', [0, 0, 0, 1, 0, 0, 0, 0, ...ascii.encode(value)]),
  ]);
  return [...atom('ftyp', ascii.encode('M4A isom')), ...atom('moov', atom('udta', atom('meta', [0, 0, 0, 0, ...atom('ilst', free)])))];
}

void main() {
  group('reading the tag', () {
    test('MP3 ID3v2 TXXX', () {
      expect(parseReplayGain(_id3('REPLAYGAIN_TRACK_GAIN', '-7.32 dB')), closeTo(-7.32, 1e-9));
    });

    test('FLAC / Ogg Vorbis comment, any case, album gain is not mistaken for it', () {
      expect(parseReplayGain(_flac(['ALBUM=Sewe', 'REPLAYGAIN_ALBUM_GAIN=-9.10 dB', 'replaygain_track_gain=+1.25 dB'])), closeTo(1.25, 1e-9));
    });

    test('M4A iTunes freeform atom', () {
      expect(parseReplayGain(_m4a('replaygain_track_gain', '-5.80 dB')), closeTo(-5.8, 1e-9));
    });

    test('a comma decimal is read too', () {
      expect(parseReplayGain(_flac(['REPLAYGAIN_TRACK_GAIN=-6,5 dB'])), closeTo(-6.5, 1e-9));
    });

    test('no tag, a key with no value, or nonsense: null', () {
      expect(parseReplayGain(_id3('COMMENT', 'hello')), isNull);
      expect(parseReplayGain(_flac(['REPLAYGAIN_TRACK_GAIN=loud'])), isNull);
      expect(parseReplayGain(_flac(['REPLAYGAIN_TRACK_GAIN=-90 dB'])), isNull, reason: 'outside ±30 dB is not a real tag');
      expect(parseReplayGain(List.generate(5000, (i) => (i * 37) % 256)), isNull);
      expect(parseReplayGain(const []), isNull);
    });
  });

  group('volume', () {
    test('factor is 10^(dB/20), turns down only, never below 0.1', () {
      expect(normalisationFactor(null), 1);
      expect(normalisationFactor(-6.0206), closeTo(0.5, 1e-4));
      expect(normalisationFactor(-20), closeTo(0.1, 1e-9));
      expect(normalisationFactor(-40), 0.1);
      expect(normalisationFactor(4), 1, reason: 'quiet songs are not boosted (no clipping)');
    });

    test('joins the other volume factors', () {
      expect(playerVolume(user: 0.8, muted: false, normalise: 0.5), closeTo(0.4, 1e-9));
      expect(playerVolume(user: 0.8, muted: false, crossfade: 0.5, normalise: 0.5), closeTo(0.2, 1e-9));
      expect(playerVolume(user: 1, muted: true, normalise: 0.5), 0);
      expect(playerVolume(user: 1, muted: false), 1, reason: 'off by default');
    });

    test('equal-power crossfade still evens out after normalising', () {
      // Two songs with different gains: each player keeps its own factor.
      final a = normalisationFactor(-8), b = normalisationFactor(-2);
      final out = playerVolume(user: 1, muted: false, crossfade: math.cos(math.pi / 4), normalise: a);
      final inn = playerVolume(user: 1, muted: false, crossfade: math.sin(math.pi / 4), normalise: b);
      expect(out, lessThan(inn));
    });
  });

  group('reader', () {
    const t = Track(id: 1, uri: 'content://media/1', path: '/music/a.flac', title: 'A', artist: 'B', album: 'C', albumId: 1, durationMs: 1);
    test('reads each song once, and nothing for songs without a path', () async {
      var reads = 0;
      final r = ReplayGainReader(readHead: (p) async {
        reads++;
        expect(p, '/music/a.flac');
        return _flac(['REPLAYGAIN_TRACK_GAIN=-4.00 dB']);
      });
      expect(await r.gainFor(t), -4);
      expect(await r.gainFor(t), -4);
      expect(reads, 1, reason: 'cached');
      expect(await r.gainFor(const Track(id: 2, uri: 'content://media/2', title: 'x', artist: 'y', album: 'z', albumId: 1, durationMs: 1)), isNull);
      expect(reads, 1);
    });

    test('the default reader reads a real file from disk', () async {
      final dir = await Directory.systemTemp.createTemp('lulama_rg');
      addTearDown(() => dir.delete(recursive: true));
      final f = File('${dir.path}/song.mp3')..writeAsBytesSync([..._id3('REPLAYGAIN_TRACK_GAIN', '-3.50 dB'), ...List.filled(300000, 0)]);
      final r = ReplayGainReader();
      expect(await r.gainFor(Track(id: 9, uri: 'content://media/9', path: f.path, title: 'x', artist: 'y', album: 'z', albumId: 1, durationMs: 1)), -3.5);
      expect(await r.gainFor(Track(id: 10, uri: 'content://media/10', path: '${dir.path}/missing.mp3', title: 'x', artist: 'y', album: 'z', albumId: 1, durationMs: 1)), isNull);
    });

    test('an unreadable file counts as untagged', () async {
      final r = ReplayGainReader(readHead: (_) async => null);
      expect(await r.gainFor(t), isNull);
    });
  });

  test('setting is off by default and survives a round trip', () {
    expect(const AppSettings().normalise, isFalse);
    expect(AppSettings.fromJson(const AppSettings().copyWith(normalise: true).toJson()).normalise, isTrue);
  });
}
