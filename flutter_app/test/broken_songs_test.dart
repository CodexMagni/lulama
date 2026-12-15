import 'package:flutter_test/flutter_test.dart';
import 'package:lulama/core/logic/broken_songs.dart';

void main() {
  group('broken songs', () {
    test('skips to the next song while there is one', () {
      expect(onBrokenSong(hasNext: true, failedInARow: 1, queueLength: 5), BrokenSongAction.skip);
      expect(onBrokenSong(hasNext: true, failedInARow: 4, queueLength: 5), BrokenSongAction.skip);
    });

    test('stops at the end of the queue', () {
      expect(onBrokenSong(hasNext: false, failedInARow: 1, queueLength: 5), BrokenSongAction.stop);
    });

    test('Repeat all with every file missing stops instead of skipping for ever', () {
      // With Repeat all there is always a next song.
      var failed = 0;
      var skips = 0;
      while (true) {
        failed++;
        if (onBrokenSong(hasNext: true, failedInARow: failed, queueLength: 3) == BrokenSongAction.stop) break;
        skips++;
        expect(skips, lessThan(10), reason: 'must not loop for ever');
      }
      expect(skips, 2);
      expect(failed, 3);
    });

    test('messages name the song but never a file path', () {
      expect(brokenSongMessage('Strings', BrokenSongAction.skip), 'Couldn\'t play "Strings" · skipped');
      expect(brokenSongMessage(null, BrokenSongAction.stop), "Couldn't play this song");
      final all = brokenSongMessage('Strings', BrokenSongAction.stop, allFailed: true);
      expect(all, contains('None of the songs'));
      for (final m in [all, brokenSongMessage('x', BrokenSongAction.skip)]) {
        expect(m, isNot(contains('/')));
        expect(m, isNot(contains('content://')));
      }
    });
  });
}
