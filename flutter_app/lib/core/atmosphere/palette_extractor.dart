import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_color_utilities/material_color_utilities.dart';

import '../theme/tokens.dart';

/// Colours taken from a cover. Classic quantisation (Celebi + Score), no AI.
@immutable
class ArtPalette {
  const ArtPalette({required this.dominant, required this.vibrant, required this.dark, required this.chromatic});

  final Color dominant;
  final Color vibrant;
  final Color dark;

  /// False for black-and-white art (like the LULAMA person artwork), in
  /// which case the skin's glow is used instead.
  final bool chromatic;

  static const fallback = ArtPalette(
    dominant: Color(0xFF2A2C31),
    vibrant: LulamaTokens.deepTeal,
    dark: Color(0xFF0A1530),
    chromatic: false,
  );

  List<int> encode() => [dominant.toARGB32(), vibrant.toARGB32(), dark.toARGB32() | (chromatic ? 0 : 1)];

  static ArtPalette decode(List<int> v) => ArtPalette(
        dominant: Color(v[0]),
        vibrant: Color(v[1]),
        dark: Color(v[2] & ~1 | 0xFF000000),
        chromatic: v[2] & 1 == 0,
      );
}

/// Decodes the image at 64×64 and quantises it in a background isolate.
Future<ArtPalette> extractPalette({String? filePath, String? asset}) async {
  final Uint8List bytes;
  if (filePath != null) {
    bytes = await File(filePath).readAsBytes();
  } else {
    bytes = (await rootBundle.load(asset ?? LulamaTokens.fallbackArt)).buffer.asUint8List();
  }
  final codec = await ui.instantiateImageCodec(bytes, targetWidth: 64, targetHeight: 64);
  final frame = await codec.getNextFrame();
  final data = await frame.image.toByteData(format: ui.ImageByteFormat.rawRgba);
  frame.image.dispose();
  codec.dispose();
  if (data == null) return ArtPalette.fallback;
  final argb = await compute(quantizeRgba, data.buffer.asUint8List());
  return ArtPalette.decode(argb);
}

/// Pure function (runs in an isolate): RGBA bytes → encoded palette.
Future<List<int>> quantizeRgba(Uint8List rgba) async {
  final pixels = <int>[];
  for (var i = 0; i + 3 < rgba.length; i += 4) {
    if (rgba[i + 3] < 200) continue;
    pixels.add(0xFF000000 | (rgba[i] << 16) | (rgba[i + 1] << 8) | rgba[i + 2]);
  }
  if (pixels.isEmpty) return ArtPalette.fallback.encode();
  final result = await QuantizerCelebi().quantize(pixels, 64);
  final counts = result.colorToCount;
  final dominant = counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;

  const sentinel = 0xFF123456;
  final scored = Score.score(counts, desired: 4, fallbackColorARGB: sentinel);
  final chromatic = scored.first != sentinel;
  final vibrantSeed = chromatic ? scored.first : LulamaTokens.deepTeal.toARGB32();

  // Keep the glow rich but not neon, and readable behind white text.
  final v = Hct.fromInt(vibrantSeed);
  final vibrant = Hct.from(v.hue, v.chroma.clamp(30, 80).toDouble(), v.tone.clamp(35, 62).toDouble()).toInt();
  final dark = Hct.from(v.hue, (v.chroma * 0.6).clamp(8, 40).toDouble(), 10).toInt();

  return [dominant, vibrant, (dark & ~1) | (chromatic ? 0 : 1)];
}
