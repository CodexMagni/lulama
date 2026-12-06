import 'dart:io';

import '../../core/logic/replay_gain.dart';
import '../models/track.dart';

/// Reads ReplayGain tags from song files on the phone, once per song per
/// session (the first 256 KB of the file, nothing else).
class ReplayGainReader {
  ReplayGainReader({Future<List<int>?> Function(String path)? readHead}) : _readHead = readHead ?? _fileHead;

  final Future<List<int>?> Function(String path) _readHead;
  final _cache = <int, double?>{};

  static Future<List<int>?> _fileHead(String path) async {
    RandomAccessFile? f;
    try {
      f = await File(path).open();
      return await f.read(replayGainHeadBytes);
    } catch (_) {
      return null; // unreadable: treat as untagged
    } finally {
      await f?.close();
    }
  }

  /// The track gain in dB, or null when the file has none or can't be read.
  Future<double?> gainFor(Track t) async {
    if (_cache.containsKey(t.id)) return _cache[t.id];
    final path = t.path ?? (t.uri.startsWith('/') ? t.uri : null);
    final head = path == null ? null : await _readHead(path);
    return _cache[t.id] = head == null ? null : parseReplayGain(head);
  }
}
