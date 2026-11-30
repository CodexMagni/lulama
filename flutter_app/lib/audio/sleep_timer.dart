import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'player_controller.dart';

/// Sleep timer with optional 10 s fade-out (7.13).
class SleepState {
  const SleepState({this.endsAt, this.endOfSong = false, this.fade = true, this.total = Duration.zero, this.now});
  final DateTime? endsAt;
  final bool endOfSong;
  final bool fade;
  final Duration total;
  final DateTime? now;

  bool get active => endsAt != null || endOfSong;
  Duration get remaining {
    if (endsAt == null) return Duration.zero;
    final r = endsAt!.difference(now ?? DateTime.now());
    return r.isNegative ? Duration.zero : r;
  }

  /// Short label for chips / the island: "Sleep in 24 min".
  String get label {
    if (endOfSong) return 'Stops after this song';
    final r = remaining;
    if (r.inMinutes >= 1) return 'Sleep in ${r.inMinutes + (r.inSeconds % 60 > 0 ? 1 : 0)} min';
    return 'Sleep in ${r.inSeconds} s';
  }
}

const fadeWindow = Duration(seconds: 10);

/// Volume factor at [remaining] when fading over [fadeWindow].
double fadeFactor(Duration remaining) {
  if (remaining >= fadeWindow) return 1;
  if (remaining <= Duration.zero) return 0;
  return remaining.inMilliseconds / fadeWindow.inMilliseconds;
}

class SleepTimerNotifier extends Notifier<SleepState> {
  Timer? _timer;
  StreamSubscription<int>? _indexSub;

  @override
  SleepState build() {
    ref.onDispose(_stopTimers);
    return const SleepState();
  }

  void start(Duration d, {required bool fade}) {
    _stopTimers();
    final now = DateTime.now();
    state = SleepState(endsAt: now.add(d), fade: fade, total: d, now: now);
    _timer = Timer.periodic(const Duration(milliseconds: 250), (_) => _tick());
  }

  void startEndOfSong({required bool fade}) {
    _stopTimers();
    final h = ref.read(audioHandlerProvider);
    final startIndex = h.index;
    state = SleepState(endOfSong: true, fade: fade);
    // Fade the tail of the current song, then pause on the change.
    _timer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!state.fade) return;
      final dur = h.player.duration;
      if (dur == null) return;
      h.setFade(fadeFactor(dur - h.player.position));
    });
    _indexSub = h.indexStream.skip(1).listen((i) {
      if (i != startIndex) _finish(seekToStart: true);
    });
  }

  void _tick() {
    final now = DateTime.now();
    state = SleepState(endsAt: state.endsAt, fade: state.fade, total: state.total, now: now);
    final h = ref.read(audioHandlerProvider);
    final r = state.remaining;
    if (state.fade) h.setFade(fadeFactor(r));
    if (r <= Duration.zero) _finish();
  }

  Future<void> _finish({bool seekToStart = false}) async {
    final h = ref.read(audioHandlerProvider);
    _stopTimers();
    await h.pause();
    if (seekToStart) await h.seek(Duration.zero);
    h.setFade(1);
    state = const SleepState();
  }

  void cancel() {
    _stopTimers();
    ref.read(audioHandlerProvider).setFade(1);
    state = const SleepState();
  }

  void _stopTimers() {
    _timer?.cancel();
    _timer = null;
    _indexSub?.cancel();
    _indexSub = null;
  }
}

final sleepTimerProvider = NotifierProvider<SleepTimerNotifier, SleepState>(SleepTimerNotifier.new);
