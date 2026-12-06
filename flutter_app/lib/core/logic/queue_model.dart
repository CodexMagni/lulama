import 'dart:math' as math;

/// The queue as the Up Next timeline sees it: song ids in play order, the
/// current index, and which entries the person added by hand ("Playing
/// next"). Pure: the audio handler applies each result to the player.
///
/// Invariant kept by every operation: hand-added songs that are still to
/// come form one block straight after the current song, so the timeline can
/// show them as their own group without changing the play order.
class QueueModel {
  QueueModel(this.ids, this.manual, this.index) : assert(ids.length == manual.length);

  /// A fresh queue from an album, playlist, mix…: nothing added by hand.
  factory QueueModel.fresh(List<int> ids, int index) =>
      QueueModel(List.of(ids), List.filled(ids.length, false), ids.isEmpty ? 0 : index.clamp(0, ids.length - 1));

  final List<int> ids;
  final List<bool> manual;
  final int index;

  int get length => ids.length;
  bool get isEmpty => ids.isEmpty;

  /// First position after the hand-added block that follows the current song.
  int get manualEnd {
    var i = index + 1;
    while (i < ids.length && manual[i]) {
      i++;
    }
    return i;
  }

  @override
  String toString() => 'QueueModel($ids, manual: $manual, index: $index)';
}

/// Straight after the current song, at the front of "Playing next".
QueueModel playNext(QueueModel q, int id) {
  if (q.isEmpty) return QueueModel([id], [true], 0);
  var m = q;
  final later = q.ids.indexOf(id, q.index + 1);
  if (later >= 0) m = removeAt(m, later);
  if (m.ids[m.index] == id) return m;
  return insertAt(m, m.index + 1, id, manual: true);
}

/// At the end of "Playing next" (before the rest of the album or playlist).
QueueModel addToQueue(QueueModel q, int id) {
  if (q.isEmpty) return QueueModel([id], [true], 0);
  return insertAt(q, q.manualEnd, id, manual: true);
}

/// Songs added by the app (Radio refills): at the very end, not by hand.
QueueModel append(QueueModel q, List<int> ids) =>
    QueueModel([...q.ids, ...ids], [...q.manual, ...List.filled(ids.length, false)], q.isEmpty ? 0 : q.index);

/// Puts a song back where it was (Undo after a remove).
QueueModel insertAt(QueueModel q, int at, int id, {required bool manual}) {
  final pos = at.clamp(0, q.length);
  final ids = [...q.ids]..insert(pos, id);
  final flags = [...q.manual]..insert(pos, manual);
  final index = q.isEmpty ? 0 : (pos <= q.index ? q.index + 1 : q.index);
  return _tidy(QueueModel(ids, flags, index));
}

/// Removes any song except the one playing.
QueueModel removeAt(QueueModel q, int at) {
  if (at < 0 || at >= q.length || at == q.index) return q;
  final ids = [...q.ids]..removeAt(at);
  final flags = [...q.manual]..removeAt(at);
  return QueueModel(ids, flags, at < q.index ? q.index - 1 : q.index);
}

/// Moves a song. A song dropped inside "Playing next" joins it; one dropped
/// among the album's songs leaves it. The playing song keeps playing.
QueueModel move(QueueModel q, int from, int to) {
  if (from == to || from < 0 || to < 0 || from >= q.length || to >= q.length) return q;
  final wasManual = q.manual[from];
  final ids = [...q.ids];
  final flags = [...q.manual];
  final id = ids.removeAt(from);
  flags.removeAt(from);
  var index = q.index;
  if (from == q.index) {
    index = to;
  } else if (from < q.index && to >= q.index) {
    index--;
  } else if (from > q.index && to <= q.index) {
    index++;
  }
  // Size of "Playing next" without the moved song.
  var block = 0;
  if (from != q.index) {
    final cur = from < q.index ? q.index - 1 : q.index;
    while (cur + 1 + block < flags.length && flags[cur + 1 + block]) {
      block++;
    }
  }
  ids.insert(to, id);
  flags.insert(to, to > index && (to <= index + block || (to == index + block + 1 && wasManual)));
  return _tidy(QueueModel(ids, flags, index));
}

/// Removes everything after the playing song.
QueueModel clearUpcoming(QueueModel q) =>
    q.isEmpty ? q : QueueModel(q.ids.sublist(0, q.index + 1), q.manual.sublist(0, q.index + 1), q.index);

/// Shuffles only the album or playlist songs still to come. Played songs,
/// the playing song and "Playing next" stay exactly where they are.
QueueModel shuffleUpcoming(QueueModel q, math.Random random) {
  if (q.isEmpty) return q;
  final keep = q.manualEnd;
  final rest = q.ids.sublist(keep)..shuffle(random);
  return QueueModel([...q.ids.sublist(0, keep), ...rest], [...q.manual.sublist(0, keep), ...List.filled(rest.length, false)], q.index);
}

/// Undoes [shuffleUpcoming]: the songs still to come go back to their
/// [original] order. Songs added since stay at the end.
QueueModel unshuffleUpcoming(QueueModel q, List<int> original) {
  if (q.isEmpty) return q;
  final keep = q.manualEnd;
  final rest = q.ids.sublist(keep);
  final left = List.of(rest);
  final ordered = <int>[];
  for (final id in original) {
    if (left.remove(id)) ordered.add(id);
  }
  ordered.addAll(left);
  return QueueModel([...q.ids.sublist(0, keep), ...ordered], [...q.manual.sublist(0, keep), ...List.filled(ordered.length, false)], q.index);
}

/// Played songs and the playing song are never "Playing next"; hand-added
/// songs after the block lose the flag so the block stays one piece.
QueueModel _tidy(QueueModel q) {
  final flags = [...q.manual];
  for (var i = 0; i <= q.index && i < flags.length; i++) {
    flags[i] = false;
  }
  var i = q.index + 1;
  while (i < flags.length && flags[i]) {
    i++;
  }
  for (; i < flags.length; i++) {
    flags[i] = false;
  }
  return QueueModel(q.ids, flags, q.index);
}

/// The part of a long queue to remember for the next launch: up to
/// [before] played songs, the playing one, and what comes next, at most
/// [max] in all. Returns the window's start.
int resumeWindowStart(int length, int index, {int max = 500, int before = 100}) {
  if (length <= max) return 0;
  final start = math.max(0, index - before);
  return math.min(start, length - max);
}

/// The saved queue after a restart, minus songs deleted since. The index
/// moves with the songs that are left, so the same song comes back (or the
/// next one, if it was deleted: then [sameSong] is false and playback should
/// start from 0:00).
({QueueModel queue, bool sameSong}) restoreQueue(List<int> saved, List<bool> manual, int index, Set<int> available) {
  final ids = <int>[];
  final flags = <bool>[];
  var newIndex = 0;
  for (var i = 0; i < saved.length; i++) {
    if (i == index) newIndex = ids.length;
    if (!available.contains(saved[i])) continue;
    ids.add(saved[i]);
    flags.add(i < manual.length && manual[i]);
  }
  final same = index >= 0 && index < saved.length && available.contains(saved[index]);
  if (ids.isEmpty) return (queue: QueueModel.fresh(const [], 0), sameSong: false);
  return (queue: _tidy(QueueModel(ids, flags, newIndex.clamp(0, ids.length - 1))), sameSong: same);
}
