import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../../data/models/track.dart';
import 'lrc.dart';

/// Reads lyrics that are stored inside an audio file's own tags, offline:
///
/// * MP3 — ID3v2.2/2.3/2.4 `SYLT`/`SLT` (time-synced, converted to LRC) and
///   `USLT`/`ULT` (plain text, which is often LRC already).
/// * FLAC — Vorbis comments `SYNCEDLYRICS`, `LYRICS`, `UNSYNCEDLYRICS`.
/// * M4A/MP4 — the iTunes `©lyr` atom.
///
/// Only the tag area is read (seeking past artwork), never the audio. Returns
/// null when the file has no lyrics or can't be read. Nothing is invented:
/// the text is exactly what the file contains (R8).
Future<String?> readEmbeddedLyrics(String path) async {
  RandomAccessFile? f;
  try {
    f = await File(path).open();
    return await extractEmbeddedLyrics(_FileSource(f, await f.length()));
  } on FileSystemException {
    return null;
  } catch (_) {
    return null; // A malformed tag must never break the lyrics screen.
  } finally {
    await f?.close();
  }
}

/// Random-access bytes; a file in the app, a byte list in tests.
abstract class ByteSource {
  int get length;
  Future<Uint8List> read(int offset, int length);
}

class MemorySource implements ByteSource {
  MemorySource(this.bytes);
  final Uint8List bytes;
  @override
  int get length => bytes.length;
  @override
  Future<Uint8List> read(int offset, int len) async {
    if (offset >= bytes.length) return Uint8List(0);
    final end = (offset + len).clamp(0, bytes.length);
    return Uint8List.sublistView(bytes, offset, end);
  }
}

class _FileSource implements ByteSource {
  _FileSource(this.f, this.length);
  final RandomAccessFile f;
  @override
  final int length;
  @override
  Future<Uint8List> read(int offset, int len) async {
    if (offset >= length) return Uint8List(0);
    await f.setPosition(offset);
    return f.read(len.clamp(0, length - offset));
  }
}

/// Largest tag block we'll load (big enough for long lyrics, small enough
/// that a corrupt size field can't make us read a whole album into memory).
const _maxTextBlock = 2 * 1024 * 1024;

Future<String?> extractEmbeddedLyrics(ByteSource src) async {
  final head = await src.read(0, 12);
  if (head.length < 12) return null;
  String four(int o) => String.fromCharCodes(head.sublist(o, o + 4));
  if (head[0] == 0x49 && head[1] == 0x44 && head[2] == 0x33) return _id3(src, head);
  if (four(0) == 'fLaC') return _flac(src);
  if (four(4) == 'ftyp') return _mp4(src);
  return null;
}

// ── ID3v2 ──────────────────────────────────────────────────────────────────

int _syncsafe(List<int> b, int o) => (b[o] & 0x7f) << 21 | (b[o + 1] & 0x7f) << 14 | (b[o + 2] & 0x7f) << 7 | (b[o + 3] & 0x7f);
int _be32(List<int> b, int o) => b[o] << 24 | b[o + 1] << 16 | b[o + 2] << 8 | b[o + 3];
int _be24(List<int> b, int o) => b[o] << 16 | b[o + 1] << 8 | b[o + 2];
int _le32(List<int> b, int o) => b[o] | b[o + 1] << 8 | b[o + 2] << 16 | b[o + 3] << 24;

Future<String?> _id3(ByteSource src, Uint8List head) async {
  final ver = head[3];
  final flags = head[5];
  final size = _syncsafe(head, 6);
  if (ver < 2 || ver > 4 || size <= 0) return null;
  var tag = await src.read(10, size.clamp(0, 64 * 1024 * 1024));
  // v2.2/2.3 whole-tag unsynchronisation: FF 00 → FF.
  if (flags & 0x80 != 0 && ver < 4) tag = _unsync(tag);
  var pos = 0;
  if (flags & 0x40 != 0 && ver >= 3 && tag.length >= 4) {
    pos = ver == 4 ? _syncsafe(tag, 0) : _be32(tag, 0) + 4;
  }
  final idLen = ver == 2 ? 3 : 4;
  final hdrLen = ver == 2 ? 6 : 10;
  String? plain;
  String? synced;
  while (pos + hdrLen <= tag.length) {
    if (tag[pos] == 0) break; // padding
    final id = String.fromCharCodes(tag.sublist(pos, pos + idLen));
    final fsize = ver == 2 ? _be24(tag, pos + 3) : (ver == 4 ? _syncsafe(tag, pos + 4) : _be32(tag, pos + 4));
    final body0 = pos + hdrLen;
    if (fsize <= 0 || body0 + fsize > tag.length) break;
    var body = Uint8List.sublistView(tag, body0, body0 + fsize);
    if (ver == 4) {
      final fflags = tag[pos + 9];
      if (fflags & 0x02 != 0) body = _unsync(body); // frame-level unsync
      if (fflags & 0x01 != 0 && body.length >= 4) body = Uint8List.sublistView(body, 4); // data length indicator
      if (fflags & 0x0C != 0) {
        pos = body0 + fsize; // compressed/encrypted: skip
        continue;
      }
    }
    if ((id == 'SYLT' || id == 'SLT') && synced == null) synced = _sylt(body);
    if ((id == 'USLT' || id == 'ULT') && plain == null) plain = _uslt(body);
    pos = body0 + fsize;
  }
  // Prefer real timings; a USLT that already contains LRC timestamps is fine too.
  if (synced != null && synced.trim().isNotEmpty) return synced;
  return plain == null || plain.trim().isEmpty ? null : plain;
}

Uint8List _unsync(Uint8List b) {
  final out = BytesBuilder(copy: false);
  for (var i = 0; i < b.length; i++) {
    out.addByte(b[i]);
    if (b[i] == 0xff && i + 1 < b.length && b[i + 1] == 0x00) i++;
  }
  return out.takeBytes();
}

/// Reads one string in ID3 [enc] from [b] at [start]; returns (text, next).
(String, int) _str(Uint8List b, int start, int enc) {
  final wide = enc == 1 || enc == 2;
  var end = start;
  if (wide) {
    while (end + 1 < b.length && !(b[end] == 0 && b[end + 1] == 0)) {
      end += 2;
    }
  } else {
    while (end < b.length && b[end] != 0) {
      end++;
    }
  }
  final raw = Uint8List.sublistView(b, start, end.clamp(start, b.length));
  final next = (end + (wide ? 2 : 1)).clamp(0, b.length);
  return (_decode(raw, enc), next);
}

String _decode(Uint8List raw, int enc) {
  switch (enc) {
    case 0:
      return latin1.decode(raw);
    case 3:
      return utf8.decode(raw, allowMalformed: true);
    default:
      var bigEndian = enc == 2;
      var o = 0;
      if (enc == 1 && raw.length >= 2) {
        if (raw[0] == 0xff && raw[1] == 0xfe) {
          bigEndian = false;
          o = 2;
        } else if (raw[0] == 0xfe && raw[1] == 0xff) {
          bigEndian = true;
          o = 2;
        }
      }
      final units = <int>[];
      for (var i = o; i + 1 < raw.length; i += 2) {
        units.add(bigEndian ? raw[i] << 8 | raw[i + 1] : raw[i] | raw[i + 1] << 8);
      }
      return String.fromCharCodes(units);
  }
}

String? _uslt(Uint8List b) {
  if (b.length < 5) return null;
  final enc = b[0];
  final (_, next) = _str(b, 4, enc); // skip language + descriptor
  final (text, _) = _str(b, next, enc);
  return text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
}

String? _sylt(Uint8List b) {
  if (b.length < 7) return null;
  final enc = b[0];
  final format = b[4]; // 1 = MPEG frames, 2 = milliseconds
  if (format != 2) return null; // frame-based times can't be converted reliably
  var (_, pos) = _str(b, 6, enc); // descriptor
  final lines = <LyricLine>[];
  while (pos < b.length) {
    final (text, next) = _str(b, pos, enc);
    if (next + 4 > b.length) break;
    final ms = _be32(b, next);
    pos = next + 4;
    final t = text.replaceAll(RegExp(r'^[\r\n]+'), '').trim();
    if (t.isNotEmpty) lines.add(LyricLine(Duration(milliseconds: ms), t));
  }
  return lines.isEmpty ? null : serializeLrc(lines);
}

// ── FLAC (Vorbis comments) ─────────────────────────────────────────────────

Future<String?> _flac(ByteSource src) async {
  var pos = 4;
  for (var guard = 0; guard < 128 && pos + 4 <= src.length; guard++) {
    final h = await src.read(pos, 4);
    if (h.length < 4) return null;
    final last = h[0] & 0x80 != 0;
    final type = h[0] & 0x7f;
    final len = _be24(h, 1);
    if (type == 4) {
      final c = await src.read(pos + 4, len.clamp(0, _maxTextBlock * 4));
      return _vorbis(c);
    }
    pos += 4 + len;
    if (last) break;
  }
  return null;
}

String? _vorbis(Uint8List c) {
  if (c.length < 8) return null;
  var p = 4 + _le32(c, 0); // vendor
  if (p + 4 > c.length) return null;
  final n = _le32(c, p);
  p += 4;
  final found = <String, String>{};
  for (var i = 0; i < n && p + 4 <= c.length; i++) {
    final len = _le32(c, p);
    p += 4;
    if (len < 0 || p + len > c.length) break;
    final s = utf8.decode(Uint8List.sublistView(c, p, p + len), allowMalformed: true);
    p += len;
    final eq = s.indexOf('=');
    if (eq <= 0) continue;
    final key = s.substring(0, eq).toUpperCase();
    if (key == 'SYNCEDLYRICS' || key == 'LYRICS' || key == 'UNSYNCEDLYRICS') found.putIfAbsent(key, () => s.substring(eq + 1));
  }
  for (final k in ['SYNCEDLYRICS', 'LYRICS', 'UNSYNCEDLYRICS']) {
    final v = found[k];
    if (v != null && v.trim().isNotEmpty) return v.replaceAll('\r\n', '\n');
  }
  return null;
}

// ── MP4 / M4A (©lyr) ───────────────────────────────────────────────────────

Future<String?> _mp4(ByteSource src) async {
  // moov → udta → meta (full box) → ilst → ©lyr → data
  final moov = await _findBox(src, 0, src.length, 'moov');
  if (moov == null) return null;
  final udta = await _findBox(src, moov.$1, moov.$2, 'udta');
  if (udta == null) return null;
  final meta = await _findBox(src, udta.$1, udta.$2, 'meta');
  if (meta == null) return null;
  final ilst = await _findBox(src, meta.$1 + 4, meta.$2, 'ilst'); // +4: version/flags
  if (ilst == null) return null;
  final lyr = await _findBox(src, ilst.$1, ilst.$2, '©lyr');
  if (lyr == null) return null;
  final data = await _findBox(src, lyr.$1, lyr.$2, 'data');
  if (data == null) return null;
  final len = (data.$2 - data.$1 - 8).clamp(0, _maxTextBlock);
  final bytes = await src.read(data.$1 + 8, len); // skip type + locale
  final s = utf8.decode(bytes, allowMalformed: true).replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  return s.trim().isEmpty ? null : s;
}

/// Finds a child box [type] between [start] and [end]; returns (contentStart, end).
Future<(int, int)?> _findBox(ByteSource src, int start, int end, String type) async {
  var pos = start;
  for (var guard = 0; guard < 4096 && pos + 8 <= end; guard++) {
    final h = await src.read(pos, 16);
    if (h.length < 8) return null;
    var size = _be32(h, 0);
    final name = latin1.decode(h.sublist(4, 8));
    var header = 8;
    if (size == 1 && h.length >= 16) {
      size = _be32(h, 8) * 0x100000000 + _be32(h, 12);
      header = 16;
    } else if (size == 0) {
      size = end - pos;
    }
    if (size < header) return null;
    if (name == type) return (pos + header, (pos + size).clamp(0, end));
    pos += size;
  }
  return null;
}
