import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../core/logic/radio.dart';
import '../data/repositories/library_repository.dart';
import 'player_controller.dart';

/// Runs "Start radio": builds a queue of similar songs from the library and
/// tops it up as it plays, so the station never runs out.
///
/// The radio owns the queue only while the handler's [queueTag] is 'radio';
/// playing anything else (an album, Smart Mix, a search result) replaces the
/// tag and the radio quietly stops. Adding songs with "Play next" or "Add to
/// queue" keeps the radio going.
class RadioController extends Notifier<RadioSeed?> {
  static const tag = 'radio';
  static const _batch = 20;

  /// Refill when this many songs or fewer are left after the current one.
  static const _refillAt = 3;

  final _played = <int>{};
  Map<String, double> _coArtists = const {};
  bool _refilling = false;
  StreamSubscription<int>? _sub;

  @override
  RadioSeed? build() {
    ref.onDispose(() => _sub?.cancel());
    return null;
  }

  /// The station currently playing, or null.
  RadioSeed? get active => ref.read(audioHandlerProvider).queueTag == tag ? state : null;

  /// Starts a station from a song (it plays first) or an artist. Returns
  /// how many songs were queued.
  Future<int> start(RadioSeed seed) async {
    final h = ref.read(audioHandlerProvider);
    final lib = ref.read(libraryProvider);
    if (lib.tracks.isEmpty) return 0;

    _coArtists = await _loadCoArtists(seed.seedArtist, lib);
    _played.clear();

    final first = seed.track;
    if (first != null) _played.add(first.id);
    final batch = radioBatch(
      seed: seed,
      tracks: lib.tracks,
      exclude: _played,
      coArtists: _coArtists,
      count: _batch,
      lastArtist: first?.artist,
    );
    final queue = [?first, ...batch];
    if (queue.isEmpty) return 0;
    _played.addAll(batch.map((t) => t.id));

    state = seed;
    await h.playTracks(queue, tag: tag, source: 'Radio');
    _sub ??= h.indexStream.listen((_) => unawaited(_maybeRefill()));
    return queue.length;
  }

  Future<void> _maybeRefill() async {
    final h = ref.read(audioHandlerProvider);
    final seed = state;
    if (seed == null || h.queueTag != tag || _refilling) return;
    if (h.tracks.length - 1 - h.index > _refillAt) return;
    _refilling = true;
    try {
      final lib = ref.read(libraryProvider);
      _played.addAll(h.tracks.map((t) => t.id));
      var more = radioBatch(
        seed: seed,
        tracks: lib.tracks,
        exclude: _played,
        coArtists: _coArtists,
        count: _batch,
        lastArtist: h.tracks.isEmpty ? null : h.tracks.last.artist,
      );
      if (more.isEmpty) {
        // Everything has been played once: start a fresh lap of the station.
        _played
          ..clear()
          ..addAll(h.tracks.skip(h.index).map((t) => t.id));
        more = radioBatch(seed: seed, tracks: lib.tracks, exclude: _played, coArtists: _coArtists, count: _batch);
      }
      _played.addAll(more.map((t) => t.id));
      await h.addAllToQueue(more);
    } finally {
      _refilling = false;
    }
  }

  /// Artists played on the same days as [artist] over the last 90 days.
  Future<Map<String, double>> _loadCoArtists(String artist, LibraryState lib) async {
    try {
      final from = DateFormat('yyyy-MM-dd').format(DateTime.now().subtract(const Duration(days: 90)));
      final log = await ref.read(dbProvider).listenDaysSince(from);
      return coListenedArtists(artist, log, (id) => lib.byId[id]?.artist);
    } catch (_) {
      return const {}; // radio still works from artist, genre and year
    }
  }
}

final radioProvider = NotifierProvider<RadioController, RadioSeed?>(RadioController.new);

/// Shared entry point for the menus: starts the station and says so.
Future<String> startRadio(WidgetRef ref, RadioSeed seed) async {
  final n = await ref.read(radioProvider.notifier).start(seed);
  return n == 0 ? 'Add music first' : 'Playing ${seed.label}';
}
