/// One time a song was played: when it started, how long it was heard, and
/// whether it was heard to the end. Stored only on the phone (play_history),
/// for stats, "On this day", the yearly recap and mood mixes.
class PlayEvent {
  const PlayEvent({required this.trackId, required this.startedMs, required this.listenedMs, required this.completed});

  final int trackId;

  /// Milliseconds since the epoch, local clock.
  final int startedMs;
  final int listenedMs;
  final bool completed;

  DateTime get started => DateTime.fromMillisecondsSinceEpoch(startedMs);

  /// Left early: under 30 seconds and not to the end.
  bool get skipped => !completed && listenedMs < skipBelowMs;

  static const skipBelowMs = 30000;

  /// Shorter than this is not a play at all (a quick tap through).
  static const minimumMs = 3000;

  /// Heard to the end when this much of the song was heard.
  static const completeFraction = 0.8;

  /// The event for a song that just stopped being the playing one, or null
  /// when it was barely heard.
  static PlayEvent? finish({required int trackId, required int startedMs, required int listenedMs, required int durationMs}) {
    if (listenedMs < minimumMs) return null;
    final done = durationMs > 0 && listenedMs >= durationMs * completeFraction;
    return PlayEvent(trackId: trackId, startedMs: startedMs, listenedMs: listenedMs, completed: done);
  }

  Map<String, Object?> toRow() => {
        'track_id': trackId,
        'started': startedMs,
        'listened_ms': listenedMs,
        'completed': completed ? 1 : 0,
      };

  static PlayEvent fromRow(Map<String, Object?> r) => PlayEvent(
        trackId: r['track_id']! as int,
        startedMs: r['started']! as int,
        listenedMs: r['listened_ms']! as int,
        completed: r['completed'] == 1,
      );
}
