import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/track.dart';
import '../../data/repositories/library_repository.dart';
import '../theme/aura.dart';
import 'aura_controller.dart';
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

/// The glow colour for any cover (album and artist pages use the cover
/// they show; the rest of the app follows the playing song).
/// The glow for one cover: its own colour, or [fallback] (the current
/// palette's glow) for black-and-white art and songs without art, so a
/// Monochrome app never shows LULAMA's old purple.
Color glowFor(ArtPalette? p, {required Color fallback}) =>
    p != null && p.chromatic ? auraFor(p, AuraBase.dark).tint : fallback;

/// App-wide glow, following the song that is playing.
final atmosphereGlowProvider = Provider<Color>((ref) => ref.watch(auraColorsProvider).tint);

/// Glow for the Now Playing family of screens (always follows the song).
final playerGlowProvider = Provider<Color>((ref) => ref.watch(auraColorsProvider).tint);
