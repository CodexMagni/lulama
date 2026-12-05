import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/theme/tokens.dart';
import '../models/track.dart';
import 'media_scanner.dart';

/// Caches cover art as files (one per album) so lists, the notification and
/// the lock screen can load it cheaply. A `.none` marker remembers albums
/// without art, which then use the LULAMA person artwork (R2).
class ArtCache {
  ArtCache(this._scanner);
  final MediaScanner _scanner;

  late final Directory _dir;
  late final File fallbackFile;
  final Map<int, String?> _memory = {};
  final Map<int, Future<String?>> _inflight = {};

  Future<void> init() async {
    final support = await getApplicationSupportDirectory();
    _dir = Directory(p.join(support.path, 'art'));
    await _dir.create(recursive: true);
    // Versioned so a new default artwork replaces the old copy on update
    // (the notification and lock screen read this file).
    fallbackFile = File(p.join(support.path, 'lulama_default_art_v2.jpg'));
    final old = File(p.join(support.path, 'lulama_default_art.jpg'));
    if (await old.exists()) await old.delete();
    if (!await fallbackFile.exists()) {
      final data = await rootBundle.load(LulamaTokens.fallbackArt);
      await fallbackFile.writeAsBytes(data.buffer.asUint8List(), flush: true);
    }
  }

  /// Synchronous lookup for already-resolved albums (no flicker in lists).
  String? peek(int albumId) => _memory[albumId];
  bool isKnown(int albumId) => _memory.containsKey(albumId);

  /// Path to the cover file, or null when the album has no art.
  Future<String?> pathFor(Track t) {
    if (_memory.containsKey(t.albumId)) return Future.value(_memory[t.albumId]);
    return _inflight[t.albumId] ??= _resolve(t).whenComplete(() => _inflight.remove(t.albumId));
  }

  Future<String?> _resolve(Track t) async {
    final file = File(p.join(_dir.path, '${t.albumId}.jpg'));
    final none = File(p.join(_dir.path, '${t.albumId}.none'));
    if (await file.exists()) return _memory[t.albumId] = file.path;
    if (await none.exists()) return _memory[t.albumId] = null;
    try {
      final bytes = await _scanner.artwork(trackId: t.id, albumId: t.albumId, uri: t.uri, path: t.path);
      if (bytes != null && bytes.isNotEmpty) {
        await file.writeAsBytes(bytes, flush: true);
        return _memory[t.albumId] = file.path;
      }
    } on PlatformException {
      // Treated as "no artwork".
    } on MissingPluginException {
      return null; // tests / unsupported platform: don't write a marker
    }
    await none.create();
    return _memory[t.albumId] = null;
  }

  /// URI for the notification / lock screen (always an image).
  Future<Uri> artUriFor(Track t) async => Uri.file((await pathFor(t)) ?? fallbackFile.path);

  /// After a rescan: look up covers again only for albums that changed.
  Future<void> forgetAlbums(Set<int> albumIds) async {
    for (final id in albumIds) {
      _memory.remove(id);
      final none = File(p.join(_dir.path, '$id.none'));
      final file = File(p.join(_dir.path, '$id.jpg'));
      if (await none.exists()) await none.delete();
      if (await file.exists()) await file.delete();
    }
  }

}
