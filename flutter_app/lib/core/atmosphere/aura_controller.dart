import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../audio/player_controller.dart';
import '../../data/repositories/settings_repository.dart';
import '../logic/validators.dart';
import '../theme/aura.dart';
import 'atmosphere_controller.dart';
import 'palette_extractor.dart';

/// Light or dark base. Dark until every screen reads its colours from Aura.
final auraBaseProvider = Provider<AuraBase>((ref) => AuraBase.dark);

/// Aura colours for a cover: its most vivid colour as the seed, or LULAMA's
/// own colour for greyscale art and no art.
AuraColors auraFor(ArtPalette? p, AuraBase base) =>
    AuraColors.resolve(base: base, artwork: p != null && p.chromatic ? p.vibrant : null);

/// The whole app's colours: the chosen palette (Monochrome unless changed)
/// with the user's own HEX accent if set, or (with "Colour from artwork" on)
/// following the song that is playing.
final auraColorsProvider = Provider<AuraColors>((ref) {
  if (!ref.watch(settingsProvider.select((s) => s.colourFromArtwork))) {
    final c = AuraColors.palette(AuraPalette.byName(ref.watch(settingsProvider.select((s) => s.palette))));
    final own = parseHex(ref.watch(settingsProvider.select((s) => s.accentHex)));
    return own == null ? c : c.withAccent(own);
  }
  final base = ref.watch(auraBaseProvider);
  final t = ref.watch(currentTrackProvider);
  if (t == null) return AuraColors.resolve(base: base);
  final palette = ref.watch(paletteProvider(t)).value ?? peekPalette(t);
  return auraFor(palette, base);
});
