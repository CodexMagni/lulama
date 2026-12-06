import 'package:flutter_test/flutter_test.dart';
import 'package:lulama/core/logic/listening_insights.dart';
import 'package:lulama/data/models/play_event.dart';
import 'package:lulama/data/models/track.dart';

Track _t(int id, {String artist = 'A', String album = 'X', String? genre, int plays = 0, int? last, bool liked = false}) => Track(
      id: id,
      uri: 'u$id',
      title: 'Song $id',
      artist: artist,
      album: album,
      albumId: album.hashCode,
      durationMs: 200000,
      genre: genre,
      playCount: plays,
      lastPlayedMs: last,
      liked: liked,
    );

PlayEvent _p(int id, DateTime at, {int ms = 200000, bool? done}) =>
    PlayEvent(trackId: id, startedMs: at.millisecondsSinceEpoch, listenedMs: ms, completed: done ?? ms >= 160000);

void main() {
  final lib = [
    _t(1, artist: 'Kelvin Momo', album: 'Sewe', genre: 'Amapiano'),
    _t(2, artist: 'Kelvin Momo', album: 'Sewe'),
    _t(3, artist: 'Mick Man', album: 'Dreams', genre: 'Jazz'),
    _t(4, artist: 'Unknown artist'),
    _t(5, artist: 'Sjava', album: 'Isibuko', genre: 'Afro pop'),
    _t(6, artist: 'Sjava', album: 'Isibuko'),
  ];
  final byId = {for (final t in lib) t.id: t};

  group('stats', () {
    test('counts plays, skips, time, top songs and artists', () {
      final d = DateTime(2026, 3, 2, 8); // Monday 08:00
      final s = ListeningStats.from([
        _p(1, d),
        _p(1, d.add(const Duration(hours: 1))),
        _p(2, d.add(const Duration(hours: 2)), ms: 10000), // skip
        _p(3, DateTime(2026, 3, 3, 22), ms: 120000), // Tuesday 22:00, partial
        _p(4, DateTime(2026, 3, 4, 22)),
      ], byId);
      expect(s.plays, 5);
      expect(s.skips, 1);
      expect(s.completed, 3);
      expect(s.skipRate, closeTo(0.2, 1e-9));
      expect(s.listened, const Duration(milliseconds: 200000 * 3 + 10000 + 120000));
      expect(s.topSongs.first.$1.id, 1);
      expect(s.topSongs.first.$2, 2);
      expect(s.topSongs.map((e) => e.$1.id), isNot(contains(2)), reason: 'skips are not plays of a song you like');
      expect(s.topArtists.first.$1, 'Kelvin Momo');
      expect(s.topArtists.map((e) => e.$1), isNot(contains('Unknown artist')));
      expect(s.byHour[8], 3);
      expect(s.byWeekday[0], 3 + 3 + 0, reason: 'Monday, whole minutes');
      expect(s.busiestHour, isIn([8, 22]));
      expect(s.activeDays, 3);
      expect(s.longestStreak, 3);
    });

    test('empty history is empty, not an error', () {
      final s = ListeningStats.from(const [], byId);
      expect(s.isEmpty, isTrue);
      expect(s.skipRate, 0);
      expect(s.busiestHour, isNull);
      expect(s.longestStreak, 0);
    });

    test('streak counts consecutive days only, across a month end', () {
      expect(longestRun({}), 0);
      final days = [DateTime(2026, 1, 30), DateTime(2026, 1, 31), DateTime(2026, 2, 1), DateTime(2026, 2, 5)];
      final s = ListeningStats.from([for (final d in days) _p(1, d.add(const Duration(hours: 12)))], byId);
      expect(s.longestStreak, 3);
      expect(s.activeDays, 4);
    });

    test('periods start on Monday, the 1st and 1 January', () {
      final now = DateTime(2026, 12, 6, 15); // Sunday
      expect(StatsPeriod.week.range(now).$1, DateTime(2026, 11, 30));
      expect(StatsPeriod.month.range(now).$1, DateTime(2026, 12));
      expect(StatsPeriod.year.range(now).$1, DateTime(2026));
      expect(StatsPeriod.week.range(now).$2, DateTime(2026, 12, 7));
    });
  });

  group('on this day', () {
    final now = DateTime(2026, 12, 6, 10);
    test('songs from the same date in earlier years, newest year first, skips left out', () {
      final r = onThisDay([
        _p(1, DateTime(2025, 12, 6, 9)),
        _p(3, DateTime(2025, 12, 6, 20), ms: 190000),
        _p(2, DateTime(2025, 12, 6, 21), ms: 5000), // skip
        _p(5, DateTime(2024, 12, 6, 7)),
        _p(6, DateTime(2025, 12, 7, 9)), // other day
        _p(1, DateTime(2026, 12, 6, 8)), // this year: not a memory
      ], byId, now);
      expect(r.map((o) => o.yearsAgo), [1, 2]);
      expect(r.first.title, 'A year ago today');
      expect(r[1].title, '2 years ago today');
      expect(r.first.tracks.map((t) => t.id), [1, 3], reason: 'most heard first');
      expect(r.first.tracks.map((t) => t.id), isNot(contains(2)));
    });

    test('nothing played on this date gives nothing', () {
      expect(onThisDay([_p(1, DateTime(2025, 12, 5))], byId, now), isEmpty);
    });

    test('29 February only matches leap years', () {
      final ranges = onThisDayRanges(DateTime(2028, 2, 29), years: 4);
      expect(ranges.length, 1, reason: 'only 2024 had a 29 February');
      expect(DateTime.fromMillisecondsSinceEpoch(ranges.single.$1), DateTime(2024, 2, 29));
      expect(onThisDayRanges(now).length, 2);
    });
  });

  group('mood mixes', () {
    final now = DateTime(2026, 12, 6, 10);
    test('morning and late night follow the hours you play songs', () {
      final ev = [
        for (var i = 0; i < 3; i++) _p(1, DateTime(2026, 11, 10 + i, 7)),
        _p(2, DateTime(2026, 11, 10, 9)),
        _p(3, DateTime(2026, 11, 10, 23)),
        _p(5, DateTime(2026, 11, 11, 2)),
        _p(6, DateTime(2026, 11, 11, 7), ms: 4000), // skipped: not counted
      ];
      expect(moodMix(Mood.morning, ev, lib, now).map((t) => t.id), [1, 2]);
      expect(moodMix(Mood.lateNight, ev, lib, now).map((t) => t.id).toSet(), {3, 5});
    });

    test('focus: finished on weekdays 9-5, never a song you skip', () {
      final ev = [
        _p(1, DateTime(2026, 11, 9, 10)), // Monday
        _p(2, DateTime(2026, 11, 9, 11)),
        _p(2, DateTime(2026, 11, 9, 12), ms: 5000), // skipped once: out
        _p(3, DateTime(2026, 11, 8, 10)), // Sunday: out
      ];
      expect(moodMix(Mood.focus, ev, lib, now).map((t) => t.id), [1]);
    });

    test('workout: repeats from the last month, upbeat genres first', () {
      final ev = [
        for (var i = 0; i < 2; i++) _p(3, DateTime(2026, 11, 20 + i)), // jazz, 2 repeats -> 2
        for (var i = 0; i < 2; i++) _p(1, DateTime(2026, 11, 20 + i)), // amapiano -> 4
        _p(5, DateTime(2026, 11, 20)), // once, afro pop -> 2 (counts: upbeat)
        _p(6, DateTime(2026, 11, 20)), // once, no genre -> 1: out
        for (var i = 0; i < 4; i++) _p(2, DateTime(2026, 9, 1 + i)), // too long ago
      ];
      expect(moodMix(Mood.workout, ev, lib, now).map((t) => t.id).toList(), [1, 3, 5]);
    });

    test('forgotten favourites reuse the Rediscover rule', () {
      final old = DateTime(2026, 6, 1).millisecondsSinceEpoch;
      final l = [...lib, _t(9, plays: 5, last: old), _t(10, liked: true, plays: 1, last: old), _t(11, plays: 1, last: old)];
      expect(moodMix(Mood.forgotten, const [], l, now).map((t) => t.id), [10, 9]);
    });

    test('the mood for the time of day', () {
      expect(Mood.forTime(DateTime(2026, 12, 7, 7)), Mood.morning);
      expect(Mood.forTime(DateTime(2026, 12, 7, 14)), Mood.focus, reason: 'Monday afternoon');
      expect(Mood.forTime(DateTime(2026, 12, 6, 14)), Mood.forgotten, reason: 'Sunday afternoon');
      expect(Mood.forTime(DateTime(2026, 12, 7, 18)), Mood.workout);
      expect(Mood.forTime(DateTime(2026, 12, 7, 23)), Mood.lateNight);
      expect(Mood.forTime(DateTime(2026, 12, 7, 2)), Mood.lateNight);
    });
  });

  group('recap', () {
    test('needs 20 plays in the year', () {
      final ev = [for (var i = 0; i < 19; i++) _p(1, DateTime(2026, 1, 1 + i))];
      expect(recapFor(2026, ev, byId), isNull);
    });

    test('top album, busiest month and new artists', () {
      final ev = [
        for (var i = 0; i < 12; i++) _p(1, DateTime(2026, 3, 1 + i)),
        for (var i = 0; i < 6; i++) _p(3, DateTime(2026, 7, 1 + i)),
        for (var i = 0; i < 4; i++) _p(5, DateTime(2026, 7, 10 + i)),
        _p(1, DateTime(2025, 3, 1)), // other year: ignored
      ];
      final r = recapFor(2026, ev, byId, before: [_p(1, DateTime(2025, 3, 1))])!;
      expect(r.stats.plays, 22);
      expect(r.topAlbum, ('Sewe', 'Kelvin Momo'));
      expect(r.busiestMonth, 3);
      expect(r.newArtists, 2, reason: 'Mick Man and Sjava are new; Kelvin Momo was heard before');
      expect(r.minutes, 22 * 200000 ~/ 60000);
    });
  });
}
