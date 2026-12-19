import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/aura.dart';
import '../theme/icons.dart';
import '../theme/motion.dart';

/// The heart. Liking pops it with a spring, sends out a small burst of dots
/// and gives a firmer haptic; unliking is a light tap. With reduce motion
/// on, it simply changes.
class AuraLikeButton extends StatefulWidget {
  const AuraLikeButton({
    super.key,
    required this.liked,
    required this.onToggle,
    this.size = AuraIcon.large,
    this.color,
    this.what = '',
    this.star = false,
    this.likedColor,
  });

  final bool liked;
  final VoidCallback onToggle;
  final double size;

  /// Colour when not liked (liked uses the accent).
  final Color? color;

  /// What is being liked, for the spoken label ("Like Afraid").
  final String what;

  /// Draw a star instead of a heart (Now Playing and hero screens). Same
  /// "liked" state underneath, same spoken labels.
  final bool star;

  /// Colour when liked (default: the accent).
  final Color? likedColor;

  /// Length of the pop and burst.
  static const duration = AuraMotion.slow;

  @override
  State<AuraLikeButton> createState() => _AuraLikeButtonState();
}

/// Quick rise to 1.35, then a springy settle back to 1.
final _pop = TweenSequence<double>([
  TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.35).chain(CurveTween(curve: Curves.easeOutCubic)), weight: 30),
  TweenSequenceItem(tween: Tween(begin: 1.35, end: 1.0).chain(CurveTween(curve: Curves.elasticOut)), weight: 70),
]);

class _AuraLikeButtonState extends State<AuraLikeButton> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: AuraLikeButton.duration);

  @override
  void didUpdateWidget(AuraLikeButton old) {
    super.didUpdateWidget(old);
    // Animate on the change itself, so a like from elsewhere (notification,
    // voice, lock screen) pops too.
    if (!old.liked && widget.liked && !AuraMotion.reduced(context)) _c.forward(from: 0);
    if (old.liked && !widget.liked) _c.value = 0;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _tap() {
    widget.liked ? Motion.tap() : Motion.thud();
    widget.onToggle();
  }

  @override
  Widget build(BuildContext context) {
    final a = Aura.of(context);
    final colour = widget.liked ? (widget.likedColor ?? a.accent) : (widget.color ?? a.text);
    final label = '${widget.liked ? 'Unlike' : 'Like'}${widget.what.isEmpty ? '' : ' ${widget.what}'}';
    return Semantics(
      button: true,
      toggled: widget.liked,
      label: label,
      excludeSemantics: true,
      onTap: _tap,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: InkResponse(
          onTap: _tap,
          radius: AuraIcon.target / 2,
          child: SizedBox.square(
            dimension: math.max(AuraIcon.target, widget.size * 2),
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, _) {
                final t = _c.value;
                final pop = t == 0 ? 1.0 : _pop.transform(t);
                return CustomPaint(
                  painter: t == 0 ? null : _Burst(t, widget.likedColor ?? a.accent),
                  child: Center(
                    child: Transform.scale(
                      scale: pop,
                      child: Icon(
                        widget.star ? (widget.liked ? LI.starFill : LI.star) : (widget.liked ? LI.heartFill : LI.heart),
                        size: widget.size,
                        color: colour,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Six dots flying out and fading.
class _Burst extends CustomPainter {
  _Burst(this.t, this.color);
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final out = Curves.easeOutCubic.transform(t);
    final r = size.shortestSide * (0.22 + 0.28 * out);
    final p = Paint()..color = color.withValues(alpha: (1 - t).clamp(0.0, 1.0));
    for (var i = 0; i < 6; i++) {
      final ang = -math.pi / 2 + i * math.pi / 3;
      canvas.drawCircle(c + Offset(math.cos(ang), math.sin(ang)) * r, 2.5 * (1 - t * 0.6), p);
    }
  }

  @override
  bool shouldRepaint(_Burst o) => o.t != t || o.color != color;
}
