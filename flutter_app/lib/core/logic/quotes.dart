import 'dart:math' as math;

/// Motivational line under the greeting. 60+ bundled lines, user lines,
/// a pinned line, and no repeat within 7 days.
class QuotePick {
  const QuotePick(this.text, this.shownAt);
  final String text;
  final Map<String, int> shownAt;
}

const _week = Duration(days: 7);

QuotePick pickQuote({
  required List<String> bundled,
  required List<String> custom,
  required Map<String, int> shownAt,
  String? pinned,
  DateTime? now,
  math.Random? rng,
}) {
  final t = (now ?? DateTime.now()).millisecondsSinceEpoch;
  if (pinned != null && pinned.isNotEmpty) return QuotePick(pinned, shownAt);
  final all = [...custom, ...bundled];
  if (all.isEmpty) return QuotePick('Keep moving. Your story is still being written.', shownAt);
  final eligible = all.where((q) => t - (shownAt[q] ?? 0) >= _week.inMilliseconds).toList();
  final pool = eligible.isNotEmpty ? eligible : all;
  final chosen = pool[(rng ?? math.Random()).nextInt(pool.length)];
  // Forget entries older than a week so the map stays small.
  final next = <String, int>{
    for (final e in shownAt.entries)
      if (t - e.value < _week.inMilliseconds) e.key: e.value,
    chosen: t,
  };
  return QuotePick(chosen, next);
}

String timeGreeting(DateTime now) {
  final h = now.hour;
  if (h < 5) return 'Up late';
  if (h < 12) return 'Good morning';
  if (h < 18) return 'Good afternoon';
  return 'Good evening';
}
