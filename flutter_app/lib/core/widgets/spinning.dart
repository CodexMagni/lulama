import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../theme/motion.dart';

/// Turns [child] like a record on a turntable while [spinning]: spins up,
/// coasts to a stop when paused, and carries on from the same angle when
/// playback resumes. Still when Motion Studio's artwork motion is off or
/// motion is reduced. Pauses with the app (TickerMode) at no cost.
class Spinning extends StatefulWidget {
  const Spinning({super.key, required this.spinning, required this.child, this.secondsPerTurn = 1.8});

  final bool spinning;
  final Widget child;

  /// 1.8 s per turn ≈ 33⅓ rpm.
  final double secondsPerTurn;

  @override
  State<Spinning> createState() => _SpinningState();
}

class _SpinningState extends State<Spinning> with TickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(vsync: this, duration: const Duration(seconds: 1));
  late final AnimationController _speed = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
  final _angle = ValueNotifier<double>(0);
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    _clock.addListener(_tick);
    _sync();
  }

  @override
  void didUpdateWidget(Spinning old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final want = widget.spinning && Motion.artwork;
    if (want) {
      if (!_clock.isAnimating) {
        _last = Duration.zero;
        _clock.repeat();
      }
      _speed.animateTo(1, curve: Curves.easeOut);
    } else if (_speed.value > 0 || _clock.isAnimating) {
      _speed.animateTo(0, curve: Curves.easeOut).whenComplete(() {
        if (mounted && !(widget.spinning && Motion.artwork)) _clock.stop();
      });
    }
  }

  // Angle is integrated from speed so slowing down never jumps backwards.
  void _tick() {
    final now = _clock.lastElapsedDuration ?? Duration.zero;
    var dt = (now - _last).inMicroseconds / 1e6;
    if (dt < 0 || dt > 0.1) dt = 0.016;
    _last = now;
    _angle.value = (_angle.value + dt * _speed.value * 2 * math.pi / widget.secondsPerTurn) % (2 * math.pi);
  }

  @override
  void dispose() {
    _clock.dispose();
    _speed.dispose();
    _angle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<double>(
        valueListenable: _angle,
        // The child is built once; only the rotation changes per frame.
        child: RepaintBoundary(child: widget.child),
        builder: (_, a, child) => Transform.rotate(angle: a, child: child),
      );
}
