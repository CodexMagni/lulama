// ignore_for_file: avoid_print
// PC benchmark for the library work that runs on the UI thread.
//   flutter test test_audit/perf_bench_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:lulama/data/models/track.dart';
import 'package:lulama/data/repositories/library_repository.dart';

List<Track> fake(int n) => [
      for (var i = 0; i < n; i++)
        Track(
          id: i + 1,
          uri: 'content://media/${i + 1}',
          path: '/storage/emulated/0/Music/Folder ${i % 60}/Song $i.mp3',
          title: 'Song ${(i * 7919) % n} ${['Love', 'Night', 'Dance', 'Fire'][i % 4]}',
          artist: 'Artist ${i % 450}',
          album: 'Album ${i % 700}',
          albumId: i % 700,
          durationMs: 180000 + i,
          trackNo: i % 14,
          genre: ['Amapiano', 'House', 'Jazz', 'Gqom'][i % 4],
        ),
    ];

double ms(void Function() f, {int runs = 5}) {
  f(); // warm-up
  final times = <int>[];
  for (var r = 0; r < runs; r++) {
    final sw = Stopwatch()..start();
    f();
    times.add(sw.elapsedMicroseconds);
  }
  times.sort();
  return times[runs ~/ 2] / 1000;
}

void main() {
  for (final n in [1679, 5000]) {
    test('UI-thread time: build library of $n songs', () {
      final tracks = fake(n);
      print('BENCH sync LibraryState.from($n): ${ms(() => LibraryState.from(tracks)).toStringAsFixed(1)} ms');
    });

    test('UI-thread time with the worker: $n songs', () async {
      final tracks = fake(n);
      await LibraryState.build(tracks); // warm-up
      final ui = <int>[];
      final total = <int>[];
      for (var r = 0; r < 5; r++) {
        final sw = Stopwatch()..start();
        final f = LibraryState.build(tracks); // synchronous part = UI-thread cost
        ui.add(sw.elapsedMicroseconds);
        await f;
        total.add(sw.elapsedMicroseconds);
      }
      ui.sort();
      total.sort();
      print('BENCH worker $n: UI thread ${(ui[2] / 1000).toStringAsFixed(1)} ms, ready after ${(total[2] / 1000).toStringAsFixed(1)} ms');
    });
  }
}
