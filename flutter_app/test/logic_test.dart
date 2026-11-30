import 'dart:math' as math;
import 'dart:ui';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lulama/audio/effects/sound_controller.dart';
import 'package:lulama/audio/hold_seek_controller.dart';
import 'package:lulama/audio/sleep_timer.dart';
import 'package:lulama/core/logic/discovery.dart';
import 'package:lulama/core/logic/lrc.dart';
import 'package:lulama/core/logic/queue_ops.dart';
import 'package:lulama/core/logic/quotes.dart';
import 'package:lulama/core/logic/validators.dart';
import 'package:lulama/core/logic/voice_parser.dart';
import 'package:lulama/core/skins/skin_config.dart';
import 'package:lulama/core/utils/duration_format.dart';
import 'package:lulama/core/utils/number_words.dart';
import 'package:lulama/data/models/track.dart';

Track t(int id, {String title = 'Song', String artist = 'Artist', String album = 'Album', int albumId = 1, int plays = 0, int? last}) =>
    Track(id: id, uri: 'content://$id', title: title, artist: artist, album: album, albumId: albumId, durationMs: 200000, playCount: plays, lastPlayedMs: last);

void main() {
  group('hold-to-seek (7.20)', () {
    test('no step before 350 ms, base step until 2 s, double after', () {
      expect(HoldSeekController.computeStepSeconds(0, 5), 0);
      expect(HoldSeekController.computeStepSeconds(349, 5), 0);
      expect(HoldSeekController.computeStepSeconds(350, 5), 5);
      expect(HoldSeekController.computeStepSeconds(1999, 5), 5);
      expect(HoldSeekController.computeStepSeconds(2000, 5), 10);
      expect(HoldSeekController.computeStepSeconds(2000, 15), 30);
    });

    test('clamps to 0 and end − 1 s', () {
      expect(HoldSeekController.clampSeekPosition(3, -5, 200), 0);
      expect(HoldSeekController.clampSeekPosition(198, 10, 200), 199);
      expect(HoldSeekController.clampSeekPosition(0, 5, 0), 0);
    });

    test('timer sequence: +5 s every 250 ms, then +10 s', () {
      fakeAsync((fa) {
        var now = Duration.zero;
        final c = HoldSeekController(clock: () => now);
        final steps = <int>[];
        var started = false;
        c.start(
          direction: 1,
          baseStepSec: 5,
          initialPositionSec: 60,
          durationSec: 300,
          onHoldStart: () => started = true,
          onStep: (target, total) => steps.add(total),
        );
        for (var ms = 0; ms <= 2600; ms += 50) {
          now = Duration(milliseconds: ms);
          fa.elapse(const Duration(milliseconds: 50));
        }
        expect(started, isTrue);
        // First tick at 350 ms, then every 250 ms.
        expect(steps.first, 5);
        final deltas = [for (var i = 1; i < steps.length; i++) steps[i] - steps[i - 1]];
        expect(deltas.where((d) => d == 5), isNotEmpty);
        expect(deltas.last, 10);
        expect(c.stop(), isTrue);
      });
    });

    test('a quick tap is not a hold', () {
      fakeAsync((fa) {
        final c = HoldSeekController();
        c.start(direction: 1, baseStepSec: 5, initialPositionSec: 0, durationSec: 100, onStep: (_, _) {});
        fa.elapse(const Duration(milliseconds: 200));
        expect(c.stop(), isFalse);
      });
    });
  });

  group('voice parser (12)', () {
    final lib = [
      t(1, title: 'Low Tide', artist: 'Kesi', album: 'Shorelines', albumId: 10),
      t(2, title: 'Gold Dust', artist: 'Thandi Rae', album: 'Ember Season', albumId: 11),
      t(3, title: 'Glass Garden', artist: 'Novo Park', album: 'Glass Garden', albumId: 12),
      t(4, title: 'Midnight Reverie', artist: 'The Quiet Hours', album: 'The Quiet Hours', albumId: 13),
    ];
    const pls = [Playlist(id: 7, name: 'Morning Run', trackIds: [1, 2])];
    VoiceCommand p(String s) => parseVoiceCommand(s, tracks: lib, playlists: pls);

    final cases = <String, bool Function(VoiceCommand)>{
      'play': (c) => c is VoiceTransport && c.action == TransportAction.play,
      'Resume': (c) => c is VoiceTransport && c.action == TransportAction.play,
      'pause': (c) => c is VoiceTransport && c.action == TransportAction.pause,
      'pause the music': (c) => c is VoiceTransport && c.action == TransportAction.pause,
      'stop': (c) => c is VoiceTransport && c.action == TransportAction.stop,
      'next': (c) => c is VoiceTrack && c.next,
      'next song': (c) => c is VoiceTrack && c.next,
      'skip': (c) => c is VoiceTrack && c.next,
      'skip this song': (c) => c is VoiceTrack && c.next,
      'back': (c) => c is VoiceTrack && !c.next,
      'previous': (c) => c is VoiceTrack && !c.next,
      'previous track': (c) => c is VoiceTrack && !c.next,
      'volume 50': (c) => c is VoiceVolume && c.level == 50,
      'volume fifty percent': (c) => c is VoiceVolume && c.level == 50,
      'set volume to seventy five': (c) => c is VoiceVolume && c.level == 75,
      'volume 150': (c) => c is VoiceVolume && c.level == 100,
      'volume up': (c) => c is VoiceVolume && c.delta == 10,
      'louder': (c) => c is VoiceVolume && c.delta == 10,
      'volume down': (c) => c is VoiceVolume && c.delta == -10,
      'quieter': (c) => c is VoiceVolume && c.delta == -10,
      'mute': (c) => c is VoiceVolume && c.muted == true,
      'unmute': (c) => c is VoiceVolume && c.muted == false,
      'shuffle on': (c) => c is VoiceShuffle && c.enabled,
      'turn on shuffle': (c) => c is VoiceShuffle && c.enabled,
      'shuffle off': (c) => c is VoiceShuffle && !c.enabled,
      'repeat one': (c) => c is VoiceRepeat && c.mode == RepeatChoice.one,
      'repeat this song': (c) => c is VoiceRepeat && c.mode == RepeatChoice.one,
      'repeat all': (c) => c is VoiceRepeat && c.mode == RepeatChoice.all,
      'repeat off': (c) => c is VoiceRepeat && c.mode == RepeatChoice.off,
      'forward 30 seconds': (c) => c is VoiceSeek && c.deltaSec == 30,
      'forward thirty seconds': (c) => c is VoiceSeek && c.deltaSec == 30,
      'skip ahead 15 seconds': (c) => c is VoiceSeek && c.deltaSec == 15,
      'back 10 seconds': (c) => c is VoiceSeek && c.deltaSec == -10,
      'rewind twenty seconds': (c) => c is VoiceSeek && c.deltaSec == -20,
      'like this': (c) => c is VoiceLike,
      'love this song': (c) => c is VoiceLike,
      'sleep in 20 minutes': (c) => c is VoiceSleep && c.minutes == 20,
      'sleep in forty five minutes': (c) => c is VoiceSleep && c.minutes == 45,
      'set a sleep timer for 30 minutes': (c) => c is VoiceSleep && c.minutes == 30,
      'bass up': (c) => c is VoiceBass && c.deltaDb == 2,
      'more bass': (c) => c is VoiceBass && c.deltaDb == 2,
      'bass down': (c) => c is VoiceBass && c.deltaDb == -2,
      'play artist Kesi': (c) => c is VoicePlayMatch && c.kind == MatchKind.artist && c.key == 'Kesi',
      'play artist Tandy Ray': (c) => c is VoicePlayMatch && c.kind == MatchKind.artist && c.key == 'Thandi Rae',
      'play songs by novo park': (c) => c is VoicePlayMatch && c.kind == MatchKind.artist && c.key == 'Novo Park',
      'play album shorelines': (c) => c is VoicePlayMatch && c.kind == MatchKind.album && c.key == 10,
      'play playlist morning run': (c) => c is VoicePlayMatch && c.kind == MatchKind.playlist && c.key == 7,
      'play low tide': (c) => c is VoicePlayMatch && c.kind == MatchKind.song && c.key == 1,
      'play the song gold dust': (c) => c is VoicePlayMatch && c.kind == MatchKind.song && c.key == 2,
      'play midnight reverie please': (c) => c is VoicePlayMatch && c.kind == MatchKind.song && c.key == 4,
      'Hey Lulama, next song.': (c) => c is VoiceTrack && c.next,
      'banana phone': (c) => c is VoiceUnknown,
      '': (c) => c is VoiceUnknown,
      'play zzqxw': (c) => c is VoiceUnknown,
    };

    test('has at least 40 phrases', () => expect(cases.length, greaterThanOrEqualTo(40)));
    for (final e in cases.entries) {
      test('"${e.key}"', () {
        final c = p(e.key);
        expect(e.value(c), isTrue, reason: 'got ${c.runtimeType}: ${c.feedback}');
      });
    }

    test('number words', () {
      expect(parseSpokenNumber('fifty five'), 55);
      expect(parseSpokenNumber('one hundred'), 100);
      expect(parseSpokenNumber('75%'), 75);
      expect(parseSpokenNumber('for'), 4);
      expect(parseSpokenNumber('nothing'), isNull);
    });
  });

  group('app name (R4)', () {
    test('0, 1, 15, 16 characters', () {
      expect(validateAppName('').ok, isFalse);
      expect(validateAppName('   ').ok, isFalse);
      expect(validateAppName('L').ok, isTrue);
      expect(validateAppName('Phathutshedzo').ok, isTrue);
      expect(validateAppName('A' * 15).ok, isTrue);
      expect(validateAppName('A' * 16).ok, isFalse);
      expect(validateAppName('  Lulama  ').value, 'Lulama');
    });
  });

  group('discovery (9)', () {
    test('picks only unplayed songs and alternates song / album', () {
      final lib = [t(1, plays: 3), t(2, albumId: 2), t(3, albumId: 3), t(4, albumId: 3)];
      final a = pickDiscovery(tracks: lib, recentIds: const [], lastKind: DiscoveryKind.album, labelIndex: 0, rng: math.Random(1));
      expect(a.mode, DiscoveryMode.unplayed);
      expect(a.kind, DiscoveryKind.song);
      expect(a.track!.playCount, 0);
      final b = pickDiscovery(tracks: lib, recentIds: a.recentIds, lastKind: a.kind, labelIndex: 1, rng: math.Random(1));
      expect(b.kind, DiscoveryKind.album);
      expect(b.label, discoveryLabels[3]);
    });

    test('avoids the last 10 picks while others remain', () {
      final lib = [for (var i = 1; i <= 12; i++) t(i, albumId: i)];
      final recent = [for (var i = 1; i <= 10; i++) i];
      for (var s = 0; s < 20; s++) {
        final p = pickDiscovery(tracks: lib, recentIds: recent, lastKind: DiscoveryKind.album, labelIndex: 0, rng: math.Random(s));
        expect([11, 12], contains(p.track!.id));
        expect(p.recentIds.length, 10);
      }
    });

    test('everything played → rediscover; empty → Add music', () {
      final played = [t(1, plays: 5, last: DateTime.now().millisecondsSinceEpoch), t(2, plays: 1)];
      final r = pickDiscovery(tracks: played, recentIds: const [], lastKind: DiscoveryKind.song, labelIndex: 0);
      expect(r.mode, DiscoveryMode.rediscover);
      expect(r.track!.id, 2);
      final e = pickDiscovery(tracks: const [], recentIds: const [], lastKind: DiscoveryKind.song, labelIndex: 0);
      expect(e.mode, DiscoveryMode.empty);
      expect(e.track, isNull);
    });
  });

  group('queue ops', () {
    const q = QueueState([10, 20, 30, 40], 1);
    test('play next', () {
      expect(playNext(q, 99).ids, [10, 20, 99, 30, 40]);
      expect(playNext(q, 40).ids, [10, 20, 40, 30]);
      expect(playNext(q, 10).ids, [20, 10, 30, 40]);
      expect(playNext(q, 10).index, 0);
    });
    test('remove keeps the current song', () {
      expect(removeAt(q, 0).currentId, 20);
      expect(removeAt(q, 3).currentId, 20);
    });
    test('move keeps the current song', () {
      final m = move(q, 3, 0);
      expect(m.ids, [40, 10, 20, 30]);
      expect(m.currentId, 20);
      expect(move(q, 1, 3).currentId, 20);
    });
    test('clear and shuffle', () {
      expect(clearUpNext(q).ids, [20]);
      final s = shuffleKeepingCurrent(q, math.Random(3));
      expect(s.ids.first, 20);
      expect(s.ids.toSet(), q.ids.toSet());
    });
    test('add to end', () => expect(addToEnd(q, 5).ids.last, 5));
  });

  group('lyrics', () {
    const raw = '[ar:Someone]\n[00:01.00]The city hums\n[00:05.50][00:20.00]Chorus\n[00:10.25] Streetlights\nno tag here';
    test('parse + order + repeated tags', () {
      final l = parseLrc(raw);
      expect(l.map((e) => e.text), ['The city hums', 'Chorus', 'Streetlights', 'Chorus']);
      expect(l[1].time, const Duration(seconds: 5, milliseconds: 500));
    });
    test('active line', () {
      final l = parseLrc(raw);
      expect(activeLyricIndex(l, Duration.zero), -1);
      expect(activeLyricIndex(l, const Duration(seconds: 6)), 1);
      expect(activeLyricIndex(l, const Duration(seconds: 30)), 3);
    });
    test('round trip', () => expect(parseLrc(serializeLrc(parseLrc(raw))).length, 4));
  });

  group('colour', () {
    test('contrast', () {
      expect(contrastRatio(const Color(0xFFFFFFFF), const Color(0xFF000000)), closeTo(21, 0.01));
      expect(contrastRatio(const Color(0xFFD4FF24), const Color(0xFF030407)), greaterThan(4.5));
      expect(onColor(const Color(0xFFD4FF24)), const Color(0xFF030407));
      expect(onColor(const Color(0xFF1558C9)), const Color(0xFFFFFFFF));
    });
    test('hex', () {
      expect(parseHex('#030407'), const Color(0xFF030407));
      expect(parseHex('fff'), const Color(0xFFFFFFFF));
      expect(parseHex('zz'), isNull);
      expect(toHex(const Color(0xFFD4FF24)), '#D4FF24');
    });
    test('skin share code round-trips', () {
      final s = skinPresets[2].copyWith(name: 'Phathu Night', cornerScale: 1.2);
      final back = decodeSkinCode(encodeSkinCode(s));
      expect(back, s);
      expect(decodeSkinCode('LULAMA1:nonsense'), isNull);
    });
  });

  group('sleep + sound', () {
    test('fade factor over last 10 s', () {
      expect(fadeFactor(const Duration(seconds: 30)), 1);
      expect(fadeFactor(const Duration(seconds: 5)), 0.5);
      expect(fadeFactor(Duration.zero), 0);
    });
    test('bass lifts the low bands and adds headroom', () {
      final g = effectiveGains(const [0, 0, 0, 0, 0], 10);
      expect(g[0], 10);
      expect(g[1], 6);
      expect(g[2], 0);
      expect(headroomFor(g), lessThan(1));
      expect(headroomFor(const [0, 0, 0, 0, 0]), 1);
      expect(nearestDesignBand(62.5), 0);
      expect(nearestDesignBand(250), 1);
      expect(nearestDesignBand(14000), 4);
    });
  });

  test('quotes: pinned wins, no repeat within a week', () {
    expect(pickQuote(bundled: const ['a'], custom: const [], shownAt: const {}, pinned: 'mine').text, 'mine');
    final now = DateTime(2026, 11, 19);
    final r = pickQuote(bundled: const ['a', 'b'], custom: const [], shownAt: {'a': now.millisecondsSinceEpoch}, now: now);
    expect(r.text, 'b');
  });

  test('duration format', () {
    expect(fmtDuration(const Duration(seconds: 232)), '3:52');
    expect(fmtDuration(const Duration(hours: 1, seconds: 9)), '1:00:09');
    expect(fmtCount(1284), '1,284');
  });
}
