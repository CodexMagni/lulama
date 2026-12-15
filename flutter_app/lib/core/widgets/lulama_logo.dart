import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../audio/player_controller.dart';
import '../../data/repositories/settings_repository.dart';
import '../theme/aura.dart';
import '../theme/typography.dart';

// ── The Echo Mark ──────────────────────────────────────────────────────────

/// LULAMA's mark on an 84 × 84 grid: a smiling cradle, a floating dot and
/// three audio bars inside the cradle.
abstract final class EchoMarkGeometry {
  static const grid = 84.0;
  static const strokeWidth = 6.5;

  /// The U-smile cradle, from (19, 36) round the bottom to (67, 34).
  static Path cradle() => Path()
    ..moveTo(19, 36)
    ..cubicTo(21, 68, 62, 72, 67, 34);

  static const dot = Offset(12, 66);
  static const dotRadius = 4.2;
  static const barX = [31.0, 41.5, 52.0];
  static const barHeight = [13.0, 20.0, 13.0];
  static const barWidth = 6.5;
  static const barCentreY = 44.0;
}

class EchoMarkPainter extends CustomPainter {
  EchoMarkPainter({
    required this.color,
    required this.accent,
    this.bars = const [1, 1, 1],
    this.cradle = 1,
    this.dot = 1,
  });

  final Color color;
  final Color accent;

  /// Height of each bar (1 = resting).
  final List<double> bars;

  /// How much of the cradle is drawn (0–1), and the dot's size (0–1+).
  final double cradle;
  final double dot;

  @override
  void paint(Canvas canvas, Size size) {
    final k = math.min(size.width, size.height) / EchoMarkGeometry.grid;
    canvas.save();
    canvas.translate((size.width - EchoMarkGeometry.grid * k) / 2, (size.height - EchoMarkGeometry.grid * k) / 2);
    canvas.scale(k);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = EchoMarkGeometry.strokeWidth
      ..strokeCap = StrokeCap.round;
    if (cradle > 0) canvas.drawPath(revealPath(EchoMarkGeometry.cradle(), cradle), stroke);
    if (dot > 0) canvas.drawCircle(EchoMarkGeometry.dot, EchoMarkGeometry.dotRadius * dot, Paint()..color = accent);
    for (var i = 0; i < 3; i++) {
      final h = math.max(EchoMarkGeometry.barWidth, EchoMarkGeometry.barHeight[i] * bars[i]);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(EchoMarkGeometry.barX[i], EchoMarkGeometry.barCentreY), width: EchoMarkGeometry.barWidth, height: h),
          const Radius.circular(EchoMarkGeometry.barWidth / 2),
        ),
        Paint()..color = i == 1 ? accent : color,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(EchoMarkPainter old) =>
      old.color != color || old.accent != accent || old.cradle != cradle || old.dot != dot || !_same(old.bars, bars);

  static bool _same(List<double> a, List<double> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// The first [progress] (0–1) of [path], by length.
Path revealPath(Path path, double progress) {
  if (progress >= 1) return path;
  final out = Path();
  final metrics = path.computeMetrics().toList();
  final total = metrics.fold<double>(0, (s, m) => s + m.length);
  var left = total * progress.clamp(0.0, 1.0);
  for (final PathMetric m in metrics) {
    if (left <= 0) break;
    out.addPath(m.extractPath(0, math.min(left, m.length)), Offset.zero);
    left -= m.length;
  }
  return out;
}

/// The Echo Mark, still. Square: [height] × [height].
class LulamaLogo extends StatelessWidget {
  const LulamaLogo({super.key, this.height = 24, this.color = Colors.white, this.accent});
  final double height;
  final Color color;
  final Color? accent;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(height),
        painter: EchoMarkPainter(color: color, accent: accent ?? Aura.of(context).accent),
      );
}

/// The Echo Mark with its bars breathing while music plays (still when
/// paused or when animations are reduced).
class LivingEchoMark extends ConsumerStatefulWidget {
  const LivingEchoMark({super.key, this.height = 24, this.color = Colors.white, this.accent});
  final double height;
  final Color color;
  final Color? accent;

  @override
  ConsumerState<LivingEchoMark> createState() => _LivingEchoMarkState();
}

class _LivingEchoMarkState extends ConsumerState<LivingEchoMark> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final playing = ref.watch(playingProvider).value ?? false;
    final live = playing && !AuraMotion.reduced(context);
    if (live && !_c.isAnimating) {
      _c.repeat();
    } else if (!live && _c.isAnimating) {
      _c.stop();
      _c.value = 0;
    }
    final accent = widget.accent ?? Aura.of(context).accent;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, _) => CustomPaint(
        size: Size.square(widget.height),
        painter: EchoMarkPainter(
          color: widget.color,
          accent: accent,
          bars: [for (var i = 0; i < 3; i++) breathe(_c.value, i)],
        ),
      ),
    );
  }

  /// Bar [i]'s height at [t] (0–1 of one breath): ±25 %, each bar offset.
  static double breathe(double t, int i) => 1 + 0.25 * math.sin(t * math.pi * 2 + i * 2.1);
}

// ── The glass face (first stage of the intro) ─────────────────────────────

/// A translucent glass dome with two pill eyes and a smile. [blink] 0–1
/// closes the eyes.
class GlassFacePainter extends CustomPainter {
  GlassFacePainter({required this.tint, required this.ink, this.blink = 0});
  final Color tint;
  final Color ink;
  final double blink;

  @override
  void paint(Canvas canvas, Size size) {
    final k = math.min(size.width, size.height) / 84;
    canvas.save();
    canvas.translate((size.width - 84 * k) / 2, (size.height - 84 * k) / 2);
    canvas.scale(k);
    const c = Offset(42, 42);
    const r = 36.0;
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.white.withValues(alpha: 0.32), tint.withValues(alpha: 0.22), Colors.white.withValues(alpha: 0.16)],
          stops: const [0, 0.55, 1],
        ).createShader(rect),
    );
    // Rim: bright top-left, soft bottom-right.
    canvas.drawCircle(
      c,
      r - 0.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.white.withValues(alpha: 0.7), Colors.white.withValues(alpha: 0.1)],
        ).createShader(rect),
    );
    // Specular highlight.
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r - 6),
      math.pi * 1.08,
      math.pi * 0.42,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
    final eyeH = 11 * (1 - blink * 0.85);
    for (final x in [33.0, 51.0]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, 38), width: 5.5, height: eyeH), const Radius.circular(2.75)),
        Paint()..color = ink,
      );
    }
    canvas.drawPath(
      Path()
        ..moveTo(31, 52)
        ..quadraticBezierTo(42, 62, 53, 52),
      Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.4
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(GlassFacePainter old) => old.tint != tint || old.ink != ink || old.blink != blink;
}

// ── The hand-written "lulama" ─────────────────────────────────────────────

/// The written name on a 290 × 124 grid (baseline 90, x-height 62).
abstract final class LulamaScriptGeometry {
  static const size = Size(290, 124);

  /// One continuous stroke: l, u, l, a, m, a and a curling tail.
  static Path letters() => Path()
    ..moveTo(6, 88)
    // l
    ..cubicTo(24, 76, 44, 30, 40, 14)
    ..cubicTo(36, 2, 22, 14, 25, 46)
    ..cubicTo(27, 70, 29, 90, 40, 90)
    // u
    ..cubicTo(48, 90, 52, 74, 54, 62)
    ..cubicTo(52, 76, 51, 90, 62, 90)
    ..cubicTo(72, 90, 76, 74, 78, 62)
    ..cubicTo(76, 76, 76, 90, 88, 90)
    // l
    ..cubicTo(102, 86, 114, 30, 110, 14)
    ..cubicTo(106, 2, 92, 14, 95, 46)
    ..cubicTo(97, 70, 99, 90, 112, 90)
    // a
    ..cubicTo(120, 90, 128, 72, 142, 63)
    ..cubicTo(130, 58, 117, 70, 119, 82)
    ..cubicTo(121, 94, 137, 90, 143, 66)
    ..cubicTo(141, 78, 141, 90, 152, 90)
    // m
    ..cubicTo(157, 88, 158, 72, 160, 62)
    ..cubicTo(160, 72, 159, 82, 159, 90)
    ..cubicTo(160, 72, 166, 61, 172, 62)
    ..cubicTo(179, 63, 178, 78, 178, 90)
    ..cubicTo(179, 72, 185, 61, 191, 62)
    ..cubicTo(198, 63, 197, 78, 199, 88)
    // a
    ..cubicTo(203, 92, 212, 86, 216, 76)
    ..cubicTo(221, 66, 228, 62, 236, 63)
    ..cubicTo(224, 58, 211, 70, 213, 82)
    ..cubicTo(215, 94, 231, 90, 237, 66)
    ..cubicTo(235, 78, 235, 90, 246, 90)
    // tail
    ..cubicTo(260, 90, 272, 76, 276, 60)
    ..cubicTo(278, 50, 268, 48, 266, 56);

  /// The under-swash: a long figure-of-eight beneath "ulam".
  static Path swash() => Path()
    ..moveTo(46, 106)
    ..cubicTo(80, 96, 112, 120, 130, 108)
    ..cubicTo(148, 96, 132, 92, 124, 104)
    ..cubicTo(116, 116, 170, 118, 214, 102);
}

/// Draws the script with a broad-nib pen: the path is stroked several
/// times along a slanted nib, so downstrokes come out thick and upstrokes
/// thin. [letters] and [swash] (0–1) reveal it by length; [sheen] (0–1)
/// sweeps a light across it.
class LulamaScriptPainter extends CustomPainter {
  LulamaScriptPainter({required this.color, this.letters = 1, this.swash = 1, this.sheen = 0, this.swashColor});
  final Color color;
  final Color? swashColor;
  final double letters;
  final double swash;
  final double sheen;

  static final _letters = LulamaScriptGeometry.letters();
  static final _swash = LulamaScriptGeometry.swash();

  /// The nib: 7 units wide at −35°, hairlines 1.8 units.
  static const _nib = 7.0;
  static const _nibAngle = -35 * math.pi / 180;
  static const _hair = 1.8;

  @override
  void paint(Canvas canvas, Size size) {
    const g = LulamaScriptGeometry.size;
    final k = math.min(size.width / g.width, size.height / g.height);
    canvas.save();
    canvas.translate((size.width - g.width * k) / 2, (size.height - g.height * k) / 2);
    canvas.scale(k);
    final bounds = Offset.zero & g;
    canvas.saveLayer(bounds.inflate(8), Paint());
    if (letters > 0) _nibStroke(canvas, revealPath(_letters, letters), color, _nib);
    if (swash > 0) _nibStroke(canvas, revealPath(_swash, swash), swashColor ?? color, _nib * 0.6);
    if (sheen > 0 && sheen < 1) {
      final x = -80 + (g.width + 160) * sheen;
      canvas.drawRect(
        bounds.inflate(8),
        Paint()
          ..blendMode = BlendMode.srcATop
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.white.withValues(alpha: 0), Colors.white.withValues(alpha: 0.85), Colors.white.withValues(alpha: 0)],
          ).createShader(Rect.fromLTWH(x - 40, 0, 80, g.height)),
      );
    }
    canvas.restore();
    canvas.restore();
  }

  static void _nibStroke(Canvas canvas, Path path, Color color, double nib) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _hair
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    const steps = 9;
    final dx = math.cos(_nibAngle) * nib, dy = math.sin(_nibAngle) * nib;
    for (var i = 0; i < steps; i++) {
      final f = i / (steps - 1) - 0.5;
      canvas.save();
      canvas.translate(dx * f, dy * f);
      canvas.drawPath(path, p);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(LulamaScriptPainter old) =>
      old.color != color || old.swashColor != swashColor || old.letters != letters || old.swash != swash || old.sheen != sheen;
}

/// The hand-written name, finished. Width follows the [height].
class LulamaScript extends StatelessWidget {
  const LulamaScript({super.key, this.height = 40, this.color = Colors.white, this.swashColor, this.showSwash = true});
  final double height;
  final Color color;
  final Color? swashColor;
  final bool showSwash;

  static double widthFor(double height) => height * LulamaScriptGeometry.size.width / LulamaScriptGeometry.size.height;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size(widthFor(height), height),
        painter: LulamaScriptPainter(color: color, swashColor: swashColor, swash: showSwash ? 1 : 0),
      );
}

// ── Header wordmark ───────────────────────────────────────────────────────

/// The living Echo Mark and the name. With LULAMA's own name the name is
/// hand-written; a custom name (R4) is set in type.
class Wordmark extends ConsumerWidget {
  const Wordmark({super.key, this.size = 15, this.logoHeight = 22, this.showLogo = true});
  final double size;
  final double logoHeight;
  final bool showLogo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ref.watch(appNameProvider);
    final a = Aura.of(context);
    final own = name.trim().toLowerCase() == 'lulama';
    return Semantics(
      label: name,
      header: true,
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showLogo) ...[LivingEchoMark(height: logoHeight * 1.3, color: a.text, accent: a.accent), SizedBox(width: size * 0.5)],
            // Long names (up to 15 letters) shrink to fit instead of being cut off.
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: own
                    ? LulamaScript(height: logoHeight * 1.5, color: a.text, swashColor: a.warm ?? a.accent, showSwash: false)
                    : Text(name.toUpperCase(), maxLines: 1, softWrap: false, style: T.wordmark(size)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
