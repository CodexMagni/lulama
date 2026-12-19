import 'package:material_ui/material_ui.dart' show Color;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../audio/player_controller.dart';
import '../../data/repositories/settings_repository.dart';
import '../logic/validators.dart';
import '../theme/aura.dart';
import 'atmosphere_controller.dart';
import 'palette_extractor.dart';

/// The chosen fixed look.
final auraPaletteProvider = Provider<AuraPalette>((ref) => AuraPalette.byName(ref.watch(settingsProvider.select((s) => s.palette))));

/// Light or dark base: light for Crisp Light, dark for every other look.
final auraBaseProvider = Provider<AuraBase>((ref) => ref.watch(auraPaletteProvider).base);

/// Aura colours for a cover: its most vivid colour as the seed, or LULAMA's
/// own colour for greyscale art and no art.
AuraColors auraFor(ArtPalette? p, AuraBase base) =>
    AuraColors.resolve(base: base, artwork: p != null && p.chromatic ? p.vibrant : null);

/// The whole app's colours: the chosen palette (Monochrome unless changed)
/// with the user's own HEX accent if set, or (with "Colour from artwork" on)
/// following the song that is playing.
final auraColorsProvider = Provider<AuraColors>((ref) {
  final p = ref.watch(auraPaletteProvider);
  final own = parseHex(ref.watch(settingsProvider.select((s) => s.accentHex)));
  final fromArt = ref.watch(settingsProvider.select((s) => s.colourFromArtwork));
  if (p.ambient) {
    // Ambient looks keep their own type and buttons; the artwork only tints
    // the canvas (the colour-matched wash).
    Color? seed;
    if (fromArt) {
      final t = ref.watch(currentTrackProvider);
      if (t != null) {
        final art = ref.watch(paletteProvider(t)).value ?? peekPalette(t);
        if (art != null && art.chromatic) seed = art.dominant;
      }
    }
    final c = p == AuraPalette.crispLight ? AuraColors.crispLight(seed: seed) : AuraColors.ambientGlass(seed: seed);
    return own == null ? c : c.withAccent(own);
  }
  if (!fromArt) {
    final c = AuraColors.palette(p);
    return own == null ? c : c.withAccent(own);
  }
  final base = ref.watch(auraBaseProvider);
  final t = ref.watch(currentTrackProvider);
  if (t == null) return AuraColors.resolve(base: base);
  final palette = ref.watch(paletteProvider(t)).value ?? peekPalette(t);
  return auraFor(palette, base);
});
