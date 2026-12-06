import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:lulama/core/logic/queue_model.dart';
import 'package:lulama/core/logic/queue_timeline.dart';
import 'package:lulama/data/models/track.dart';

Track _t(int id, {int secs = 180}) =>
    Track(id: id, uri: 'u$id', title: 'Song $id', artist: 'A', album: 'B', albumId: 1, durationMs: secs * 1000);

void main() {
  // Album 1..6, playing song 3 (index 2): played 1, 2.
  QueueModel album() => QueueModel.fresh([1, 2, 3, 4, 5, 6], 2);

  group('Playing next', () {
    test('play next goes straight after the playing song, add to queue after the others', () {
      var q = playNext(album(), 10);
      q = addToQueue(q, 11);
      q = playNext(q, 12);
      expect(q.ids, [1, 2, 3, 12, 10, 11, 4, 5, 6]);
      expect(q.manual, [false, false, false, true, true, true, false, false, false]);
      expect(q.manualEnd, 6);
      expect(q.index, 2);
    });

    test('play next on a song already coming moves it, never duplicates it', () {
      final q = playNext(album(), 5);
      expect(q.ids, [1, 2, 3, 5, 4, 6]);
      expect(q.manual[3], isTrue);
    });

    test('play next on the playing song does nothing', () {
      expect(playNext(album(), 3).ids, [1, 2, 3, 4, 5, 6]);
    });

    test('on an empty queue the song just plays', () {
      final q = addToQueue(QueueModel.fresh(const [], 0), 7);
      expect(q.ids, [7]);
      expect(q.index, 0);
    });

    test('Radio refills go to the end, not into Playing next', () {
      final q = append(addToQueue(album(), 10), [20, 21]);
      expect(q.ids.sublist(q.length - 2), [20, 21]);
      expect(q.manual.sublist(q.length - 2), [false, false]);
    });
  });

  group('remove and undo', () {
    test('removing a played song keeps the playing one playing', () {
      final q = removeAt(album(), 0);
      expect(q.ids, [2, 3, 4, 5, 6]);
      expect(q.ids[q.index], 3);
    });

    test('the playing song cannot be removed', () {
      final q = removeAt(album(), 2);
      expect(q.ids, [1, 2, 3, 4, 5, 6]);
    });

    test('undo puts the song back exactly, with its Playing-next flag', () {
      final before = addToQueue(album(), 10); // [1,2,3,10,4,5,6]
      final removed = removeAt(before, 3);
      final undone = insertAt(removed, 3, 10, manual: true);
      expect(undone.ids, before.ids);
      expect(undone.manual, before.manual);
      expect(undone.index, before.index);

      final playedUndo = insertAt(removeAt(before, 1), 1, 2, manual: false);
      expect(playedUndo.ids, before.ids);
      expect(playedUndo.index, before.index, reason: 'still on song 3');
    });
  });

  group('reorder', () {
    test('within the album songs', () {
      final q = move(album(), 5, 3); // 6 before 4
      expect(q.ids, [1, 2, 3, 6, 4, 5]);
      expect(q.manual.every((m) => !m), isTrue);
      expect(q.ids[q.index], 3);
    });

    test('within Playing next keeps the whole block marked', () {
      final q0 = addToQueue(addToQueue(addToQueue(album(), 10), 11), 12); // 3 | 10 11 12 | 4..
      final q = move(q0, 5, 3);
      expect(q.ids.sublist(3, 6), [12, 10, 11]);
      expect(q.manual.sublist(3, 6), [true, true, true]);
      expect(q.manual[6], isFalse);
    });

    test('a Playing-next song dragged among the album songs leaves the group', () {
      final q0 = addToQueue(addToQueue(album(), 10), 11); // 3 | 10 11 | 4 5 6
      final q = move(q0, 3, 6); // 10 after 5
      expect(q.ids, [1, 2, 3, 11, 4, 5, 10, 6]);
      expect(q.manual, [false, false, false, true, false, false, false, false]);
    });

    test('an album song dropped inside Playing next joins it', () {
      final q0 = addToQueue(addToQueue(album(), 10), 11); // 3 | 10 11 | 4 5 6
      final q = move(q0, 6, 4); // 5 between 10 and 11
      expect(q.ids.sublist(3, 6), [10, 5, 11]);
      expect(q.manual.sublist(3, 7), [true, true, true, false]);
    });

    test('moving a played song does not change what is playing', () {
      final q = move(album(), 0, 1);
      expect(q.ids, [2, 1, 3, 4, 5, 6]);
      expect(q.ids[q.index], 3);
    });
  });

  test('clear upcoming keeps history and the playing song', () {
    final q = clearUpcoming(addToQueue(album(), 10));
    expect(q.ids, [1, 2, 3]);
    expect(q.index, 2);
  });

  group('shuffle', () {
    test('shuffles only the album songs still to come', () {
      final q0 = addToQueue(QueueModel.fresh(List.generate(30, (i) => i), 5), 100);
      final q = shuffleUpcoming(q0, math.Random(4));
      expect(q.ids.sublist(0, 7), q0.ids.sublist(0, 7), reason: 'played, playing and Playing next stay');
      expect(q.ids.sublist(7), isNot(q0.ids.sublist(7)));
      expect(q.ids.sublist(7).toSet(), q0.ids.sublist(7).toSet());
      expect(q.index, 5);
    });

    test('shuffle off puts the songs back in album order; songs added meanwhile go last', () {
      final original = List.generate(10, (i) => i);
      var q = shuffleUpcoming(QueueModel.fresh(original, 2), math.Random(1));
      q = append(q, [50]);
      q = unshuffleUpcoming(q, original);
      expect(q.ids, [...original, 50]);
    });
  });

  group('timeline', () {
    final tracks = [for (var i = 1; i <= 8; i++) _t(i)];

    test('splits played, now playing, playing next and the source', () {
      final q = addToQueue(QueueModel.fresh(List.generate(8, (i) => i + 1), 5), 99);
      final byId = {for (final t in [...tracks, _t(99)]) t.id: t};
      final tl = QueueTimeline.from([for (final id in q.ids) byId[id]!], q.manual, q.index);
      expect(tl.played.map((e) => e.track.id), [1, 2, 3, 4, 5]);
      expect(tl.current!.track.id, 6);
      expect(tl.playingNext.map((e) => e.track.id), [99]);
      expect(tl.fromSource.map((e) => e.track.id), [7, 8]);
      expect(tl.fromSource.first.queueIndex, 7);
      expect(tl.upcomingCount, 3);
    });

    test('shows the last 3 played, newest next to the playing song; all when expanded', () {
      final tl = QueueTimeline.from(tracks, List.filled(8, false), 5);
      expect(tl.shownPlayed(expanded: false).map((e) => e.track.id), [3, 4, 5]);
      expect(tl.shownPlayed(expanded: true).length, 5);
    });

    test('time left counts the rest of this song and everything to come', () {
      final tl = QueueTimeline.from(tracks, List.filled(8, false), 5, position: const Duration(seconds: 60));
      expect(tl.remaining, const Duration(seconds: 120 + 180 * 2));
      expect(remainingLabel(tl.remaining), '8 min left');
      expect(remainingLabel(const Duration(minutes: 125)), '2 hr 5 min left');
      expect(remainingLabel(const Duration(seconds: 20)), 'Under a minute left');
    });

    test('empty queue has no rows', () {
      final tl = QueueTimeline.from(const [], const [], 0);
      expect(tl.current, isNull);
      expect(tl.remaining, Duration.zero);
    });
  });

  group('restore after a restart', () {
    test('same song comes back when nothing was deleted, flags included', () {
      final r = restoreQueue([1, 2, 3, 10, 4], [false, false, false, true, false], 2, {1, 2, 3, 4, 10});
      expect(r.queue.ids, [1, 2, 3, 10, 4]);
      expect(r.queue.manual, [false, false, false, true, false]);
      expect(r.queue.index, 2);
      expect(r.sameSong, isTrue);
    });

    test('deleted songs before the playing one do not shift it to another song', () {
      final r = restoreQueue([1, 2, 3, 4, 5], List.filled(5, false), 3, {1, 3, 4, 5});
      expect(r.queue.ids[r.queue.index], 4);
      expect(r.sameSong, isTrue);
    });

    test('if the playing song was deleted, the next one starts from the top', () {
      final r = restoreQueue([1, 2, 3, 4], List.filled(4, false), 2, {1, 2, 4});
      expect(r.queue.ids[r.queue.index], 4);
      expect(r.sameSong, isFalse);
    });

    test('nothing left: empty queue', () {
      expect(restoreQueue([1, 2], const [false, false], 0, {}).queue.isEmpty, isTrue);
    });
  });

  group('restore window', () {
    test('short queues are kept whole', () {
      expect(resumeWindowStart(120, 90), 0);
    });

    test('a long queue keeps the playing song and 100 played before it', () {
      final start = resumeWindowStart(2000, 1500);
      expect(start, 1400);
      expect(1500 - start, 100);
    });

    test('near the end the window still holds 500 songs', () {
      final start = resumeWindowStart(2000, 1990);
      expect(start, 1500);
      expect(1990 - start, lessThan(500));
    });
  });
}
