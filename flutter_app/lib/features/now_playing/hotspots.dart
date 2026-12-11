import 'dart:math' as math;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/aura.dart';
import '../../core/theme/icons.dart';
import '../../core/widgets/pressable.dart';

/// A feature you can open straight from the Now Playing stage.
class Hotspot {
  const Hotspot(this.icon, this.label, this.route);
  final IconData icon;
  final String label;
  final String route;
}

/// The four on the orb, clockwise from the top left.
const nowPlayingHotspots = [
  Hotspot(LI.eq, 'Equaliser', '/sound'),
  Hotspot(LI.moon, 'Sleep timer', '/sleep'),
  Hotspot(LI.lock, 'Lock Mode', '/lock'),
  Hotspot(LI.lyrics, 'Lyrics', '/lyrics'),
];

/// Small round glass buttons floating around [child] (the orb), like lights
/// pinned around a room. Each opens a feature. They sit outside the orb so
/// they never cover the artwork, and stay inside the screen on small phones.
class HotspotRing extends StatelessWidget {
  const HotspotRing({super.key, required this.diameter, required this.child, this.spots = nowPlayingHotspots, this.onOpen});

  final double diameter;
  final Widget child;
  final List<Hotspot> spots;

  /// Defaults to opening the route.
  final ValueChanged<String>? onOpen;

  /// Visible size; the touch target is [AuraIcon.target].
  static const node = 40.0;

  /// Below this orb size (short phones, landscape) there's no room around
  /// it: the buttons hide and the orb stands alone. The same features stay
  /// a long-press away, and Lyrics is in the row below.
  static const minDiameter = 150.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth;
        if (diameter < minDiameter || w < diameter + 2 * AuraIcon.target) return child;
        final h = diameter;
        final r = diameter / 2 + AuraIcon.target * 0.45;
        const angles = [-140.0, -40.0, 40.0, 140.0];
        const t = AuraIcon.target;
        return SizedBox(
          width: w,
          height: h,
          child: Stack(clipBehavior: Clip.none, children: [
            Center(child: child),
            for (var i = 0; i < spots.length && i < angles.length; i++)
              () {
                final a = angles[i] * math.pi / 180;
                final x = (w / 2 + r * math.cos(a) - t / 2).clamp(0.0, math.max(0.0, w - t)).toDouble();
                final y = (h / 2 + r * math.sin(a) - t / 2).clamp(-t / 4, h - t * 0.75).toDouble();
                return Positioned(
                  left: x,
                  top: y,
                  child: HotspotNode(
                    spot: spots[i],
                    onTap: () => onOpen != null ? onOpen!(spots[i].route) : context.push(spots[i].route),
                  ),
                );
              }(),
          ]),
        );
      });
}

/// One floating button: frosted glass, a cream rim lit from the top and a
/// faint peach glow.
class HotspotNode extends StatelessWidget {
  const HotspotNode({super.key, required this.spot, required this.onTap});
  final Hotspot spot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final a = Aura.of(context);
    return Pressable(
      onTap: onTap,
      semanticLabel: spot.label,
      child: SizedBox.square(
        dimension: AuraIcon.target,
        child: Center(
          child: Container(
            width: HotspotRing.node,
            height: HotspotRing.node,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [a.primary.withValues(alpha: 0.22), a.primary.withValues(alpha: 0.08)],
              ),
              border: Border.all(color: a.primary.withValues(alpha: 0.3)),
              boxShadow: [BoxShadow(color: (a.warm ?? a.accent).withValues(alpha: 0.28), blurRadius: 16)],
            ),
            child: Icon(spot.icon, size: AuraIcon.small - 2, color: a.primary),
          ),
        ),
      ),
    );
  }
}
