import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/aura.dart';
import '../../data/repositories/settings_repository.dart';
import '../theme/motion.dart';
import '../theme/tokens.dart';
import '../theme/typography.dart';

// LULAMA's editorial pieces (Orchid Editorial direction): two-tone
// headlines and a radiant orb. Colours always come from the current skin.

/// Two-tone headline: a bright first line and a quieter second line, as in
/// "Find what / inspires you". Read by screen readers as one heading.
/// A tab's title: one clean, bold, tightly tracked heading ("Library"),
/// with an optional quiet line under it. The default look's headers.
class TabTitle extends StatelessWidget {
  const TabTitle(this.title, {super.key, this.subtitle});
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final a = Aura.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Semantics(
        header: true,
        child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.hero(color: a.text)),
      ),
      if (subtitle != null)
        Text(subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(13, color: a.text2)),
    ]);
  }
}

class DuoTitle extends StatelessWidget {
  const DuoTitle(this.first, this.second, {super.key, this.size = 34, this.oneLine = false});
  final String first;
  final String second;
  final double size;

  /// Both parts on one line ("Your library · 1,679 songs" style).
  final bool oneLine;

  @override
  Widget build(BuildContext context) => Semantics(
        header: true,
        label: '$first $second',
        child: ExcludeSemantics(
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: first, style: T.display(size, weight: FontWeight.w700, height: 1.02)),
              TextSpan(text: oneLine ? ' ' : '\n'),
              TextSpan(
                text: second,
                style: T.display(size, weight: FontWeight.w300, height: 1.02, color: Aura.of(context).text.withValues(alpha: 0.62)),
              ),
            ]),
            maxLines: oneLine ? 1 : 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );
}

/// A glowing sphere lit from the top-left, in the skin's glow colours.
/// [energy] 0–1 makes it swell and brighten (listening, playing).
class RadiantOrb extends ConsumerWidget {
  const RadiantOrb({super.key, required this.size, this.energy = 0, this.child});
  final double size;
  final double energy;
  final Widget? child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final skin = ref.watch(skinProvider);
    final e = energy.clamp(0.0, 1.0);
    final core = Color.lerp(skin.glow2, Colors.white, 0.18 + 0.12 * e)!;
    return SizedBox.square(
      dimension: size * 1.5,
      child: Stack(alignment: Alignment.center, children: [
        // Halo
        Container(
          width: size * (1.32 + 0.14 * e),
          height: size * (1.32 + 0.14 * e),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [
              skin.glow2.withValues(alpha: 0.45 + 0.25 * e),
              skin.glow.withValues(alpha: 0.18),
              skin.glow.withValues(alpha: 0),
            ], stops: const [0.45, 0.72, 1]),
          ),
        ),
        // Sphere
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              center: const Alignment(-0.35, -0.4),
              radius: 1.0,
              colors: [core, skin.glow2, skin.glow, Color.lerp(skin.glow, skin.tone, 0.55)!],
              stops: const [0, 0.32, 0.7, 1],
            ),
            boxShadow: [BoxShadow(color: skin.glow2.withValues(alpha: 0.35 + 0.2 * e), blurRadius: size * 0.35)],
          ),
        ),
        ?child,
      ]),
    );
  }
}

/// [RadiantOrb] that breathes slowly while [active] (listening, playing).
/// Still when motion is reduced.
class BreathingOrb extends StatefulWidget {
  const BreathingOrb({super.key, required this.size, required this.active, this.child});
  final double size;
  final bool active;
  final Widget? child;

  @override
  State<BreathingOrb> createState() => _BreathingOrbState();
}

class _BreathingOrbState extends State<BreathingOrb> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(BreathingOrb old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (widget.active && !Motion.reduced) {
      if (!_c.isAnimating) _c.repeat(reverse: true);
    } else if (_c.isAnimating || _c.value > 0) {
      _c.animateTo(0, duration: AuraMotion.slow, curve: AuraMotion.standard);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, child) {
          final e = widget.active ? 0.35 + 0.65 * Curves.easeInOut.transform(_c.value) : 0.0;
          return Transform.scale(
            scale: 1 + 0.04 * math.sin(_c.value * math.pi),
            child: RadiantOrb(size: widget.size, energy: e, child: child),
          );
        },
        child: widget.child,
      );
}

/// Section heading in the editorial style: bold title, optional quiet count.
class EditorialHeading extends StatelessWidget {
  const EditorialHeading(this.title, {super.key, this.count});
  final String title;
  final String? count;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(LulamaTokens.pagePad, AuraSpace.lg, LulamaTokens.pagePad, AuraSpace.sm),
        child: Semantics(
          header: true,
          child: Text.rich(TextSpan(children: [
            TextSpan(text: title, style: T.display(20, weight: FontWeight.w700)),
            if (count != null) TextSpan(text: '  $count', style: T.body(13, color: Aura.of(context).text2)),
          ])),
        ),
      );
}
