import 'dart:async';

/// Hold Next/Previous to fast-forward/rewind (section 7.20).
///
/// * Hold detected after 350 ms.
/// * Then one step every 250 ms: the base step (5/10/15 s) for the first 2 s
///   of holding, double after that.
/// * The target is clamped to 0 … duration − 1 s.
/// * The caller seeks to the target when the finger lifts.
class HoldSeekController {
  HoldSeekController({Duration Function()? clock}) : _clock = clock;

  static const int detectDelayMs = 350;
  static const int tickIntervalMs = 250;
  static const int accelThresholdMs = 2000;

  final Duration Function()? _clock;
  final Stopwatch _sw = Stopwatch();
  Timer? _detectTimer;
  Timer? _tickTimer;
  bool _holding = false;

  bool get isHolding => _holding;

  int _elapsedMs() => _clock?.call().inMilliseconds ?? _sw.elapsedMilliseconds;

  /// Seconds added by one tick at [elapsedMs] since the finger went down.
  static int computeStepSeconds(int elapsedMs, int baseStepSec) {
    if (elapsedMs < detectDelayMs) return 0;
    return elapsedMs >= accelThresholdMs ? baseStepSec * 2 : baseStepSec;
  }

  static int clampSeekPosition(int currentSec, int deltaSec, int durationSec) {
    final maxPos = durationSec <= 0 ? 0 : durationSec - 1;
    return (currentSec + deltaSec).clamp(0, maxPos);
  }

  /// [direction] is +1 for Next (forward) and −1 for Previous (rewind).
  /// [onHoldStart] fires once the press becomes a hold (so the tap action
  /// must not run). [onStep] reports the target and the running total.
  void start({
    required int direction,
    required int baseStepSec,
    required int initialPositionSec,
    required int durationSec,
    required void Function(int targetSec, int totalDeltaSec) onStep,
    void Function()? onHoldStart,
  }) {
    cancel();
    _sw
      ..reset()
      ..start();
    var total = 0;
    var target = initialPositionSec;
    _detectTimer = Timer(const Duration(milliseconds: detectDelayMs), () {
      _holding = true;
      onHoldStart?.call();
      void tick() {
        final step = computeStepSeconds(_elapsedMs(), baseStepSec);
        if (step == 0) return;
        final next = clampSeekPosition(target, step * direction, durationSec);
        total += next - target;
        target = next;
        onStep(target, total);
      }

      tick();
      _tickTimer = Timer.periodic(const Duration(milliseconds: tickIntervalMs), (_) => tick());
    });
  }

  /// Ends the gesture. Returns true when it was a hold (not a tap).
  bool stop() {
    final wasHold = _holding;
    cancel();
    return wasHold;
  }

  void cancel() {
    _detectTimer?.cancel();
    _tickTimer?.cancel();
    _detectTimer = null;
    _tickTimer = null;
    _holding = false;
    _sw.stop();
  }
}
