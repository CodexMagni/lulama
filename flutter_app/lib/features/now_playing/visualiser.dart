import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/aura.dart';

/// Visualiser styles. "off" is the default.
enum VisualiserStyle {
  off('Off'),
  bars('Bars'),
  wave('Wave'),
  dots('Dots');

  const VisualiserStyle(this.label);
  final String label;

  static VisualiserStyle fromName(String? n) => values.asNameMap()[n] ?? off;
}

/// Band heights (0.12..1) for a moment in a song. Decorative: a smooth
/// pattern from the song's id and the time, not the sound itself (hearing
/// the sound would need the microphone permission, which LULAMA doesn't
/// ask for). Same song and time → same picture.
List<double> visualiserLevels(int seed, double seconds, int bands) {
  final r = math.Random(seed);
  return [
    for (var i = 0; i < bands; i++)
      () {
        final f1 = 0.6 + r.nextDouble() * 1.4, f2 = 1.7 + r.nextDouble() * 2.3;
        final p1 = r.nextDouble() * 2 * math.pi, p2 = r.nextDouble() * 2 * math.pi;
        // Lower bands move slower and higher, like a real spectrum's shape.
        final shape = 1 - 0.45 * i / math.max(1, bands - 1);
        final v = 0.5 + 0.3 * math.sin(seconds * f1 + p1) + 0.2 * math.sin(seconds * f2 + p2);
        return (0.12 + 0.88 * v * shape).clamp(0.12, 1.0);
      }(),
  ];
}

/// The visualiser strip. Repaints only (no rebuilds) at about 30 fps while
/// playing; stops when paused, hidden, set to off or with reduce motion.
class Visualiser extends StatefulWidget {
  const Visualiser({super.key, required this.style, required this.playing, required this.seed, this.height = 32, this.bands = 24});

  final VisualiserStyle style;
  final bool playing;
  final int seed;
  final double height;
  final int bands;

  /// Minimum time between repaints.
  static const frame = Duration(milliseconds: 33);

  @override
  State<Visualiser> createState() => _VisualiserState();
}

class _VisualiserState extends State<Visualiser> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_onTick);
  final _time = ValueNotifier<double>(0);
  Duration _last = Duration.zero;
  Duration _base = Duration.zero;
  double _offset = 0;

  bool get _run => widget.playing && widget.style != VisualiserStyle.off && !AuraMotion.reduced(context);

  void _onTick(Duration elapsed) {
    if (elapsed - _last < Visualiser.frame) return; // ~30 fps is plenty
    _last = elapsed;
    _time.value = _offset + (elapsed - _base).inMicroseconds / 1e6;
  }

  void _sync() {
    if (_run && !_ticker.isActive) {
      _base = Duration.zero;
      _last = Duration.zero;
      _offset = _time.value;
      _ticker.start();
    } else if (!_run && _ticker.isActive) {
      _ticker.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(Visualiser old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.style == VisualiserStyle.off) return const SizedBox.shrink();
    final a = Aura.of(context);
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: SizedBox(
          height: widget.height,
          width: double.infinity,
          child: CustomPaint(painter: _VisualiserPainter(widget.style, widget.seed, widget.bands, _time, a.accent, still: !_run)),
        ),
      ),
    );
  }
}

class _VisualiserPainter extends CustomPainter {
  _VisualiserPainter(this.style, this.seed, this.bands, this.time, this.color, {required this.still}) : super(repaint: time);
  final VisualiserStyle style;
  final int seed;
  final int bands;
  final ValueNotifier<double> time;
  final Color color;
  final bool still;

  @override
  void paint(Canvas canvas, Size size) {
    // Paused: a low, even rest line.
    final levels = still ? List.filled(bands, 0.12) : visualiserLevels(seed, time.value, bands);
    final slot = size.width / bands;
    final paint = Paint()..color = color.withValues(alpha: 0.8);
    switch (style) {
      case VisualiserStyle.bars:
        final w = math.max(2.0, slot - 3);
        for (var i = 0; i < bands; i++) {
          final h = size.height * levels[i];
          final x = i * slot + (slot - w) / 2;
          canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, size.height - h, w, h), Radius.circular(w / 2)), paint);
        }
      case VisualiserStyle.wave:
        final path = Path();
        for (var i = 0; i < bands; i++) {
          final x = i * slot + slot / 2;
          final y = size.height / 2 + (i.isEven ? -1 : 1) * levels[i] * size.height / 2.4;
          i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
        }
        canvas.drawPath(path, paint..style = PaintingStyle.stroke..strokeWidth = 2..strokeJoin = StrokeJoin.round);
      case VisualiserStyle.dots:
        for (var i = 0; i < bands; i++) {
          canvas.drawCircle(Offset(i * slot + slot / 2, size.height / 2), 1.5 + levels[i] * math.min(slot, size.height) / 2.6, paint);
        }
      case VisualiserStyle.off:
        break;
    }
  }

  @override
  bool shouldRepaint(_VisualiserPainter o) => o.style != style || o.seed != seed || o.color != color || o.still != still;
}
