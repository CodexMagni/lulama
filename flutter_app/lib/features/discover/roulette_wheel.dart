import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/logic/rediscover.dart';
import '../../core/theme/typography.dart';
import '../../core/theme/motion.dart';

/// Listening Roulette wheel. [spinTo] turns it several times and settles the
/// chosen slice under the pointer, with a light tick as each slice passes.
/// With "reduce motion" on it jumps straight to the result.
class RouletteWheel extends StatefulWidget {
  const RouletteWheel({super.key, required this.slices, required this.accent, required this.glow, this.size = 260});

  final List<RouletteSlice> slices;
  final Color accent;
  final Color glow;
  final double size;

  @override
  State<RouletteWheel> createState() => RouletteWheelState();
}

class RouletteWheelState extends State<RouletteWheel> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3600));
  double _from = 0;
  double _to = 0;
  double _angle = 0;
  int _lastTick = -1;

  double get _sweep => 2 * math.pi / widget.slices.length;

  @override
  void initState() {
    super.initState();
    _c.addListener(() {
      final t = Curves.easeOutQuart.transform(_c.value);
      setState(() => _angle = _from + (_to - _from) * t);
      // Tick when a slice boundary passes the pointer.
      final tick = (_angle / _sweep).floor();
      if (tick != _lastTick) {
        _lastTick = tick;
        Motion.tick();
      }
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  bool get spinning => _c.isAnimating;

  /// Spins and stops on slice [index]. Completes when the wheel stops.
  Future<void> spinTo(int index, math.Random rng) async {
    // Slice i's centre sits at (i + 0.5) × sweep clockwise from the top; turn
    // the wheel back by that much (plus whole turns) to bring it to the pointer.
    final jitter = (rng.nextDouble() - 0.5) * _sweep * 0.6;
    final target = -((index + 0.5) * _sweep) + jitter;
    final base = _angle - (_angle % (2 * math.pi));
    _from = _angle;
    _to = base + 2 * math.pi * 6 + target;
    if (MediaQuery.disableAnimationsOf(context)) {
      setState(() => _angle = _to);
    } else {
      await _c.forward(from: 0);
    }
    Motion.thud();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return Semantics(
      label: 'Listening Roulette wheel with ${widget.slices.length} choices',
      child: SizedBox(
        width: s,
        height: s + 14,
        child: Stack(alignment: Alignment.topCenter, children: [
          Positioned(
            top: 14,
            child: Transform.rotate(
              angle: _angle,
              child: CustomPaint(
                size: Size.square(s),
                painter: _WheelPainter(widget.slices, widget.accent, widget.glow),
              ),
            ),
          ),
          // Pointer.
          CustomPaint(size: const Size(26, 24), painter: _PointerPainter(widget.accent)),
        ]),
      ),
    );
  }
}

class _WheelPainter extends CustomPainter {
  _WheelPainter(this.slices, this.accent, this.glow);
  final List<RouletteSlice> slices;
  final Color accent;
  final Color glow;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final sweep = 2 * math.pi / slices.length;
    final rect = Rect.fromCircle(center: c, radius: r);
    for (var i = 0; i < slices.length; i++) {
      final start = -math.pi / 2 + i * sweep;
      final base = i.isEven ? glow : const Color(0xFF1C1F26);
      canvas.drawArc(rect, start, sweep, true, Paint()..color = base.withValues(alpha: i.isEven ? 0.75 : 1));
      canvas.drawArc(
        rect,
        start,
        sweep,
        true,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = const Color(0x55FFFFFF),
      );
      // Label along the slice's centre line, reading outward.
      final mid = start + sweep / 2;
      final tp = TextPainter(
        text: TextSpan(text: slices[i].label, style: T.body(11, weight: FontWeight.w600)),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: r * 0.62);
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(mid);
      tp.paint(canvas, Offset(r * 0.30, -tp.height / 2));
      canvas.restore();
    }
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = accent,
    );
    canvas.drawCircle(c, r * 0.13, Paint()..color = accent);
    canvas.drawCircle(c, r * 0.05, Paint()..color = const Color(0xFF0B0C10));
  }

  @override
  bool shouldRepaint(_WheelPainter old) => old.slices != slices || old.accent != accent || old.glow != glow;
}

class _PointerPainter extends CustomPainter {
  _PointerPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawShadow(path, Colors.black, 3, false);
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_PointerPainter old) => old.color != color;
}
