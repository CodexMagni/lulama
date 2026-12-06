import 'dart:math' as math;

import '../../data/models/track.dart';

/// One row of the Up Next timeline.
class TimelineEntry {
  const TimelineEntry(this.queueIndex, this.track);
  final int queueIndex;
  final Track track;
}

/// The queue as one timeline: Played (oldest first, newest just above the
/// playing song), Now playing, Playing next (added by hand) and the rest of
/// the source.
class QueueTimeline {
  const QueueTimeline({
    required this.played,
    required this.current,
    required this.playingNext,
    required this.fromSource,
    required this.remaining,
  });

  /// How many played songs show before "Show all history".
  static const collapsedPlayed = 3;

  final List<TimelineEntry> played;
  final TimelineEntry? current;
  final List<TimelineEntry> playingNext;
  final List<TimelineEntry> fromSource;

  /// Rest of the playing song plus every song still to come.
  final Duration remaining;

  int get upcomingCount => playingNext.length + fromSource.length;

  /// The played rows to show: the newest few, or all of them.
  List<TimelineEntry> shownPlayed({required bool expanded}) =>
      expanded ? played : played.sublist(math.max(0, played.length - collapsedPlayed));

  factory QueueTimeline.from(
    List<Track> tracks,
    List<bool> manual,
    int index, {
    Duration position = Duration.zero,
    Duration? currentDuration,
  }) {
    if (tracks.isEmpty || index < 0 || index >= tracks.length) {
      return const QueueTimeline(played: [], current: null, playingNext: [], fromSource: [], remaining: Duration.zero);
    }
    bool isManual(int i) => i < manual.length && manual[i];
    final next = <TimelineEntry>[];
    final source = <TimelineEntry>[];
    var i = index + 1;
    while (i < tracks.length && isManual(i)) {
      next.add(TimelineEntry(i, tracks[i]));
      i++;
    }
    for (; i < tracks.length; i++) {
      source.add(TimelineEntry(i, tracks[i]));
    }
    final curLength = currentDuration ?? tracks[index].duration;
    final left = curLength - position;
    var remaining = left.isNegative ? Duration.zero : left;
    for (final e in [...next, ...source]) {
      remaining += e.track.duration;
    }
    return QueueTimeline(
      played: [for (var p = 0; p < index; p++) TimelineEntry(p, tracks[p])],
      current: TimelineEntry(index, tracks[index]),
      playingNext: next,
      fromSource: source,
      remaining: remaining,
    );
  }
}

/// "1 hr 5 min left", "12 min left", "Under a minute left".
String remainingLabel(Duration d) {
  final mins = (d.inSeconds / 60).round();
  if (mins < 1) return 'Under a minute left';
  if (mins < 60) return '$mins min left';
  final h = mins ~/ 60, m = mins % 60;
  return m == 0 ? '$h hr left' : '$h hr $m min left';
}
