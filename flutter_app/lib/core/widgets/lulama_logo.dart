import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/settings_repository.dart';
import '../theme/tokens.dart';
import '../theme/typography.dart';

/// Waveform mark: 6 rounded bars (6/14/24/16/10/4 of 24), last bar lime (5.4).
class LulamaLogo extends StatelessWidget {
  const LulamaLogo({super.key, this.height = 24, this.color = Colors.white, this.accent});
  final double height;
  final Color color;
  final Color? accent;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size(height * 1.42, height),
        painter: _LogoPainter(color, accent ?? LulamaTokens.teal),
      );
}

/// The waveform mark, animated: [grow] (0→1) springs the bars up one after
/// another; [dance] (repeating 0→1) makes them bounce like a live meter.
class AnimatedLulamaLogo extends StatelessWidget {
  const AnimatedLulamaLogo({super.key, required this.grow, this.dance, this.height = 24, this.color = Colors.white, this.accent});
  final Animation<double> grow;
  final Animation<double>? dance;
  final double height;
  final Color color;
  final Color? accent;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: Listenable.merge([grow, ?dance]),
        builder: (_, _) => CustomPaint(
          size: Size(height * 1.42, height),
          painter: _LogoPainter(color, accent ?? LulamaTokens.teal, scales: [
            for (var i = 0; i < 6; i++) _barScale(i),
          ]),
        ),
      );

  double _barScale(int i) {
    // Stagger: each bar starts 8% after the previous and springs past full height.
    final start = i * 0.08;
    final t = ((grow.value - start) / (1 - 0.4)).clamp(0.0, 1.0);
    var s = Curves.elasticOut.transform(t);
    final d = dance?.value;
    if (d != null) {
      // Each bar on its own phase, ±28 % around its resting height.
      s *= 1 + 0.28 * math.sin(d * math.pi * 2 * 2 + i * 1.1);
    }
    return s;
  }
}

class _LogoPainter extends CustomPainter {
  _LogoPainter(this.color, this.accent, {this.scales});
  final Color color;
  final Color accent;
  final List<double>? scales;
  static const _bars = [6.0, 14.0, 24.0, 16.0, 10.0, 4.0];

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.height / 24;
    final w = 3.2 * unit;
    final gap = (size.width - w * 6) / 5;
    for (var i = 0; i < 6; i++) {
      final s = scales?[i] ?? 1;
      if (s <= 0) continue;
      // Never taller than the mark, never thinner than a dot.
      final h = math.max(w, math.min(size.height, _bars[i] * unit * s));
      final x = i * (w + gap);
      final r = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, (size.height - h) / 2, w, h),
        Radius.circular(w / 2),
      );
      canvas.drawRRect(r, Paint()..color = i == 5 ? accent : color);
    }
  }

  @override
  bool shouldRepaint(_LogoPainter old) => old.color != color || old.accent != accent || old.scales != scales;
}

/// Logo + spaced app name. Uses the custom name (R4) everywhere in-app.
class Wordmark extends ConsumerWidget {
  const Wordmark({super.key, this.size = 15, this.logoHeight = 22, this.showLogo = true});
  final double size;
  final double logoHeight;
  final bool showLogo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ref.watch(appNameProvider);
    final accent = ref.watch(skinProvider).accent;
    return Semantics(
      label: name,
      header: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showLogo) ...[LulamaLogo(height: logoHeight, accent: accent), SizedBox(width: size)],
          // Long names (up to 15 letters) shrink to fit instead of being cut off.
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(name.toUpperCase(), maxLines: 1, softWrap: false, style: T.wordmark(size)),
            ),
          ),
        ],
      ),
    );
  }
}
