import 'dart:math' as math;

import '../../data/models/track.dart';

/// "You haven't played this yet" — rules only, no AI.
const discoveryInterval = Duration(minutes: 3);

const discoveryLabels = [
  "You haven't played this yet",
  'Give this one a chance',
  'Hidden in your library',
  'Never played · try this album',
];

enum DiscoveryMode { unplayed, rediscover, empty }

enum DiscoveryKind { song, album }

class DiscoveryPick {
  const DiscoveryPick({
    required this.mode,
    required this.kind,
    required this.label,
    required this.track,
    required this.recentIds,
  });

  final DiscoveryMode mode;
  final DiscoveryKind kind;
  final String label;
  final Track? track;

  /// Last 10 picks (most recent first), so we never repeat them.
  final List<int> recentIds;
}

DiscoveryPick pickDiscovery({
  required List<Track> tracks,
  required List<int> recentIds,
  required DiscoveryKind lastKind,
  required int labelIndex,
  DateTime? now,
  math.Random? rng,
}) {
  final random = rng ?? math.Random();
  if (tracks.isEmpty) {
    return DiscoveryPick(
      mode: DiscoveryMode.empty,
      kind: DiscoveryKind.song,
      label: 'Add music',
      track: null,
      recentIds: recentIds,
    );
  }
  final kind = lastKind == DiscoveryKind.song ? DiscoveryKind.album : DiscoveryKind.song;
  List<int> remember(Track t) => [t.id, ...recentIds.where((id) => id != t.id)].take(10).toList();

  final unplayed = tracks.where((t) => t.playCount == 0).toList();
  if (unplayed.isNotEmpty) {
    final fresh = unplayed.where((t) => !recentIds.contains(t.id)).toList();
    final pool = fresh.isNotEmpty ? fresh : unplayed;
    Track chosen = pool[random.nextInt(pool.length)];

    if (kind == DiscoveryKind.album) {
      // Prefer an album that is entirely unplayed and not recently suggested.
      final byAlbum = <int, List<Track>>{};
      for (final t in tracks) {
        (byAlbum[t.albumId] ??= []).add(t);
      }
      final untouched = byAlbum.values
          .where((l) => l.length > 1 && l.every((t) => t.playCount == 0) && !l.any((t) => recentIds.contains(t.id)))
          .toList();
      if (untouched.isNotEmpty) {
        final album = untouched[random.nextInt(untouched.length)]
          ..sort((a, b) => a.trackNo.compareTo(b.trackNo));
        chosen = album.first;
      }
    }
    return DiscoveryPick(
      mode: DiscoveryMode.unplayed,
      kind: kind,
      label: kind == DiscoveryKind.album ? discoveryLabels[3] : discoveryLabels[labelIndex % 3],
      track: chosen,
      recentIds: remember(chosen),
    );
  }

  // Everything played → Rediscover: least played in the last 30 days.
  final cutoff = (now ?? DateTime.now()).subtract(const Duration(days: 30)).millisecondsSinceEpoch;
  int recentPlays(Track t) => (t.lastPlayedMs ?? 0) >= cutoff ? t.playCount : 0;
  final sorted = [...tracks]..sort((a, b) {
      final c = recentPlays(a).compareTo(recentPlays(b));
      return c != 0 ? c : a.playCount.compareTo(b.playCount);
    });
  final fresh = sorted.where((t) => !recentIds.contains(t.id)).toList();
  final chosen = (fresh.isNotEmpty ? fresh : sorted).first;
  return DiscoveryPick(
    mode: DiscoveryMode.rediscover,
    kind: kind,
    label: 'Rediscover · least played lately',
    track: chosen,
    recentIds: remember(chosen),
  );
}
