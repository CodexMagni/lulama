import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../audio/player_controller.dart';
import '../../data/models/track.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/repositories/settings_repository.dart';
import 'palette_extractor.dart';

/// Resolved cover path for a track (null = use the person artwork).
final artPathProvider = FutureProvider.family<String?, Track>((ref, t) => ref.read(artCacheProvider).pathFor(t));

final _memory = <int, ArtPalette>{};

/// Palette for a track's album: memory → database → extract (isolate).
final paletteProvider = FutureProvider.family<ArtPalette, Track>((ref, t) async {
  final hit = _memory[t.albumId];
  if (hit != null) return hit;
  final path = await ref.read(artCacheProvider).pathFor(t);
  // Songs without a cover use the LULAMA default artwork: one shared
  // palette, never stored per album (so a new default artwork takes effect).
  if (path == null) return _memory[t.albumId] = await _defaultPalette();
  final db = ref.read(dbProvider);
  final cached = await db.palette(t.albumId);
  if (cached != null) return _memory[t.albumId] = ArtPalette.decode(cached);
  final ArtPalette palette;
  try {
    palette = await extractPalette(filePath: path);
  } catch (_) {
    return ArtPalette.fallback;
  }
  await db.savePalette(t.albumId, palette.encode());
  return _memory[t.albumId] = palette;
});

Future<ArtPalette>? _defaultPaletteFuture;
Future<ArtPalette> _defaultPalette() => _defaultPaletteFuture ??= extractPalette(filePath: null).catchError((Object _) => ArtPalette.fallback);

/// Synchronous peek used to avoid a colour flash when scrolling.
ArtPalette? peekPalette(Track t) => _memory[t.albumId];

/// The glow colour for a track given the skin and settings (section 8).
Color glowFor(ArtPalette? p, AppSettings s) {
  final skinGlow = s.skin.glow;
  if (!s.colourFromArtwork || p == null || !p.chromatic) return skinGlow;
  return Color.lerp(skinGlow, p.vibrant, s.skin.atmosphereIntensity)!;
}

/// App-wide glow, following the song that is playing.
/// Only these settings affect the glow, so playback-time settings writes
/// (volume, etc.) don't recompute it or rebuild every background.
final _glowSettingsProvider = Provider<AppSettings>((ref) {
  final (skin, fromArt, tint) =
      ref.watch(settingsProvider.select((s) => (s.skin, s.colourFromArtwork, s.tintWholeApp)));
  return AppSettings(skin: skin, colourFromArtwork: fromArt, tintWholeApp: tint);
});

final atmosphereGlowProvider = Provider<Color>((ref) {
  final s = ref.watch(_glowSettingsProvider);
  final t = ref.watch(currentTrackProvider);
  if (t == null || !s.tintWholeApp) return s.skin.glow;
  return glowFor(ref.watch(paletteProvider(t)).value, s);
});

/// Glow for the Now Playing family of screens (always follows the song).
final playerGlowProvider = Provider<Color>((ref) {
  final s = ref.watch(_glowSettingsProvider);
  final t = ref.watch(currentTrackProvider);
  if (t == null) return s.skin.glow;
  return glowFor(ref.watch(paletteProvider(t)).value, s);
});
