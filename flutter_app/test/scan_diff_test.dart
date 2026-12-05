import 'package:flutter_test/flutter_test.dart';
import 'package:lulama/data/models/track.dart';
import 'package:lulama/data/repositories/scan_diff.dart';

Track _t(int id, {String title = 'Song', int modified = 100, int albumId = 1, int size = 1000}) => Track(
      id: id,
      uri: 'content://media/$id',
      path: '/m/$id.mp3',
      title: title,
      artist: 'A',
      album: 'B',
      albumId: albumId,
      durationMs: 200000,
      modifiedSec: modified,
      sizeBytes: size,
    );

void main() {
  final stored = {for (final id in [1, 2, 3]) id: _t(id)};

  test('nothing changed: empty diff (no writes, no rebuild)', () {
    final d = diffScan(stored: stored, found: [_t(1), _t(2), _t(3)]);
    expect(d.isEmpty, isTrue);
  });

  test('new, changed and removed songs are told apart', () {
    final d = diffScan(stored: stored, found: [
      _t(1),
      _t(2, modified: 200, albumId: 7), // file changed
      _t(4, albumId: 9), // new
    ]);
    expect([for (final t in d.added) t.id], [4]);
    expect([for (final t in d.changed) t.id], [2]);
    expect(d.removedIds, [3]);
    expect(d.touchedAlbums, {7, 9});
  });

  test('tags changed without a new modified date still count', () {
    final d = diffScan(stored: stored, found: [_t(1, title: 'Renamed'), _t(2), _t(3)]);
    expect([for (final t in d.changed) t.id], [1]);
  });

  test('first scan: everything is new; empty phone: everything removed', () {
    expect(diffScan(stored: const {}, found: [_t(1), _t(2)]).added.length, 2);
    expect(diffScan(stored: stored, found: const []).removedIds.toSet(), {1, 2, 3});
  });

  test('rows round-trip through the database format with the modified date', () {
    final t = _t(5, modified: 1700000000);
    final back = Track.fromRow(t.toRow());
    expect(back.modifiedSec, 1700000000);
    expect(diffScan(stored: {5: back}, found: [t]).isEmpty, isTrue, reason: 'stored row must equal a fresh scan');
  });
}
