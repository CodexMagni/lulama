import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';
import 'package:rxdart/rxdart.dart';

import '../core/logic/crossfade.dart';
import '../core/logic/queue_ops.dart' as qops;
import '../core/logic/volume.dart';
import '../data/models/track.dart';
import '../data/sources/art_cache.dart';

/// The single owner of the audio player. Runs in the main isolate and is
/// exposed to Android/iOS media controls through audio_service (10.2).
class LulamaAudioHandler extends BaseAudioHandler with SeekHandler {
  LulamaAudioHandler(this._art)
      : equalizer = Platform.isAndroid ? AndroidEqualizer() : null,
        loudness = Platform.isAndroid ? AndroidLoudnessEnhancer() : null {
    // The enhancer comes after the EQ: it adds back the level the EQ was
    // pre-cut by, through a limiter, so boosts don't clip or lose volume.
    player = AudioPlayer(
      audioPipeline: AudioPipeline(androidAudioEffects: [?equalizer, ?loudness]),
    );
    _wire();
  }

  final ArtCache _art;
  final AndroidEqualizer? equalizer;

  /// Make-up gain + limiter after the equaliser (Android only).
  final AndroidLoudnessEnhancer? loudness;
  late final AudioPlayer player;

  /// Called by the UI layer for the custom "like" control.
  void Function()? onLikePressed;
  bool Function(int trackId)? isLiked;

  final _tracks = BehaviorSubject<List<Track>>.seeded(const []);
  final _index = BehaviorSubject<int>.seeded(0);
  final _shuffle = BehaviorSubject<bool>.seeded(false);
  List<Track>? _unshuffled;

  Stream<List<Track>> get tracksStream => _tracks.stream;
  Stream<int> get indexStream => _index.stream;
  Stream<bool> get shuffleStream => _shuffle.stream;
  List<Track> get tracks => _tracks.value;
  int get index => _index.value;
  bool get shuffleOn => _shuffle.value;
  Track? get current => index >= 0 && index < tracks.length ? tracks[index] : null;

  // Volume = user volume × mute × sleep fade (× crossfade, per player).
  // The equaliser never changes it (see playerVolume()).
  double _userVolume = 1;
  bool _muted = false;
  double _fade = 1;
  double get userVolume => _userVolume;
  bool get muted => _muted;
  final _volume = BehaviorSubject<(double, bool)>.seeded((1, false));
  Stream<(double, bool)> get volumeStream => _volume.stream;

  void _applyVolume() {
    player.setVolume(playerVolume(user: _userVolume, muted: _muted, sleepFade: _fade, crossfade: _xfIn));
    _tail?.setVolume(playerVolume(user: _userVolume, muted: _muted, sleepFade: _fade, crossfade: _xfOut));
    _volume.add((_userVolume, _muted));
  }

  // ── Crossfade ────────────────────────────────────────────────────────────
  //
  // Gapless is built in: the queue is one playlist, so the next song is
  // prepared ahead and starts with no pause. Crossfade adds an overlap: in
  // the last N seconds a helper player takes over the end of the outgoing
  // song and fades it out, while the main player has already moved to the
  // next song and fades it in (equal-power curves, so loudness stays even).
  // The helper copies the equaliser, so bass/EQ don't drop during the fade.

  /// Overlap between songs in seconds; 0 = off (plain gapless).
  int crossfadeSeconds = 0;
  AudioPlayer? _tail;
  AndroidEqualizer? _tailEq;
  AndroidLoudnessEnhancer? _tailLoudness;
  Timer? _xfTimer;
  double _xfIn = 1;
  double _xfOut = 0;
  bool _xfBusy = false;

  /// True while two songs overlap.
  bool get crossfading => _xfBusy;

  AudioPlayer _makeTail() {
    _tailEq = Platform.isAndroid ? AndroidEqualizer() : null;
    _tailLoudness = Platform.isAndroid ? AndroidLoudnessEnhancer() : null;
    return AudioPlayer(audioPipeline: AudioPipeline(androidAudioEffects: [?_tailEq, ?_tailLoudness]));
  }

  void _checkCrossfade(Duration pos) {
    _lastPos = pos;
    // Full-album mode plays the record as made: no overlap between tracks.
    if (_xfBusy || _mutating || albumModeId != null) return;
    final due = crossfadeDue(
      seconds: crossfadeSeconds,
      playing: player.playing,
      repeatOne: player.loopMode == LoopMode.one,
      hasNext: player.hasNext,
      duration: player.duration,
      position: pos,
    );
    if (due) unawaited(_startCrossfade());
  }

  Future<void> _startCrossfade() async {
    final out = current;
    if (out == null) return;
    _xfBusy = true;
    try {
      final tail = _tail ??= _makeTail();
      await tail.setAudioSource(_source(out));
      if (!player.playing || current?.id != out.id || !_xfBusy) {
        await _endCrossfade();
        return;
      }
      await _copyEqToTail();
      _xfOut = 1;
      _applyVolume();
      // Hand the end of the song to the helper, at the same spot.
      await tail.seek(player.position);
      unawaited(tail.play());
      _xfIn = 0;
      _applyVolume();
      final total = (player.duration ?? Duration.zero) - player.position;
      await player.seekToNext();
      final ms = math.max(400, total.inMilliseconds);
      final started = DateTime.now();
      _xfTimer?.cancel();
      _xfTimer = Timer.periodic(const Duration(milliseconds: 40), (_) {
        final f = (DateTime.now().difference(started).inMilliseconds / ms).clamp(0.0, 1.0);
        final (gIn, gOut) = crossfadeGains(f);
        _xfIn = gIn;
        _xfOut = gOut;
        _applyVolume();
        if (f >= 1) unawaited(_endCrossfade());
      });
    } catch (_) {
      await _endCrossfade(); // never leave the main player silent
    }
  }

  Future<void> _endCrossfade() async {
    _xfTimer?.cancel();
    _xfTimer = null;
    _xfIn = 1;
    _xfOut = 0;
    _xfBusy = false;
    _applyVolume();
    try {
      await _tail?.stop();
    } catch (_) {}
  }

  /// Any manual jump (seek, skip, pause, new queue) cancels an overlap.
  void _cancelCrossfade() {
    if (_xfBusy) unawaited(_endCrossfade());
  }

  /// The fading-out song must sound like it did a moment ago: same EQ
  /// bands AND same loudness make-up, or its level would jump at the
  /// start of the fade.
  Future<void> _copyEqToTail() async {
    try {
      final src = equalizer;
      final dst = _tailEq;
      if (src != null && dst != null) {
        await dst.setEnabled(src.enabled);
        final a = await src.parameters;
        final b = await dst.parameters;
        for (var i = 0; i < math.min(a.bands.length, b.bands.length); i++) {
          await b.bands[i].setGain(a.bands[i].gain);
        }
      }
      final ls = loudness;
      final ld = _tailLoudness;
      if (ls != null && ld != null) {
        await ld.setTargetGain(ls.targetGain);
        await ld.setEnabled(ls.enabled);
      }
    } catch (_) {
      // EQ is a nicety during a fade; never block the transition on it.
    }
  }

  void setUserVolume(double v) {
    _userVolume = v.clamp(0.0, 1.0);
    if (_userVolume > 0) _muted = false;
    _applyVolume();
  }

  void setMuted(bool m) {
    _muted = m;
    _applyVolume();
  }

  /// Sleep-timer fade (1 → 0).
  void setFade(double factor) {
    _fade = factor.clamp(0.0, 1.0);
    _applyVolume();
  }

  /// Audio focus and interruptions are handled by just_audio itself
  /// (handleInterruptions, on by default), which already does the right thing:
  /// - headphones unplugged / Bluetooth lost → pause, never auto-resume;
  /// - phone call, alarm, voice assistant (transient loss) → pause, then
  ///   resume when it ends, but only if it was playing before;
  /// - another music app takes focus for good → pause and stay paused;
  /// - notification sounds → Android ducks the volume on its own.
  /// A second listener here used to pause first, which cleared just_audio's
  /// "was interrupted" flag so music never came back after a call.
  Future<void> init() async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());
  }

  /// Songs that failed to play, as a short message for the UI.
  final _errors = StreamController<String>.broadcast();
  Stream<String> get playbackErrors => _errors.stream;

  /// A broken, missing or unsupported file must never crash or stall
  /// playback: tell the person and move on to the next song if there is one.
  void _onSourceError(Object e) {
    final name = current?.title;
    final what = name == null ? 'this song' : '"$name"';
    if (player.hasNext) {
      _errors.add("Couldn't play $what · skipped");
      unawaited(player.seekToNext().catchError((Object _) {}));
    } else {
      _errors.add("Couldn't play $what");
      unawaited(player.pause());
    }
  }

  void _wire() {
    player.playbackEventStream.listen(_broadcast, onError: (Object e, StackTrace st) => _onSourceError(e));
    player.playingStream.listen((playing) {
      if (!playing) _cancelCrossfade();
      _broadcast(player.playbackEvent);
    });
    player
        .createPositionStream(minPeriod: const Duration(milliseconds: 100), maxPeriod: const Duration(milliseconds: 250))
        .listen(_checkCrossfade);
    player.loopModeStream.listen((_) => _broadcast(player.playbackEvent));
    _watchAlbumEnd();
    player.currentIndexStream.listen((_) {
      if (!_mutating) _syncIndex();
    });
    player.durationStream.listen((d) {
      final item = mediaItem.value;
      if (item != null && d != null && item.duration != d) mediaItem.add(item.copyWith(duration: d));
    });
  }

  /// True while the queue is being edited; the player's index events are
  /// ignored until the track list matches the playlist again.
  bool _mutating = false;

  Future<T> _mutate<T>(Future<T> Function() edit) async {
    _mutating = true;
    try {
      return await edit();
    } finally {
      _mutating = false;
      _syncIndex();
    }
  }

  void _syncIndex() {
    final i = player.currentIndex;
    if (i != null && i != _index.value && i < tracks.length) _index.add(i);
    if (mediaItem.value?.id != '${current?.id}') _publishMediaItem();
  }

  Future<void> _publishMediaItem() async {
    final t = current;
    if (t == null) {
      mediaItem.add(null);
      return;
    }
    final base = MediaItem(
      id: '${t.id}',
      title: t.title,
      artist: t.artist,
      album: t.album,
      duration: t.durationMs > 0 ? t.duration : null,
      artUri: Uri.file(_art.peek(t.albumId) ?? _art.fallbackFile.path),
    );
    mediaItem.add(base);
    final uri = await _art.artUriFor(t);
    if (current?.id == t.id && uri != base.artUri) mediaItem.add(base.copyWith(artUri: uri));
    _broadcast(player.playbackEvent);
  }

  void refreshControls() => _broadcast(player.playbackEvent);

  /// Fourth notification / lock-screen button: 'like', 'shuffle', 'repeat'
  /// or 'none' (Settings → Notification).
  String notificationExtra = 'like';

  MediaControl? _extraControl() {
    switch (notificationExtra) {
      case 'like':
        final liked = current != null && (isLiked?.call(current!.id) ?? false);
        return MediaControl.custom(
          androidIcon: liked ? 'drawable/ic_heart_filled' : 'drawable/ic_heart',
          label: liked ? 'Unlike' : 'Like',
          name: 'like',
        );
      case 'shuffle':
        return MediaControl.custom(
          androidIcon: shuffleOn ? 'drawable/ic_shuffle_on' : 'drawable/ic_shuffle_off',
          label: shuffleOn ? 'Shuffle on' : 'Shuffle off',
          name: 'shuffle',
        );
      case 'repeat':
        return MediaControl.custom(
          androidIcon: switch (player.loopMode) {
            LoopMode.off => 'drawable/ic_repeat_off',
            LoopMode.all => 'drawable/ic_repeat_on',
            LoopMode.one => 'drawable/ic_repeat_one',
          },
          label: switch (player.loopMode) {
            LoopMode.off => 'Repeat off',
            LoopMode.all => 'Repeat all',
            LoopMode.one => 'Repeat one',
          },
          name: 'repeat',
        );
      default:
        return null;
    }
  }

  void _broadcast(PlaybackEvent e) {
    final playing = player.playing;
    final extra = _extraControl();
    playbackState.add(playbackState.value.copyWith(
      controls: [
        MediaControl.skipToPrevious,
        if (playing) MediaControl.pause else MediaControl.play,
        MediaControl.skipToNext,
        ?extra,
      ],
      systemActions: const {MediaAction.seek, MediaAction.seekForward, MediaAction.seekBackward},
      androidCompactActionIndices: const [0, 1, 2],
      processingState: const {
        ProcessingState.idle: AudioProcessingState.idle,
        ProcessingState.loading: AudioProcessingState.loading,
        ProcessingState.buffering: AudioProcessingState.buffering,
        ProcessingState.ready: AudioProcessingState.ready,
        ProcessingState.completed: AudioProcessingState.completed,
      }[player.processingState]!,
      playing: playing,
      updatePosition: player.position,
      bufferedPosition: player.bufferedPosition,
      speed: player.speed,
      queueIndex: e.currentIndex,
      repeatMode: switch (player.loopMode) {
        LoopMode.off => AudioServiceRepeatMode.none,
        LoopMode.one => AudioServiceRepeatMode.one,
        LoopMode.all => AudioServiceRepeatMode.all,
      },
      shuffleMode: shuffleOn ? AudioServiceShuffleMode.all : AudioServiceShuffleMode.none,
    ));
  }

  AudioSource _source(Track t) => AudioSource.uri(Uri.parse(t.uri), tag: t.id);

  // ── Loading ──────────────────────────────────────────────────────────────

  // ── Full-album mode ──────────────────────────────────────────────────────

  /// Album id while an album is playing start to finish in full-album mode.
  int? get albumModeId {
    final t = _queueTag;
    return t != null && t.startsWith('album:') ? int.tryParse(t.substring(6)) : null;
  }

  /// Emits the album id when an album in full-album mode plays to its end by
  /// itself (not when someone skips past the last song).
  final _albumFinished = StreamController<int>.broadcast();
  Stream<int> get albumFinished => _albumFinished.stream;

  Duration _lastPos = Duration.zero;
  int _lastIndex = 0;

  bool get _lastSongRanOut {
    final d = player.duration;
    return d != null && d > Duration.zero && _lastPos >= d - const Duration(seconds: 3);
  }

  void _watchAlbumEnd() {
    // Repeat off: the player stops at the end of the last song.
    player.processingStateStream.listen((s) {
      final id = albumModeId;
      if (s == ProcessingState.completed && id != null) _albumFinished.add(id);
    });
    // Repeat all: the player wraps from the last song back to the first.
    player.currentIndexStream.listen((i) {
      final id = albumModeId;
      if (id != null && i == 0 && _lastIndex == tracks.length - 1 && tracks.length > 1 && _lastSongRanOut) {
        _albumFinished.add(id);
      }
      if (i != null) _lastIndex = i;
    });
  }

  /// What started the current queue (e.g. 'radio'); null for normal queues.
  /// Any new [playTracks] call replaces it, which is how Radio knows the
  /// person has moved on to something else.
  String? get queueTag => _queueTag;
  String? _queueTag;

  /// Replaces the queue and starts playing [startIndex].
  Future<void> playTracks(List<Track> list, {int startIndex = 0, bool shuffle = false, bool autoplay = true, Duration position = Duration.zero, String? tag}) async {
    if (list.isEmpty) return;
    _queueTag = tag;
    _cancelCrossfade();
    await _mutate(() => _load(list, startIndex, shuffle, position));
    if (autoplay) unawaited(player.play());
  }

  Future<void> _load(List<Track> list, int startIndex, bool shuffle, Duration position) async {
    var order = list;
    var idx = startIndex.clamp(0, list.length - 1);
    _unshuffled = null;
    if (shuffle) {
      _unshuffled = list;
      final s = qops.shuffleKeepingCurrent(qops.QueueState(list.map((t) => t.id).toList(), idx));
      final byId = {for (final t in list) t.id: t};
      order = [for (final id in s.ids) byId[id]!];
      idx = 0;
    }
    _tracks.add(List.unmodifiable(order));
    _index.add(idx);
    _shuffle.add(shuffle);
    unawaited(_publishMediaItem());
    try {
      await player.setAudioSources(order.map(_source).toList(), initialIndex: idx, initialPosition: position);
    } on PlayerException catch (e) {
      _onSourceError(e);
    } on PlayerInterruptedException {
      return;
    }
  }

  // ── Transport ────────────────────────────────────────────────────────────

  @override
  Future<void> play() => player.play();

  @override
  Future<void> pause() {
    _cancelCrossfade();
    return player.pause();
  }

  @override
  Future<void> stop() async {
    _cancelCrossfade();
    await player.stop();
    await super.stop();
  }

  /// Swiped away from Recents (Android). While music plays it keeps playing
  /// in the foreground service; when paused there is nothing to keep alive,
  /// so the service and notification are released.
  @override
  Future<void> onTaskRemoved() async {
    if (!player.playing) await stop();
  }

  @override
  Future<void> seek(Duration position) {
    _cancelCrossfade();
    return player.seek(position);
  }

  Future<void> seekBy(Duration delta) async {
    final dur = player.duration ?? current?.duration ?? Duration.zero;
    final maxPos = dur - const Duration(seconds: 1);
    var target = player.position + delta;
    if (target < Duration.zero) target = Duration.zero;
    if (dur > Duration.zero && target > maxPos) target = maxPos;
    _cancelCrossfade();
    await player.seek(target);
  }

  @override
  Future<void> skipToNext() async {
    _cancelCrossfade();
    if (player.hasNext) {
      await player.seekToNext();
    } else if (tracks.isNotEmpty) {
      await player.seek(Duration.zero, index: 0);
      if (player.loopMode == LoopMode.off) await player.pause();
    }
  }

  /// Restarts the song when more than 3 s in, otherwise goes back.
  @override
  Future<void> skipToPrevious() async {
    _cancelCrossfade();
    if (player.position > const Duration(seconds: 3) || !player.hasPrevious) {
      await player.seek(Duration.zero);
    } else {
      await player.seekToPrevious();
    }
  }

  @override
  Future<void> skipToQueueItem(int index) async {
    if (index < 0 || index >= tracks.length) return;
    _cancelCrossfade();
    await player.seek(Duration.zero, index: index);
    if (!player.playing) unawaited(player.play());
  }

  /// 0.5× – 2×. Android's player keeps the pitch while changing tempo.
  /// The crossfade helper follows, so overlaps stay in step.
  @override
  Future<void> setSpeed(double speed) async {
    final s = speed.clamp(0.5, 2.0).toDouble();
    await player.setSpeed(s);
    await _tail?.setSpeed(s);
    _broadcast(player.playbackEvent);
  }

  @override
  Future<void> fastForward() => seekBy(const Duration(seconds: 10));

  @override
  Future<void> rewind() => seekBy(const Duration(seconds: -10));

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode repeatMode) => player.setLoopMode(switch (repeatMode) {
        AudioServiceRepeatMode.none => LoopMode.off,
        AudioServiceRepeatMode.one => LoopMode.one,
        _ => LoopMode.all,
      });

  /// off → all → one → off.
  Future<void> cycleRepeat() => player.setLoopMode(switch (player.loopMode) {
        LoopMode.off => LoopMode.all,
        LoopMode.all => LoopMode.one,
        LoopMode.one => LoopMode.off,
      });

  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode shuffleMode) =>
      setShuffle(shuffleMode != AudioServiceShuffleMode.none);

  /// Shuffles the songs around the current one without interrupting it.
  Future<void> setShuffle(bool on) async {
    if (on == shuffleOn || current == null) {
      _shuffle.add(on);
      _broadcast(player.playbackEvent);
      return;
    }
    final cur = current!;
    if (on) {
      _unshuffled = tracks;
      final rest = [...tracks]..removeAt(index);
      rest.shuffle(math.Random());
      await _mutate(() => _applyOrder([cur, ...rest], 0));
    } else {
      final original = _unshuffled ?? tracks;
      // Keep anything queued while shuffled that isn't in the original order.
      final extra = tracks.where((t) => !original.contains(t)).toList();
      final restored = [...original.where(tracks.contains), ...extra];
      await _mutate(() => _applyOrder(restored, restored.indexOf(cur)));
      _unshuffled = null;
    }
    _shuffle.add(on);
    _broadcast(player.playbackEvent);
  }

  @override
  Future<void> customAction(String name, [Map<String, dynamic>? extras]) async {
    switch (name) {
      case 'like':
        onLikePressed?.call();
      case 'shuffle':
        await setShuffle(!shuffleOn);
      case 'repeat':
        await cycleRepeat();
    }
  }

  // ── Queue editing (mirrored into the player's playlist) ──────────────────

  /// Rewrites the playlist around the current item, which is never touched.
  Future<void> _applyOrder(List<Track> order, int newIndex) async {
    final len = tracks.length;
    final i = index;
    if (i + 1 < len) await player.removeAudioSourceRange(i + 1, len);
    if (i > 0) await player.removeAudioSourceRange(0, i);
    final before = order.sublist(0, newIndex);
    final after = order.sublist(newIndex + 1);
    if (before.isNotEmpty) await player.insertAudioSources(0, before.map(_source).toList());
    if (after.isNotEmpty) await player.addAudioSources(after.map(_source).toList());
    _tracks.add(List.unmodifiable(order));
    _index.add(newIndex);
  }

  Future<void> playNextTrack(Track t) => _mutate(() => _playNextTrack(t));

  Future<void> _playNextTrack(Track t) async {
    if (tracks.isEmpty) return playTracks([t]);
    final existing = tracks.indexOf(t);
    if (existing == index) return;
    if (existing >= 0) await _removeAt(existing);
    final pos = index + 1;
    await player.insertAudioSource(pos, _source(t));
    _tracks.add(List.unmodifiable([...tracks]..insert(pos, t)));
  }

  Future<void> addToQueue(Track t) => _mutate(() => _addToQueue(t));

  Future<void> _addToQueue(Track t) async {
    if (tracks.isEmpty) return playTracks([t]);
    await player.addAudioSource(_source(t));
    _tracks.add(List.unmodifiable([...tracks, t]));
    if (_unshuffled != null) _unshuffled = [..._unshuffled!, t];
  }

  /// Appends several songs in one playlist edit (Radio refills).
  Future<void> addAllToQueue(List<Track> list) => _mutate(() async {
        if (list.isEmpty) return;
        await player.addAudioSources(list.map(_source).toList());
        _tracks.add(List.unmodifiable([...tracks, ...list]));
        if (_unshuffled != null) _unshuffled = [..._unshuffled!, ...list];
      });

  Future<void> removeAt(int at) => _mutate(() => _removeAt(at));

  Future<void> _removeAt(int at) async {
    if (at < 0 || at >= tracks.length || at == index) return;
    await player.removeAudioSourceAt(at);
    final list = [...tracks]..removeAt(at);
    _tracks.add(List.unmodifiable(list));
    if (at < index) _index.add(index - 1);
  }

  Future<void> moveTrack(int from, int to) => _mutate(() => _moveTrack(from, to));

  Future<void> _moveTrack(int from, int to) async {
    if (from == to || from < 0 || to < 0 || from >= tracks.length || to >= tracks.length) return;
    final q = qops.move(qops.QueueState(tracks.map((t) => t.id).toList(), index), from, to);
    await player.moveAudioSource(from, to);
    final list = [...tracks];
    final item = list.removeAt(from);
    list.insert(to, item);
    _tracks.add(List.unmodifiable(list));
    _index.add(q.index);
  }

  Future<void> clearUpNext() => _mutate(() => _clearUpNext());

  Future<void> _clearUpNext() async {
    final len = tracks.length;
    if (index + 1 < len) await player.removeAudioSourceRange(index + 1, len);
    _tracks.add(List.unmodifiable(tracks.sublist(0, math.min(len, index + 1))));
  }

  /// Applies edited tags/likes to queued copies so the UI stays in sync.
  void refreshTracks(Map<int, Track> byId) {
    if (tracks.isEmpty) return;
    _tracks.add(List.unmodifiable([for (final t in tracks) byId[t.id] ?? t]));
    final cur = current;
    final item = mediaItem.value;
    if (cur != null && item != null && (item.title != cur.title || item.artist != cur.artist)) {
      mediaItem.add(item.copyWith(title: cur.title, artist: cur.artist, album: cur.album));
    }
    _broadcast(player.playbackEvent);
  }
}
