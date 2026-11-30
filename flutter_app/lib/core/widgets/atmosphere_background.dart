import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/track.dart';
import '../../data/repositories/settings_repository.dart';
import '../atmosphere/atmosphere_controller.dart';
import '../theme/tokens.dart';
import 'artwork.dart';

/// The Midnight Cobalt background (5.3): blurred artwork, a glow at the top
/// fading to the tone by ~55 % of the height. The art is decoded tiny (48 px)
/// so the blur is cheap, and the whole thing sits behind a RepaintBoundary.
class AtmosphereBackground extends ConsumerWidget {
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tone = ref.watch(skinProvider.select((s) => s.tone));
    final glowColor = glow ?? ref.watch(atmosphereGlowProvider);
    String? path = imagePath;
    if (path == null && track != null) path = ref.watch(artPathProvider(track!)).value;

    return ColoredBox(
      color: tone,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (useArtwork)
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
          TweenAnimationBuilder<Color?>(
            tween: ColorTween(end: glowColor),
            duration: LulamaTokens.atmosphere,
            curve: Curves.easeInOut,
            builder: (_, c, _) => DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0, fadeStop, 1],
                  colors: [
                    (c ?? glowColor)!.withValues(alpha: glowOpacity),
                    tone.withValues(alpha: 0.92),
                    tone,
                  ],
                ),
              ),
            ),
          ),
          child,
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
