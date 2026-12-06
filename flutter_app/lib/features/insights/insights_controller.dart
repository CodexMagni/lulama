import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../audio/player_controller.dart';
import '../../core/logic/listening_insights.dart';
import '../../data/models/play_event.dart';
import '../../data/models/track.dart';
import '../../data/repositories/library_repository.dart';

/// Reads play history from the phone's database: plays in [fromMs, toMs).
/// Tests replace this with a list.
typedef PlaysBetween = Future<List<PlayEvent>> Function(int fromMs, int toMs);

final playsBetweenProvider = Provider<PlaysBetween>((ref) => ref.watch(dbProvider).playsBetween);

/// Clock for the insight screens (tests pin it).
final insightsNowProvider = Provider<DateTime Function()>((_) => DateTime.now);

Map<int, Track> _byId(Ref ref) => ref.watch(libraryProvider.select((l) => l.byId));

// ── Stats ──────────────────────────────────────────────────────────────────

class StatsPeriodNotifier extends Notifier<StatsPeriod> {
  @override
  StatsPeriod build() => StatsPeriod.month;
  void set(StatsPeriod p) => state = p;
}

final statsPeriodProvider = NotifierProvider<StatsPeriodNotifier, StatsPeriod>(StatsPeriodNotifier.new);

final statsProvider = FutureProvider.autoDispose<ListeningStats>((ref) async {
  final (from, to) = ref.watch(statsPeriodProvider).range(ref.read(insightsNowProvider)());
  final events = await ref.read(playsBetweenProvider)(from.millisecondsSinceEpoch, to.millisecondsSinceEpoch);
  return ListeningStats.from(events, _byId(ref));
});

// ── On this day ────────────────────────────────────────────────────────────

final onThisDayProvider = FutureProvider.autoDispose<List<OnThisDay>>((ref) async {
  final now = ref.read(insightsNowProvider)();
  final read = ref.read(playsBetweenProvider);
  final events = <PlayEvent>[
    for (final (from, to) in onThisDayRanges(now)) ...await read(from, to),
  ];
  return onThisDay(events, _byId(ref), now);
});

// ── Mood mixes ─────────────────────────────────────────────────────────────

/// Mixes with enough songs, the one for this time of day first. Recomputed
/// when the song changes (new history) or the library changes.
final moodMixesProvider = FutureProvider.autoDispose<List<(Mood, List<Track>)>>((ref) async {
  ref.watch(currentTrackProvider.select((t) => t?.id));
  final tracks = ref.watch(libraryProvider.select((l) => l.tracks));
  final now = ref.read(insightsNowProvider)();
  final events = await ref.read(playsBetweenProvider)(
    now.subtract(const Duration(days: 120)).millisecondsSinceEpoch,
    now.add(const Duration(days: 1)).millisecondsSinceEpoch,
  );
  final first = Mood.forTime(now);
  final order = [first, ...Mood.values.where((m) => m != first)];
  return [
    for (final m in order)
      if (moodMix(m, events, tracks, now) case final mix when mix.length >= moodMinimum) (m, mix),
  ];
});

// ── Recap ──────────────────────────────────────────────────────────────────

final recapProvider = FutureProvider.autoDispose.family<Recap?, int>((ref, year) async {
  final read = ref.read(playsBetweenProvider);
  final start = DateTime(year).millisecondsSinceEpoch;
  final events = await read(start, DateTime(year + 1).millisecondsSinceEpoch);
  final before = await read(DateTime(year - 2).millisecondsSinceEpoch, start);
  return recapFor(year, events, _byId(ref), before: before);
});

/// The year whose recap Stats offers: this year from 1 December, otherwise
/// last year.
int recapYear(DateTime now) => now.month == 12 ? now.year : now.year - 1;
