import '../models/track.dart';

/// What a rescan changed, compared with the songs LULAMA already has.
class ScanDiff {
  const ScanDiff({this.added = const [], this.changed = const [], this.removedIds = const []});

  /// Songs on the phone that LULAMA hasn't seen before.
  final List<Track> added;

  /// Songs whose file or details changed since the last scan.
  final List<Track> changed;

  /// Songs that are no longer on the phone.
  final List<int> removedIds;

  bool get isEmpty => added.isEmpty && changed.isEmpty && removedIds.isEmpty;

  /// Albums whose cover may need looking up again.
  Set<int> get touchedAlbums => {for (final t in [...added, ...changed]) t.albumId};
}

/// Compares a fresh MediaStore scan ([found]) with the stored scanned rows
/// ([stored], raw values without tag edits). A song counts as changed when
/// its DATE_MODIFIED moved or any scanned detail differs (MediaStore can
/// update tags without touching the date).
ScanDiff diffScan({required Map<int, Track> stored, required List<Track> found}) {
  final added = <Track>[];
  final changed = <Track>[];
  final seen = <int>{};
  for (final t in found) {
    if (!seen.add(t.id)) continue; // MediaStore never repeats ids; be safe.
    final old = stored[t.id];
    if (old == null) {
      added.add(t);
    } else if (_differs(old, t)) {
      changed.add(t);
    }
  }
  final removed = [for (final id in stored.keys) if (!seen.contains(id)) id];
  return ScanDiff(added: added, changed: changed, removedIds: removed);
}

bool _differs(Track a, Track b) =>
    a.modifiedSec != b.modifiedSec ||
    a.uri != b.uri ||
    a.path != b.path ||
    a.title != b.title ||
    a.artist != b.artist ||
    a.album != b.album ||
    a.albumId != b.albumId ||
    a.durationMs != b.durationMs ||
    a.trackNo != b.trackNo ||
    a.year != b.year ||
    a.dateAddedSec != b.dateAddedSec ||
    a.genre != b.genre ||
    a.mime != b.mime ||
    a.sizeBytes != b.sizeBytes;
