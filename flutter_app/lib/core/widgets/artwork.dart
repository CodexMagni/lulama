import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/track.dart';
import '../../data/repositories/library_repository.dart';
import '../atmosphere/atmosphere_controller.dart';
import '../theme/tokens.dart';

/// Image provider for a track's cover, decoded at [cacheSize] px.
/// Falls back to the LULAMA person artwork (R2) — never a grey box.
ImageProvider artProvider(String? path, {int? cacheSize}) {
  final ImageProvider base = path == null ? const AssetImage(LulamaTokens.fallbackArt) : FileImage(File(path));
  return cacheSize == null ? base : ResizeImage(base, width: cacheSize, policy: ResizeImagePolicy.fit);
}

/// Cover art with fallback. Resolves the cached file once per album.
class Artwork extends ConsumerWidget {
  const Artwork({
    super.key,
    required this.track,
    this.size,
    this.radius = 14,
    this.circle = false,
    this.fit = BoxFit.cover,
    this.cacheSize,
  });

  final Track? track;
  final double? size;
  final double radius;
  final bool circle;
  final BoxFit fit;

  /// Decode width in physical pixels; defaults to 2.5 × [size].
  final int? cacheSize;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = track;
    String? path;
    if (t != null) {
      final cache = ref.read(artCacheProvider);
      path = cache.isKnown(t.albumId) ? cache.peek(t.albumId) : ref.watch(artPathProvider(t)).value;
    }
    final px = cacheSize ?? (size == null ? 800 : (size! * 2.5).round());
    Widget img = Image(
      image: artProvider(path, cacheSize: px),
      fit: fit,
      width: size,
      height: size,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, _, _) => Image.asset(LulamaTokens.fallbackArt, fit: fit, width: size, height: size),
    );
    img = circle ? ClipOval(child: img) : ClipRRect(borderRadius: BorderRadius.circular(radius), child: img);
    return ExcludeSemantics(child: img);
  }
}
