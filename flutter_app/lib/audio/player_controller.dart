import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:just_audio/just_audio.dart';

import '../core/logic/queue_timeline.dart';
import '../core/logic/smart_mix.dart';
import '../data/models/play_event.dart';
import '../data/models/track.dart';
import '../data/repositories/library_repository.dart';
import '../data/repositories/long_track_positions.dart';
import '../data/repositories/resume_store.dart';
import '../data/repositories/settings_repository.dart';
import 'audio_handler.dart';

final audioHandlerProvider = Provider<LulamaAudioHandler>((_) => throw UnimplementedError('overridden in bootstrap'));

final queueProvider = StreamProvider<List<Track>>((ref) => ref.watch(audioHandlerProvider).tracksStream);
final queueIndexProvider = StreamProvider<int>((ref) => ref.watch(audioHandlerProvider).indexStream);
final shuffleProvider = StreamProvider<bool>((ref) => ref.watch(audioHandlerProvider).shuffleStream);
final playingProvider = StreamProvider<bool>((ref) => ref.watch(audioHandlerProvider).player.playingStream);
final loopModeProvider = StreamProvider<LoopMode>((ref) => ref.watch(audioHandlerProvider).player.loopModeStream);
final volumeProvider = StreamProvider<(double, bool)>((ref) => ref.watch(audioHandlerProvider).volumeStream);

/// Position ticks (~5 per second). Only widgets that show time watch this.
final positionProvider = StreamProvider<Duration>((ref) {
  final p = ref.watch(audioHandlerProvider).player;
  return p.createPositionStream(
    minPeriod: const Duration(milliseconds: 200),
    maxPeriod: const Duration(milliseconds: 200),
  );
});

final speedProvider = StreamProvider<double>((ref) => ref.watch(audioHandlerProvider).player.speedStream);

final durationProvider = StreamProvider<Duration?>((ref) => ref.watch(audioHandlerProvider).player.durationStream);

/// The current song, with live like/play-count data from the library.
final currentTrackProvider = Provider<Track?>((ref) {
  final queue = ref.watch(queueProvider).value ?? const [];
  final i = ref.watch(queueIndexProvider).value ?? 0;
  if (i < 0 || i >= queue.length) return null;
  final t = queue[i];
  return ref.watch(libraryProvider.select((l) => l.byId[t.id])) ?? t;
});

/// Per queue entry: added by hand ("Playing next").
final queueManualProvider = StreamProvider<List<bool>>((ref) => ref.watch(audioHandlerProvider).manualStream);

/// Where the queue came from ("Kid Cudi", "Morning run"), if known.
final queueSourceProvider = StreamProvider<String?>((ref) => ref.watch(audioHandlerProvider).sourceStream);

/// The queue as the Up Next timeline: played, playing, Playing next, the
/// rest of the source, and the time left.
final queueTimelineProvider = Provider<QueueTimeline>((ref) {
  final queue = ref.watch(queueProvider).value ?? const [];
  final i = ref.watch(queueIndexProvider).value ?? 0;
  final manual = ref.watch(queueManualProvider).value ?? const [];
  return QueueTimeline.from(queue, manual, i);
});

/// The next songs after the current one.
final upNextProvider = Provider<List<Track>>((ref) {
  final queue = ref.watch(queueProvider).value ?? const [];
  final i = ref.watch(queueIndexProvider).value ?? 0;
  return i + 1 < queue.length ? queue.sublist(i + 1) : const [];
});

/// Fraction 0..1 of the current song.
final progressProvider = Provider<double>((ref) {
  final pos = ref.watch(positionProvider).value ?? Duration.zero;
  final dur = ref.watch(durationProvider).value ?? ref.watch(currentTrackProvider)?.duration ?? Duration.zero;
  if (dur.inMilliseconds <= 0) return 0;
  return (pos.inMilliseconds / dur.inMilliseconds).clamp(0.0, 1.0);
});

/// Convenience actions used by the UI.
class Player {
  Player(this.ref);
  final Ref ref;
  LulamaAudioHandler get h => ref.read(audioHandlerProvider);

  /// [from] names the album, playlist or mix, for "From …" in Up Next.
  Future<void> playList(List<Track> list, {int index = 0, bool shuffle = false, String? from}) {
    if (shuffle && list.isNotEmpty) index = math.Random().nextInt(list.length);
    return h.playTracks(list, startIndex: index, shuffle: shuffle, source: from);
  }

  Future<void> toggle() async {
    if (h.current == null) {
      final lib = ref.read(libraryProvider);
      if (lib.tracks.isNotEmpty) await playList(lib.tracks);
      return;
    }
    h.player.playing ? await h.pause() : await h.play();
  }

  /// Builds a fresh Smart Mix from the library and listening log and plays
  /// it. Returns how many songs it queued (0 = empty library).
  Future<int> playSmartMix() async {
    final lib = ref.read(libraryProvider);
    if (lib.tracks.isEmpty) return 0;
    final from = DateFormat('yyyy-MM-dd').format(DateTime.now().subtract(const Duration(days: 30)));
    Map<int, int> recent;
    try {
      recent = await ref.read(dbProvider).listenSecondsSince(from);
    } catch (_) {
      recent = const {}; // the mix still works from play counts and likes
    }
    final mix = buildSmartMix(tracks: lib.tracks, recentSeconds: recent);
    if (mix.isEmpty) return 0;
    await h.playTracks(mix.tracks, source: 'Smart Mix');
    return mix.tracks.length;
  }

  /// Full-album mode: the album in track order, shuffle off, no crossfade.
  /// When it plays to the end, LULAMA shows the album-complete screen.
  Future<void> playFullAlbum(Album a, {int index = 0}) =>
      h.playTracks(a.tracks, startIndex: index, tag: 'album:${a.id}', source: a.title);

  Future<void> next() => h.skipToNext();
  Future<void> previous() => h.skipToPrevious();
  Future<void> seek(Duration d) => h.seek(d);
  Future<void> seekBy(int seconds) => h.seekBy(Duration(seconds: seconds));
  Future<void> toggleShuffle() => h.setShuffle(!h.shuffleOn);
  Future<void> cycleRepeat() => h.cycleRepeat();

  Future<void> likeCurrent() async {
    final t = h.current;
    if (t == null) return;
    await ref.read(libraryProvider.notifier).toggleLike(t.id);
    h.refreshControls();
  }

  void setVolume(double v) {
    h.setUserVolume(v);
    ref.read(settingsProvider.notifier).update((s) => s.copyWith(volume: v));
  }
}

final playerProvider = Provider<Player>(Player.new);

/// Watches playback to (a) count a play once 30 s or half the song has been
/// heard, (b) log listening minutes per day, (c) remember the queue and
/// position every 5 s and on pause, so LULAMA resumes where you left off.
class PlaybackObserver {
  PlaybackObserver(this.ref) {
    final h = ref.read(audioHandlerProvider);
    _subs.add(h.indexStream.listen((_) {
      _countedId = null;
      _flushListen();
      _finishPlay();
      _resumeLong();
    }));
    _subs.add(h.player.playingStream.listen((playing) {
      if (!playing) {
        _save();
        _rememberLong();
        _flushListen();
      }
    }));
    _ticker = Timer.periodic(const Duration(seconds: 5), (_) => _tick());
  }

  final Ref ref;
  final _subs = <StreamSubscription<Object?>>[];
  late final Timer _ticker;
  int? _countedId;
  final _day = DateFormat('yyyy-MM-dd');

  // Listening seconds are kept in memory and written to the database in one
  // batch every 30 s, on pause and on song change, instead of every 5 s.
  final _pendingListen = <int, int>{};
  String? _pendingDay;
  int _pendingTotal = 0;

  void _flushListen() {
    final day = _pendingDay;
    if (_pendingListen.isEmpty || day == null) return;
    final batch = Map.of(_pendingListen);
    _pendingListen.clear();
    _pendingTotal = 0;
    unawaited(ref.read(dbProvider).addListenSecondsBatch(day, batch).catchError((Object _) {}));
  }

  // The song being heard now, for play history.
  int? _playId;
  int _playStarted = 0;
  int _playHeardMs = 0;
  int _playDurationMs = 0;

  /// Logs the song that was playing (if it was really heard) and starts
  /// timing the new one.
  void _finishPlay() {
    final id = _playId;
    if (id != null) {
      final e = PlayEvent.finish(trackId: id, startedMs: _playStarted, listenedMs: _playHeardMs, durationMs: _playDurationMs);
      if (e != null) unawaited(ref.read(dbProvider).addPlay(e).catchError((Object _) {}));
    }
    _playId = null;
    _playHeardMs = 0;
  }

  void _tick() {
    final h = ref.read(audioHandlerProvider);
    final t = h.current;
    if (t == null || !h.player.playing) return;
    if (_playId != t.id) {
      _finishPlay();
      _playId = t.id;
      _playStarted = DateTime.now().millisecondsSinceEpoch;
      _playDurationMs = t.durationMs;
    }
    _playHeardMs += 5000;
    final today = _day.format(DateTime.now());
    if (_pendingDay != today) _flushListen(); // keep each day's minutes on its own day
    _pendingDay = today;
    _pendingListen[t.id] = (_pendingListen[t.id] ?? 0) + 5;
    _pendingTotal += 5;
    if (_pendingTotal >= 30) _flushListen();
    final pos = h.player.position;
    final dur = h.player.duration ?? t.duration;
    final threshold = Duration(milliseconds: math.min(30000, math.max(1000, dur.inMilliseconds ~/ 2)));
    if (_countedId != t.id && pos >= threshold) {
      _countedId = t.id;
      ref.read(libraryProvider.notifier).recordPlay(t.id);
    }
    _save();
    _rememberLong();
  }

  /// Long tracks (20 min+): keep the place in each one.
  void _rememberLong() {
    if (!ref.read(settingsProvider).resumeLongTracks) return;
    final h = ref.read(audioHandlerProvider);
    final t = h.current;
    if (t != null) ref.read(longTrackPositionsProvider).remember(t, h.player.position);
  }

  /// A long track just became the current one: start where it was left,
  /// unless playback is already further in (e.g. the app restored it).
  void _resumeLong() {
    if (!ref.read(settingsProvider).resumeLongTracks) return;
    final h = ref.read(audioHandlerProvider);
    final t = h.current;
    if (t == null) return;
    final at = ref.read(longTrackPositionsProvider).positionFor(t);
    if (at != null && h.player.position < LongTrackPositions.margin) unawaited(h.seek(at));
  }

  void _save() {
    final h = ref.read(audioHandlerProvider);
    if (h.tracks.isEmpty) return;
    ref.read(resumeStoreProvider).save(
          queue: [for (final t in h.tracks) t.id],
          index: h.index,
          positionMs: h.player.position.inMilliseconds,
          manual: h.manual,
          source: h.source,
        );
  }

  void dispose() {
    _flushListen();
    _finishPlay();
    _ticker.cancel();
    for (final s in _subs) {
      s.cancel();
    }
  }
}

final playbackObserverProvider = Provider<PlaybackObserver>((ref) {
  final o = PlaybackObserver(ref);
  ref.onDispose(o.dispose);
  return o;
});

/// All-time seconds listened per track (album history). Refreshes when
/// play counts change, like [monthListenProvider].
final allTimeListenProvider = FutureProvider<Map<int, int>>((ref) {
  ref.watch(libraryProvider.select((l) => l.tracks.fold<int>(0, (a, t) => a + t.playCount)));
  return ref.read(dbProvider).listenSecondsSince('0000-00-00');
});

/// Minutes listened this month, per track (for Settings + Artist pages).
final monthListenProvider = FutureProvider<Map<int, int>>((ref) {
  ref.watch(libraryProvider.select((l) => l.tracks.fold<int>(0, (a, t) => a + t.playCount)));
  final now = DateTime.now();
  return ref.read(dbProvider).listenSecondsSince(DateFormat('yyyy-MM-dd').format(DateTime(now.year, now.month)));
});
