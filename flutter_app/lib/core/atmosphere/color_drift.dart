import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/aura.dart';

/// [base] with its hue nudged along a slow wave: [phase] 0..1 is one full
/// cycle, swinging at most [degrees] either way. Saturation and lightness
/// stay put, so contrast doesn't change.
Color driftColor(Color base, double phase, {double degrees = 10}) {
  final hsl = HSLColor.fromColor(base);
  if (hsl.saturation < 0.05) return base; // greys have no hue to drift
  final hue = (hsl.hue + degrees * math.sin(2 * math.pi * phase)) % 360;
  return hsl.withHue(hue < 0 ? hue + 360 : hue).toColor();
}

/// While [active], steps the colour along the drift every [step] (not every
/// frame: the screen only repaints while the caller's colour tween runs).
/// Stops with reduce motion or when paused.
class ColorDrift extends StatefulWidget {
  const ColorDrift({super.key, required this.color, required this.active, required this.builder, this.step = const Duration(seconds: 6), this.steps = 8});

  final Color color;
  final bool active;
  final Widget Function(BuildContext, Color) builder;
  final Duration step;

  /// Steps per full cycle (8 × 6 s ≈ a 48 s wave).
  final int steps;

  @override
  State<ColorDrift> createState() => _ColorDriftState();
}

class _ColorDriftState extends State<ColorDrift> {
  Timer? _timer;
  var _i = 0;

  bool get _on => widget.active && !AuraMotion.reduced(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(ColorDrift old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (_on && _timer == null) {
      _timer = Timer.periodic(widget.step, (_) => setState(() => _i = (_i + 1) % widget.steps));
    } else if (!_on) {
      _timer?.cancel();
      _timer = null;
      _i = 0;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _on ? driftColor(widget.color, _i / widget.steps) : widget.color);
}
