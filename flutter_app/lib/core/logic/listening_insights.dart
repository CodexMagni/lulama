import '../../data/models/play_event.dart';
import '../../data/models/track.dart';
import 'rediscover.dart';

// Everything here is plain counting over the phone's own play history
// (play_history). No AI, no network, no guessing about the audio itself.

// ── Periods ────────────────────────────────────────────────────────────────

enum StatsPeriod {
  week('This week'),
  month('This month'),
  year('This year'),
  all('All time');

  const StatsPeriod(this.label);
  final String label;

  /// [from, to) in local time. "All time" starts at the epoch.
  (DateTime, DateTime) range(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final end = today.add(const Duration(days: 1));
    return switch (this) {
      week => (today.subtract(Duration(days: today.weekday - 1)), end),
      month => (DateTime(now.year, now.month), end),
      year => (DateTime(now.year), end),
      all => (DateTime.fromMillisecondsSinceEpoch(0), end),
    };
  }
}

// ── Stats ──────────────────────────────────────────────────────────────────

class ListeningStats {
  const ListeningStats({
    required this.plays,
    required this.skips,
    required this.completed,
    required this.listened,
    required this.topSongs,
    required this.topArtists,
    required this.byHour,
    required this.byWeekday,
    required this.activeDays,
    required this.longestStreak,
  });

  /// Every play (including skips).
  final int plays;
  final int skips;
  final int completed;
  final Duration listened;

  /// Most played songs (skips don't count), with their play count.
  final List<(Track, int)> topSongs;

  /// Artists by time listened.
  final List<(String, Duration)> topArtists;

  /// Minutes listened in each hour of the day, 0..23.
  final List<int> byHour;

  /// Minutes listened on each weekday, Monday first.
  final List<int> byWeekday;

  /// Days with at least one play, and the longest run of such days.
  final int activeDays;
  final int longestStreak;

  bool get isEmpty => plays == 0;
  double get skipRate => plays == 0 ? 0 : skips / plays;

  /// The hour with the most listening, or null when there is none.
  int? get busiestHour => _argMax(byHour);
  int? get busiestWeekday => _argMax(byWeekday);

  static ListeningStats from(List<PlayEvent> events, Map<int, Track> byId, {int top = 10}) {
    var skips = 0, completed = 0, ms = 0;
    final songPlays = <int, int>{};
    final artistMs = <String, int>{};
    final hour = List<int>.filled(24, 0);
    final weekday = List<int>.filled(7, 0);
    final days = <int>{};
    for (final e in events) {
      ms += e.listenedMs;
      if (e.skipped) {
        skips++;
      } else {
        songPlays[e.trackId] = (songPlays[e.trackId] ?? 0) + 1;
      }
      if (e.completed) completed++;
      final t = byId[e.trackId];
      if (t != null) artistMs[t.artist] = (artistMs[t.artist] ?? 0) + e.listenedMs;
      final d = e.started;
      final minutes = e.listenedMs ~/ 60000;
      hour[d.hour] += minutes;
      weekday[d.weekday - 1] += minutes;
      days.add(_dayNumber(d));
    }
    final songs = [
      for (final MapEntry(:key, :value) in songPlays.entries)
        if (byId[key] case final t?) (t, value),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    final artists = [for (final MapEntry(:key, :value) in artistMs.entries) (key, Duration(milliseconds: value))]
      ..sort((a, b) => b.$2.compareTo(a.$2));
    return ListeningStats(
      plays: events.length,
      skips: skips,
      completed: completed,
      listened: Duration(milliseconds: ms),
      topSongs: songs.take(top).toList(),
      topArtists: artists.where((a) => a.$1 != 'Unknown artist').take(top).toList(),
      byHour: hour,
      byWeekday: weekday,
      activeDays: days.length,
      longestStreak: longestRun(days),
    );
  }
}

int? _argMax(List<int> xs) {
  var best = -1, at = -1;
  for (var i = 0; i < xs.length; i++) {
    if (xs[i] > best) (best, at) = (xs[i], i);
  }
  return best > 0 ? at : null;
}

/// Days since the epoch in local time (DST-safe: built from y/m/d in UTC).
int _dayNumber(DateTime d) => DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;

/// Longest run of consecutive day numbers.
int longestRun(Set<int> days) {
  var best = 0;
  for (final d in days) {
    if (days.contains(d - 1)) continue;
    var n = 1;
    while (days.contains(d + n)) {
      n++;
    }
    if (n > best) best = n;
  }
  return best;
}

// ── On this day ────────────────────────────────────────────────────────────

class OnThisDay {
  const OnThisDay({required this.yearsAgo, required this.tracks});
  final int yearsAgo;

  /// What you played that day, most-heard first.
  final List<Track> tracks;

  String get title => yearsAgo == 1 ? 'A year ago today' : '$yearsAgo years ago today';
}

/// For each earlier year, the songs you played on today's date. Years with
/// nothing played are left out; newest year first. 29 February is matched
/// only in leap years.
List<OnThisDay> onThisDay(List<PlayEvent> events, Map<int, Track> byId, DateTime now, {int perYear = 12}) {
  final byYear = <int, Map<int, int>>{};
  for (final e in events) {
    final d = e.started;
    if (d.month != now.month || d.day != now.day || d.year >= now.year || e.skipped) continue;
    final m = byYear.putIfAbsent(d.year, () => {});
    m[e.trackId] = (m[e.trackId] ?? 0) + e.listenedMs;
  }
  final years = byYear.keys.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final y in years)
      if (_ranked(byYear[y]!, byId).take(perYear).toList() case final ts when ts.isNotEmpty) OnThisDay(yearsAgo: now.year - y, tracks: ts),
  ];
}

List<Track> _ranked(Map<int, int> score, Map<int, Track> byId) {
  final ids = score.keys.toList()..sort((a, b) => score[b]!.compareTo(score[a]!));
  return [for (final id in ids) ?byId[id]];
}

/// The [from, to) millisecond ranges for today's date in each of the last
/// [years] years: what the database is asked for.
List<(int, int)> onThisDayRanges(DateTime now, {int years = 2}) => [
      for (var y = 1; y <= years; y++)
        if (DateTime(now.year - y, now.month, now.day) case final d when d.month == now.month && d.day == now.day)
          (d.millisecondsSinceEpoch, d.add(const Duration(days: 1)).millisecondsSinceEpoch),
    ];

// ── Mood mixes ─────────────────────────────────────────────────────────────

enum Mood {
  morning('Morning', 'Songs you play between 5 and 11 in the morning'),
  focus('Focus', 'Songs you play through on weekdays, 9 to 5, without skipping'),
  workout('Workout', 'Your most-repeated upbeat songs from the last month'),
  lateNight('Late night', 'Songs you play between 10 at night and 4 in the morning'),
  forgotten('Forgotten favourites', 'Songs you loved but haven\'t played in a while');

  const Mood(this.title, this.how);
  final String title;

  /// Plain words for how the mix is chosen (shown in the app).
  final String how;

  /// The mood that suits the time [now] best, for the top of Home.
  static Mood forTime(DateTime now) {
    final h = now.hour;
    if (h >= 22 || h < 4) return lateNight;
    if (h >= 5 && h < 11) return morning;
    if (now.weekday <= 5 && h >= 9 && h < 17) return focus;
    if (h >= 17 && h < 20) return workout;
    return forgotten;
  }
}

/// A mix needs at least this many songs to be worth showing.
const moodMinimum = 5;

const _upbeat = ['dance', 'house', 'amapiano', 'gqom', 'kwaito', 'hip hop', 'hip-hop', 'rap', 'electro', 'edm', 'techno', 'drum', 'rock', 'pop', 'afro', 'reggaeton', 'trap', 'workout'];

/// Up to [size] songs for [mood], from your own history only. Fewer than
/// [moodMinimum] means "not enough listening yet".
List<Track> moodMix(Mood mood, List<PlayEvent> events, List<Track> library, DateTime now, {int size = 30}) {
  final byId = {for (final t in library) t.id: t};
  final score = <int, double>{};
  void add(int id, double s) => score[id] = (score[id] ?? 0) + s;
  switch (mood) {
    case Mood.morning || Mood.lateNight:
      final inWindow = mood == Mood.morning ? (int h) => h >= 5 && h < 11 : (int h) => h >= 22 || h < 4;
      for (final e in events) {
        if (!e.skipped && inWindow(e.started.hour)) add(e.trackId, e.completed ? 1 : 0.5);
      }
    case Mood.focus:
      final skipped = <int>{for (final e in events) if (e.skipped) e.trackId};
      for (final e in events) {
        final d = e.started;
        if (e.completed && d.weekday <= 5 && d.hour >= 9 && d.hour < 17 && !skipped.contains(e.trackId)) add(e.trackId, 1);
      }
    case Mood.workout:
      final since = now.subtract(const Duration(days: 30)).millisecondsSinceEpoch;
      for (final e in events) {
        if (!e.completed || e.startedMs < since) continue;
        final g = byId[e.trackId]?.genre?.toLowerCase() ?? '';
        add(e.trackId, _upbeat.any(g.contains) ? 2 : 1);
      }
      // Repeats only: one play is not a pattern.
      score.removeWhere((_, s) => s < 2);
    case Mood.forgotten:
      return forgottenGems(library, now: now).take(size).toList();
  }
  final ids = score.keys.where(byId.containsKey).toList()..sort((a, b) => score[b]!.compareTo(score[a]!));
  return [for (final id in ids.take(size)) byId[id]!];
}

// ── Yearly recap ───────────────────────────────────────────────────────────

class Recap {
  const Recap({
    required this.year,
    required this.stats,
    required this.topAlbum,
    required this.busiestMonth,
    required this.newArtists,
  });

  final int year;
  final ListeningStats stats;
  final (String, String)? topAlbum; // (title, artist)

  /// 1..12, or null.
  final int? busiestMonth;

  /// Artists heard for the first time this year (within the history kept).
  final int newArtists;

  int get minutes => stats.listened.inMinutes;
}

/// A recap needs this many plays in the year, or it would say very little.
const recapMinimumPlays = 20;

/// The recap for [year], or null when there isn't enough listening.
/// [before] is the history before that year (for "new artists").
Recap? recapFor(int year, List<PlayEvent> yearEvents, Map<int, Track> byId, {List<PlayEvent> before = const []}) {
  final events = [for (final e in yearEvents) if (e.started.year == year) e];
  if (events.length < recapMinimumPlays) return null;
  final stats = ListeningStats.from(events, byId, top: 5);
  final albumMs = <(String, String), int>{};
  final monthMs = List<int>.filled(12, 0);
  for (final e in events) {
    monthMs[e.started.month - 1] += e.listenedMs;
    final t = byId[e.trackId];
    if (t != null && t.album.isNotEmpty) albumMs[(t.album, t.artist)] = (albumMs[(t.album, t.artist)] ?? 0) + e.listenedMs;
  }
  final topAlbum = albumMs.isEmpty ? null : (albumMs.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key;
  final m = _argMax(monthMs);
  final known = <String>{for (final e in before) ?byId[e.trackId]?.artist};
  final heard = <String>{for (final e in events) ?byId[e.trackId]?.artist}..remove('Unknown artist');
  return Recap(year: year, stats: stats, topAlbum: topAlbum, busiestMonth: m == null ? null : m + 1, newArtists: heard.difference(known).length);
}
