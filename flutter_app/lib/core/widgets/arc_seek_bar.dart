import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/aura.dart';
import '../theme/tokens.dart';
import '../theme/typography.dart';
import '../utils/duration_format.dart';
import '../theme/motion.dart';

/// Arc seek bar around the disc (7.4). In canvas angles (clockwise from +x,
/// y down) the arc starts at 200° (upper left), runs through the bottom and
/// ends at −20° (upper right): a sweep of −220°.
class ArcSeekBar extends StatefulWidget {
  const ArcSeekBar({
    super.key,
    required this.radius,
    required this.progress,
    required this.duration,
    required this.onSeek,
    required this.accent,
    this.startDeg = 200,
    this.sweepDeg = -220,
    this.stroke = 4,
    this.knob = 13,
  });

  final double radius;
  final double progress;
  final Duration duration;
  final ValueChanged<Duration> onSeek;
  final Color accent;
  final double startDeg;
  final double sweepDeg;
  final double stroke;
  final double knob;

  /// Maps a canvas angle (degrees) to 0..1 along the arc; clamps in the gap.
  static double fractionForAngle(double angleDeg, {double startDeg = 200, double sweepDeg = -220}) {
    final dir = sweepDeg.sign; // −1 = counter-clockwise on canvas
    final span = sweepDeg.abs();
    var d = ((angleDeg - startDeg) * dir) % 360;
    if (d < 0) d += 360;
    if (d <= span) return d / span;
    // In the gap: snap to the nearer end.
    return d - span < (360 - span) / 2 ? 1 : 0;
  }

  @override
  State<ArcSeekBar> createState() => _ArcSeekBarState();
}

class _ArcSeekBarState extends State<ArcSeekBar> {
  double? _drag;

  double _fractionAt(Offset local, Size size) {
    final c = size.center(Offset.zero);
    final v = local - c;
    final deg = math.atan2(v.dy, v.dx) * 180 / math.pi;
    return ArcSeekBar.fractionForAngle(deg, startDeg: widget.startDeg, sweepDeg: widget.sweepDeg);
  }

  bool _nearArc(Offset local, Size size) {
    final dist = (local - size.center(Offset.zero)).distance;
    return (dist - widget.radius).abs() < 36;
  }

  void _update(Offset local, Size size) {
    final f = _fractionAt(local, size);
    if (_drag == null || (f - _drag!).abs() > 0.004) Motion.tick();
    setState(() => _drag = f);
  }

  void _commit() {
    final f = _drag;
    if (f != null) widget.onSeek(widget.duration * f);
    setState(() => _drag = null);
  }

  @override
  Widget build(BuildContext context) {
    final size = Size.square(widget.radius * 2 + widget.knob * 2 + 8);
    final shown = _drag ?? widget.progress;
    return Semantics(
      slider: true,
      label: 'Seek',
      value: fmtDuration(widget.duration * widget.progress),
      increasedValue: fmtDuration(widget.duration * widget.progress + const Duration(seconds: 10)),
      decreasedValue: fmtDuration(widget.duration * widget.progress - const Duration(seconds: 10)),
      onIncrease: () => widget.onSeek(widget.duration * widget.progress + const Duration(seconds: 10)),
      onDecrease: () => widget.onSeek(widget.duration * widget.progress - const Duration(seconds: 10)),
      child: SizedBox.fromSize(
        size: size,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onPanStart: (d) {
            if (_nearArc(d.localPosition, size)) _update(d.localPosition, size);
          },
          onPanUpdate: (d) {
            if (_drag != null) _update(d.localPosition, size);
          },
          onPanEnd: (_) => _commit(),
          onPanCancel: () => setState(() => _drag = null),
          onTapUp: (d) {
            if (_nearArc(d.localPosition, size)) {
              _update(d.localPosition, size);
              _commit();
            }
          },
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _ArcPainter(
                      radius: widget.radius,
                      progress: shown,
                      accent: widget.accent,
                      startDeg: widget.startDeg,
                      sweepDeg: widget.sweepDeg,
                      stroke: widget.stroke,
                      knob: widget.knob,
                      dragging: _drag != null,
                    ),
                  ),
                ),
              ),
              if (_drag != null)
                Align(
                  alignment: const Alignment(0, 0.15),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: AuraSpace.md, vertical: AuraSpace.xs),
                    decoration: BoxDecoration(color: widget.accent, borderRadius: BorderRadius.circular(AuraRadius.full)),
                    child: Text(fmtDuration(widget.duration * _drag!),
                        style: T.body(15, weight: FontWeight.w600, color: Aura.of(context).onAccent)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ArcPainter extends CustomPainter {
  _ArcPainter({
    required this.radius,
    required this.progress,
    required this.accent,
    required this.startDeg,
    required this.sweepDeg,
    required this.stroke,
    required this.knob,
    required this.dragging,
  });

  final double radius;
  final double progress;
  final Color accent;
  final double startDeg;
  final double sweepDeg;
  final double stroke;
  final double knob;
  final bool dragging;

  static double _rad(double d) => d * math.pi / 180;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final rect = Rect.fromCircle(center: c, radius: radius);
    final track = Paint()
      ..color = Colors.white.withValues(alpha: 0.2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, _rad(startDeg), _rad(sweepDeg), false, track);
    final p = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, _rad(startDeg), _rad(sweepDeg * progress), false, p);
    final a = _rad(startDeg + sweepDeg * progress);
    final k = c + Offset(math.cos(a), math.sin(a)) * radius;
    final r = dragging ? knob * 1.2 : knob;
    canvas.drawCircle(k, r, Paint()..color = LulamaTokens.midnight);
    canvas.drawCircle(
        k,
        r - 2,
        Paint()
          ..color = accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4);
  }

  @override
  bool shouldRepaint(_ArcPainter o) =>
      o.progress != progress || o.accent != accent || o.dragging != dragging || o.radius != radius;
}
