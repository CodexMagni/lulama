import 'package:flutter_test/flutter_test.dart';
import 'package:lulama/data/models/track.dart';
import 'package:lulama/data/repositories/long_track_positions.dart';
import 'package:lulama/data/repositories/settings_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

Track _t(int id, Duration len) => Track(id: id, uri: 'u$id', title: 'T$id', artist: 'A', album: 'B', albumId: 1, durationMs: len.inMilliseconds);

void main() {
  const min = Duration(minutes: 1);
  final mix = _t(1, const Duration(minutes: 62));
  final song = _t(2, const Duration(minutes: 4));

  Future<LongTrackPositions> store([Map<String, Object> init = const {}]) async {
    SharedPreferences.setMockInitialValues(init);
    return LongTrackPositions(await SharedPreferences.getInstance());
  }

  test('only tracks of 20 minutes or more, away from the start and end', () {
    expect(LongTrackPositions.worthKeeping(song, min * 2), isNull, reason: 'short songs start over');
    expect(LongTrackPositions.worthKeeping(_t(3, const Duration(minutes: 20)), min * 5), min * 5, reason: '20 min counts');
    expect(LongTrackPositions.worthKeeping(mix, const Duration(seconds: 20)), isNull, reason: 'barely started');
    expect(LongTrackPositions.worthKeeping(mix, const Duration(minutes: 61, seconds: 40)), isNull, reason: 'basically finished');
    expect(LongTrackPositions.worthKeeping(mix, min * 30), min * 30);
  });

  test('remembers, survives a restart, and forgets when finished', () async {
    final s = await store();
    s.remember(mix, min * 30);
    s.remember(song, min * 2);
    expect(s.positionFor(mix), min * 30);
    expect(s.positionFor(song), isNull);

    final again = LongTrackPositions(await SharedPreferences.getInstance());
    expect(again.positionFor(mix), min * 30, reason: 'kept on the phone');

    again.remember(mix, const Duration(minutes: 61, seconds: 50));
    expect(again.positionFor(mix), isNull, reason: 'finished: next time starts at the beginning');
  });

  test('keeps at most 200 tracks, dropping the oldest', () async {
    final s = await store();
    for (var i = 0; i < LongTrackPositions.keep + 5; i++) {
      s.remember(_t(100 + i, const Duration(hours: 1)), min * 10);
    }
    expect(s.positionFor(_t(100, const Duration(hours: 1))), isNull);
    expect(s.positionFor(_t(104, const Duration(hours: 1))), isNull);
    expect(s.positionFor(_t(105, const Duration(hours: 1))), min * 10);
    // Touching an old entry makes it newest.
    s.remember(_t(105, const Duration(hours: 1)), min * 11);
    s.remember(_t(999, const Duration(hours: 1)), min * 10);
    expect(s.positionFor(_t(105, const Duration(hours: 1))), min * 11);
    expect(s.positionFor(_t(106, const Duration(hours: 1))), isNull);
  });

  test('a damaged saved value is ignored, not a crash', () async {
    final s = await store({'longTrackPositions': 'not json'});
    expect(s.positionFor(mix), isNull);
    s.remember(mix, min * 25);
    expect(s.positionFor(mix), min * 25);
  });

  test('the setting is off by default and survives a round trip', () {
    expect(const AppSettings().resumeLongTracks, isFalse);
    final on = const AppSettings().copyWith(resumeLongTracks: true);
    expect(AppSettings.fromJson(on.toJson()).resumeLongTracks, isTrue);
    final off = const AppSettings().copyWith(resumeLongTracks: false);
    expect(AppSettings.fromJson(off.toJson()).resumeLongTracks, isFalse);
  });

  test('phones that saved the old default (on) start with it off', () {
    expect(AppSettings.fromJson(const {'resumeLongTracks': true}).resumeLongTracks, isFalse);
  });
}
