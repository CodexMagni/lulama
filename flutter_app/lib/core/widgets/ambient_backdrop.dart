import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/track.dart';
import '../atmosphere/atmosphere_controller.dart';
import '../atmosphere/palette_extractor.dart';
import '../theme/aura.dart';
import '../theme/motion.dart';
import 'artwork.dart';
import 'reduce_effects.dart';

/// The ambient wash for a cover: its main colour, calmed (low saturation,
/// deep) so white type always reads on it — the sage / olive haze under
/// the reference players. Neutral charcoal for greyscale art.
Color ambientWashFor(ArtPalette? p) {
  if (p == null || !p.chromatic) return const Color(0xFF2A2A30);
  final h = HSLColor.fromColor(p.dominant);
  return h.withSaturation(h.saturation.clamp(0.0, 0.34)).withLightness(0.24).toColor();
}

/// The wash colour for [track] (live once its palette is known).
final ambientWashProvider = Provider.family<Color, Track?>((ref, t) {
  if (t == null) return ambientWashFor(null);
  return ambientWashFor(ref.watch(paletteProvider(t)).value ?? peekPalette(t));
});

/// Full-bleed artwork that melts into a softly blurred, colour-matched
/// canvas filling the rest of the screen (Ambient Glass), or into the pure
/// white page (Crisp Light, when [light]).
///
/// GPU-safe: the "blur" is a tiny decode (16 px) stretched up, inside a
/// RepaintBoundary — no ImageFiltered(decal) inside a clip, which blanked
/// the screen on a MediaTek / Impeller-Vulkan phone. The sharp art fades
/// out with a gradient mask. Reduce effects drops the haze layer.
class AmbientArtBackdrop extends ConsumerWidget {
  const AmbientArtBackdrop({
    super.key,
    required this.track,
    this.heroFraction = 0.6,
    this.light = false,
    this.imagePath,
    this.child,
    this.scrim = true,
  });

  final Track? track;

  /// How much of the height shows the sharp artwork before it melts away.
  final double heroFraction;

  /// Fade into the white page instead of the ambient wash.
  final bool light;

  /// An explicit picture (e.g. an artist photo) instead of the track's art.
  final String? imagePath;
  final Widget? child;

  /// A faint dark vignette at the top so status-bar icons and round glass
  /// buttons stay legible on bright covers.
  final bool scrim;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wash = light ? Aura.of(context).background : ref.watch(ambientWashProvider(track));
    final reduce = ReduceEffects.of(context);
    String? path = imagePath;
    final t = track;
    if (path == null && t != null) path = ref.watch(artPathProvider(t)).value;
    final key = ValueKey(path ?? t?.albumId);
    return LayoutBuilder(builder: (context, c) {
      final h = c.maxHeight.isFinite ? c.maxHeight : MediaQuery.sizeOf(context).height;
      final heroH = h * heroFraction;
      return Stack(fit: StackFit.expand, children: [
        TweenAnimationBuilder<Color?>(
          tween: ColorTween(end: wash),
          duration: AuraMotion.of(context, AuraMotion.colour),
          builder: (_, col, _) => ColoredBox(color: col ?? wash),
        ),
        // Colour-matched haze: the cover decoded at 16 px and stretched.
        if (!light && !reduce)
          RepaintBoundary(
            child: AnimatedSwitcher(
              duration: Motion.artwork ? AuraMotion.colour : Duration.zero,
              layoutBuilder: (cur, prev) => Stack(fit: StackFit.expand, children: [...prev, ?cur]),
              child: Opacity(
                key: key,
                opacity: 0.5,
                child: Image(
                  image: artProvider(path, cacheSize: 16),
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.medium,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => const SizedBox(),
                ),
              ),
            ),
          ),
        if (!light)
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [wash.withValues(alpha: 0.55), wash.withValues(alpha: 0.82)],
              ),
            ),
          ),
        // The sharp artwork, melting into the canvas below it.
        if (heroH > 0)
          Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: heroH,
          child: IgnorePointer(
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (r) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0, 0.55, 0.82, 1],
                colors: [Colors.white, Colors.white, Color(0x66FFFFFF), Color(0x00FFFFFF)],
              ).createShader(r),
              child: AnimatedSwitcher(
                duration: Motion.artwork ? Motion.expressive : Duration.zero,
                layoutBuilder: (cur, prev) => Stack(fit: StackFit.expand, children: [...prev, ?cur]),
                child: KeyedSubtree(
                  key: key,
                  child: imagePath != null
                      ? Image(image: artProvider(imagePath, cacheSize: 1200), fit: BoxFit.cover, gaplessPlayback: true)
                      : Artwork(track: t, radius: 0, cacheSize: 1200),
                ),
              ),
            ),
          ),
        ),
        if (scrim)
          const Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 140,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x38000000), Color(0x00000000)],
                  ),
                ),
              ),
            ),
          ),
        ?child,
      ]);
    });
  }
}
