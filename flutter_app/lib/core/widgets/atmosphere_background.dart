import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../audio/player_controller.dart';
import '../../data/models/track.dart';
import '../atmosphere/aura_controller.dart';
import '../theme/aura.dart';
import 'ambient_backdrop.dart';
import '../../data/repositories/settings_repository.dart';
import '../atmosphere/atmosphere_controller.dart';
import '../theme/tokens.dart';
import 'artwork.dart';
import 'reduce_effects.dart';

/// The Midnight Cobalt background (5.3): blurred artwork, a glow at the top
/// fading to the tone by ~55 % of the height. The art is decoded tiny (48 px)
/// so the blur is cheap, and the whole thing sits behind a RepaintBoundary.
class AtmosphereBackground extends ConsumerWidget {
  /// Strength of the far light relative to the main one (kept low: text sits on it).
  static const farLight = 0.25;

  const AtmosphereBackground({
    super.key,
    required this.child,
    this.track,
    this.glow,
    this.imagePath,
    this.imageOpacity = 0.55,
    this.fadeStop = 0.55,
    this.useArtwork = true,
    this.glowOpacity = 0.58,
    this.light = Alignment.topLeft,
  });

  final Widget child;

  /// Song whose art fills the background. Null = current song / person art.
  final Track? track;
  final Color? glow;

  /// Explicit image (e.g. the Identity Studio header image).
  final String? imagePath;
  final double imageOpacity;
  final double fadeStop;
  final bool useArtwork;
  final double glowOpacity;

  /// Where the main light comes from. Screens use different corners, so the
  /// app has depth and variety instead of the same wash on every page; the
  /// second, softer light sits opposite.
  final Alignment light;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The ambient looks (the default): one continuous, colour-matched wash
    // of the artwork behind the whole page, or a clean white page with a
    // faint tint at the top on Crisp Light.
    if (ref.watch(auraPaletteProvider).ambient) {
      final a = Aura.of(context);
      final t = track ?? ref.watch(currentTrackProvider);
      return Stack(fit: StackFit.expand, children: [
        if (a.isDark && useArtwork)
          AmbientArtBackdrop(track: t, imagePath: imagePath, heroFraction: 0, scrim: false)
        else
          ColoredBox(color: a.background),
        if (!a.isDark)
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0, 0.35],
                colors: [a.tint.withValues(alpha: 0.55), a.tint.withValues(alpha: 0)],
              ),
            ),
          ),
        Material(type: MaterialType.transparency, child: child),
      ]);
    }
    final tone = ref.watch(skinProvider.select((s) => s.tone));
    final glow2 = ref.watch(skinProvider.select((s) => s.glow2));
    final glowColor = glow ?? ref.watch(atmosphereGlowProvider);
    String? path = imagePath;
    if (path == null && track != null) path = ref.watch(artPathProvider(track!)).value;

    return ColoredBox(
      color: tone,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // The blurred artwork layer is skipped under "Reduce effects".
          if (useArtwork && !ReduceEffects.of(context))
            RepaintBoundary(
              child: AnimatedSwitcher(
                duration: LulamaTokens.atmosphere,
                child: Opacity(
                  key: ValueKey(path),
                  opacity: imageOpacity,
                  child: ImageFiltered(
                    imageFilter: ImageFilter.blur(sigmaX: 24, sigmaY: 24, tileMode: TileMode.decal),
                    child: ColorFiltered(
                      colorFilter: const ColorFilter.matrix(_desaturate50),
                      child: Image(
                        image: artProvider(path, cacheSize: 48),
                        fit: BoxFit.cover,
                        filterQuality: FilterQuality.low,
                        gaplessPlayback: true,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          // Main light: a soft bloom from [light], in the song's / skin's glow.
          TweenAnimationBuilder<Color?>(
            tween: ColorTween(end: glowColor),
            duration: LulamaTokens.atmosphere,
            curve: Curves.easeInOut,
            builder: (_, c, _) {
              final g = (c ?? glowColor)!;
              return Stack(fit: StackFit.expand, children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: light,
                      radius: 1.25,
                      colors: [g.withValues(alpha: glowOpacity), g.withValues(alpha: glowOpacity * 0.35), g.withValues(alpha: 0)],
                      stops: const [0, 0.45, 1],
                    ),
                  ),
                ),
                // Far light: a faint second colour from the opposite side.
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment(-light.x * 0.9, light.y < 0 ? 0.25 : -0.6),
                      radius: 0.9,
                      colors: [glow2.withValues(alpha: glowOpacity * farLight), glow2.withValues(alpha: 0)],
                    ),
                  ),
                ),
                // Settles into the page colour, so lists below stay calm.
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [0, fadeStop, 1],
                      colors: [tone.withValues(alpha: 0), tone.withValues(alpha: 0.75), tone],
                    ),
                  ),
                ),
              ]);
            },
          ),
          // Own Material, so list rows and buttons show their tap ripple
          // above the background colours.
          Material(type: MaterialType.transparency, child: child),
        ],
      ),
    );
  }
}

/// Saturation 0.5 colour matrix.
const _desaturate50 = <double>[
  0.6063, 0.3576, 0.0361, 0, 0, //
  0.1063, 0.8576, 0.0361, 0, 0,
  0.1063, 0.3576, 0.5361, 0, 0,
  0, 0, 0, 1, 0,
];

/// A soft circular glow (used behind discs and dials).
class GlowOrb extends StatelessWidget {
  const GlowOrb({super.key, required this.color, required this.size, this.opacity = 0.55});
  final Color color;
  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: TweenAnimationBuilder<Color?>(
          tween: ColorTween(end: color),
          duration: LulamaTokens.atmosphere,
          builder: (_, c, _) => Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(colors: [
                (c ?? color).withValues(alpha: opacity),
                (c ?? color).withValues(alpha: 0),
              ]),
            ),
          ),
        ),
      );
}
