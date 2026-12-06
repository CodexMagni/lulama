import 'package:material_ui/material_ui.dart';

import '../../core/theme/aura.dart';
import '../../core/theme/motion.dart';
import '../../core/widgets/artwork.dart';
import '../../core/widgets/spinning.dart';
import '../../data/models/track.dart';

/// An album as a record in its sleeve: the vinyl slides out when the page
/// opens and spins (33⅓ rpm) while this album is playing. Follows Motion
/// Studio: with artwork motion off or reduced, the record is out but still.
class VinylSleeve extends StatefulWidget {
  const VinylSleeve({super.key, required this.cover, required this.spinning, this.size = 220});

  /// A track from the album, for its artwork.
  final Track cover;

  /// True while a song from this album is playing.
  final bool spinning;

  /// Sleeve edge length; the whole widget is about 1.45 × this wide.
  final double size;

  @override
  State<VinylSleeve> createState() => _VinylSleeveState();
}

class _VinylSleeveState extends State<VinylSleeve> with SingleTickerProviderStateMixin {
  late final AnimationController _slide = AnimationController(vsync: this, duration: Motion.expressive * 2.1);

  @override
  void initState() {
    super.initState();
    if (!Motion.artwork) {
      _slide.value = 1;
    } else {
      Future.delayed(const Duration(milliseconds: 150), () {
        if (mounted) _slide.animateTo(1, curve: Curves.easeOutCubic);
      });
    }
  }

  @override
  void dispose() {
    _slide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final disc = s * 0.94;
    // Built once; only the slide offset and the rotation change per frame.
    final record = Spinning(spinning: widget.spinning, child: _Record(cover: widget.cover, size: disc));
    final sleeve = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AuraRadius.small),
        boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 24, offset: Offset(6, 10))],
      ),
      child: Artwork(track: widget.cover, size: s, radius: 10, cacheSize: (s * 2.5).round()),
    );
    return SizedBox(
      width: s * 1.45,
      height: s,
      child: Stack(clipBehavior: Clip.none, children: [
        // The record starts hidden behind the sleeve and slides right.
        AnimatedBuilder(
          animation: _slide,
          child: record,
          builder: (_, child) => Positioned(
            left: (s - disc) / 2 + _slide.value * s * 0.42,
            top: (s - disc) / 2,
            child: child!,
          ),
        ),
        // Sleeve on top, with a soft shadow where the record tucks in.
        Positioned(left: 0, top: 0, child: sleeve),
      ]),
    );
  }
}

class _Record extends StatelessWidget {
  const _Record({required this.cover, required this.size});
  final Track cover;
  final double size;

  @override
  Widget build(BuildContext context) {
    final label = size * 0.36;
    return SizedBox.square(
      dimension: size,
      child: Stack(alignment: Alignment.center, children: [
        RepaintBoundary(child: CustomPaint(size: Size.square(size), painter: const _GroovePainter())),
        Artwork(track: cover, size: label, circle: true, cacheSize: (label * 2.5).round()),
        // Spindle hole.
        Container(
          width: size * 0.035,
          height: size * 0.035,
          decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF0B0C10)),
        ),
      ]),
    );
  }
}

/// Black vinyl with fine grooves and two light sheens.
class _GroovePainter extends CustomPainter {
  const _GroovePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFF0E0F13));
    final groove = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6;
    for (var rr = r * 0.40; rr < r * 0.97; rr += r * 0.018) {
      groove.color = Color.fromRGBO(255, 255, 255, rr % 3 < 1.5 ? 0.05 : 0.025);
      canvas.drawCircle(c, rr, groove);
    }
    // Light catching the grooves (rotates with the record, like the real thing).
    final sheen = Paint()
      ..shader = SweepGradient(
        colors: const [
          Color(0x00FFFFFF),
          Color(0x22FFFFFF),
          Color(0x00FFFFFF),
          Color(0x00FFFFFF),
          Color(0x18FFFFFF),
          Color(0x00FFFFFF),
        ],
        stops: const [0.05, 0.12, 0.2, 0.55, 0.62, 0.7],
      ).createShader(Rect.fromCircle(center: c, radius: r));
    canvas.drawCircle(c, r * 0.97, sheen);
    canvas.drawCircle(
      c,
      r - 0.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0x33FFFFFF),
    );
  }

  @override
  bool shouldRepaint(_GroovePainter old) => false;
}
