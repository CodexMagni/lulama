import 'package:flutter_test/flutter_test.dart';
import 'package:lulama/data/models/play_event.dart';

void main() {
  PlayEvent? finish(int heardSecs, {int songSecs = 200}) =>
      PlayEvent.finish(trackId: 1, startedMs: 1000, listenedMs: heardSecs * 1000, durationMs: songSecs * 1000);

  test('a quick tap through is not a play', () {
    expect(finish(2), isNull);
  });

  test('left within 30 s: a skip', () {
    final e = finish(20)!;
    expect(e.skipped, isTrue);
    expect(e.completed, isFalse);
  });

  test('heard 80 % or more: completed, not a skip', () {
    final e = finish(165)!;
    expect(e.completed, isTrue);
    expect(e.skipped, isFalse);
  });

  test('heard a while but not to the end: neither', () {
    final e = finish(90)!;
    expect((e.completed, e.skipped), (false, false));
  });

  test('round-trips through a database row', () {
    final e = finish(165)!;
    final back = PlayEvent.fromRow(e.toRow());
    expect((back.trackId, back.startedMs, back.listenedMs, back.completed), (1, 1000, 165000, true));
  });
}
