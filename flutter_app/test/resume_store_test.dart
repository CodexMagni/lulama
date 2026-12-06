import 'package:flutter_test/flutter_test.dart';
import 'package:lulama/data/repositories/resume_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<ResumeStore> store() async {
    SharedPreferences.setMockInitialValues({});
    return ResumeStore(await SharedPreferences.getInstance());
  }

  test('saves and restores queue, position, Playing-next flags and source', () async {
    final s = await store();
    s.save(queue: [5, 6, 7, 8], index: 2, positionMs: 41000, manual: [false, false, false, true], source: 'Morning run');
    expect(s.queue, [5, 6, 7, 8]);
    expect(s.index, 2);
    expect(s.positionMs, 41000);
    expect(s.manual, [false, false, false, true]);
    expect(s.source, 'Morning run');
  });

  test('a queue longer than 500 keeps the playing song (it used to keep the first 500)', () async {
    final s = await store();
    final ids = List.generate(2000, (i) => i + 1);
    s.save(queue: ids, index: 1500, positionMs: 0);
    expect(s.queue.length, ResumeStore.maxQueue);
    expect(s.queue[s.index], 1501, reason: 'the song that was playing');
    expect(s.index, 100, reason: '100 played songs kept above it');
  });

  test('old saves without flags read as nothing added by hand', () async {
    final s = await store();
    s.save(queue: [1, 2, 3], index: 0, positionMs: 0);
    expect(s.manual, [false, false, false]);
    expect(s.source, isNull);
  });
}
