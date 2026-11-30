import 'dart:math' as math;

/// Pure queue operations. The audio handler mirrors their results into the
/// player's playlist. A queue is a list of track ids plus the current index.
class QueueState {
  const QueueState(this.ids, this.index);
  final List<int> ids;
  final int index;

  int? get currentId => index >= 0 && index < ids.length ? ids[index] : null;

  /// Songs after the current one.
  List<int> get upNext => index + 1 < ids.length ? ids.sublist(index + 1) : const [];

  @override
  String toString() => 'QueueState($ids, $index)';
}

/// Puts [id] straight after the current song (moving it if already queued later).
QueueState playNext(QueueState q, int id) {
  final ids = [...q.ids];
  var index = q.index;
  final existing = ids.indexOf(id);
  if (existing == index && index >= 0) return q;
  if (existing >= 0) {
    ids.removeAt(existing);
    if (existing < index) index--;
  }
  final pos = math.min(ids.length, index + 1);
  ids.insert(pos, id);
  return QueueState(ids, ids.length == 1 ? 0 : index);
}

QueueState addToEnd(QueueState q, int id) {
  final ids = [...q.ids, id];
  return QueueState(ids, q.ids.isEmpty ? 0 : q.index);
}

QueueState removeAt(QueueState q, int at) {
  if (at < 0 || at >= q.ids.length) return q;
  final ids = [...q.ids]..removeAt(at);
  var index = q.index;
  if (at < index) {
    index--;
  } else if (at == index) {
    index = math.min(index, ids.length - 1);
  }
  return QueueState(ids, ids.isEmpty ? 0 : math.max(0, index));
}

QueueState move(QueueState q, int from, int to) {
  if (from == to || from < 0 || to < 0 || from >= q.ids.length || to >= q.ids.length) return q;
  final current = q.currentId;
  final ids = [...q.ids];
  final item = ids.removeAt(from);
  ids.insert(to, item);
  var index = q.index;
  if (from == q.index) {
    index = to;
  } else if (from < q.index && to >= q.index) {
    index--;
  } else if (from > q.index && to <= q.index) {
    index++;
  }
  assert(current == null || ids[index] == current);
  return QueueState(ids, index);
}

/// Keeps only the current song.
QueueState clearUpNext(QueueState q) {
  final c = q.currentId;
  if (c == null) return const QueueState([], 0);
  return QueueState([c], 0);
}

/// Shuffles everything except the current song, which moves to the front.
QueueState shuffleKeepingCurrent(QueueState q, [math.Random? rng]) {
  if (q.ids.length <= 1) return q;
  final current = q.currentId;
  final rest = [...q.ids];
  if (current != null) rest.removeAt(q.index);
  rest.shuffle(rng ?? math.Random());
  return QueueState([?current, ...rest], 0);
}
