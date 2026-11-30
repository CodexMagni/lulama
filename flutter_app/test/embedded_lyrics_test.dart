import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:lulama/core/logic/embedded_lyrics.dart';
import 'package:lulama/core/logic/lrc.dart';

// ── Builders for real tag layouts ──────────────────────────────────────────

List<int> _syncsafe(int n) => [(n >> 21) & 0x7f, (n >> 14) & 0x7f, (n >> 7) & 0x7f, n & 0x7f];
List<int> _be32(int n) => [(n >> 24) & 0xff, (n >> 16) & 0xff, (n >> 8) & 0xff, n & 0xff];
List<int> _le32(int n) => [n & 0xff, (n >> 8) & 0xff, (n >> 16) & 0xff, (n >> 24) & 0xff];

List<int> _frame(int ver, String id, List<int> body) => [
      ...ascii.encode(id),
      ...(ver == 4 ? _syncsafe(body.length) : _be32(body.length)),
      0, 0,
      ...body,
    ];

Uint8List _id3(int ver, List<List<int>> frames, {int padding = 64}) {
  final body = [for (final f in frames) ...f, ...List.filled(padding, 0)];
  return Uint8List.fromList([...ascii.encode('ID3'), ver, 0, 0, ..._syncsafe(body.length), ...body, 0xff, 0xfb, 0x90, 0x00]);
}

List<int> _utf16le(String s) => [0xff, 0xfe, for (final u in s.codeUnits) ...[u & 0xff, u >> 8]];

void main() {
  group('embedded lyrics (offline, from the song file)', () {
    test('ID3v2.3 USLT, Latin-1, after a big APIC frame', () async {
      final art = _frame(3, 'APIC', List.filled(50000, 7));
      final uslt = _frame(3, 'USLT', [0, ...ascii.encode('eng'), 0, ...latin1.encode('Line one\r\nLine two')]);
      final out = await extractEmbeddedLyrics(MemorySource(_id3(3, [art, uslt])));
      expect(out, 'Line one\nLine two');
    });

    test('ID3v2.4 USLT in UTF-8 that is already LRC → synced', () async {
      const lrc = '[00:01.00] Ngiyabonga\n[00:04.50] Sawubona';
      final uslt = _frame(4, 'USLT', [3, ...ascii.encode('zul'), 0, ...utf8.encode(lrc)]);
      final out = await extractEmbeddedLyrics(MemorySource(_id3(4, [uslt])));
      expect(isSyncedLrc(out!), isTrue);
      expect(parseLrc(out).map((l) => l.text), ['Ngiyabonga', 'Sawubona']);
    });

    test('ID3v2.3 USLT in UTF-16 with BOM and a descriptor', () async {
      final body = [1, ...ascii.encode('eng'), ..._utf16le('desc'), 0, 0, ..._utf16le('Hello\nWorld')];
      final out = await extractEmbeddedLyrics(MemorySource(_id3(3, [_frame(3, 'USLT', body)])));
      expect(out, 'Hello\nWorld');
    });

    test('ID3 SYLT (milliseconds) becomes timed LRC and wins over USLT', () async {
      final sylt = _frame(3, 'SYLT', [
        0, ...ascii.encode('eng'), 2, 1, 0, // latin1, eng, ms, lyrics, empty descriptor
        ...latin1.encode('First'), 0, ..._be32(1000),
        ...latin1.encode('Second'), 0, ..._be32(12340),
      ]);
      final uslt = _frame(3, 'USLT', [0, ...ascii.encode('eng'), 0, ...latin1.encode('plain text')]);
      final out = await extractEmbeddedLyrics(MemorySource(_id3(3, [uslt, sylt])));
      final lines = parseLrc(out!);
      expect(lines.map((l) => l.text), ['First', 'Second']);
      expect(lines[1].time, const Duration(milliseconds: 12340));
    });

    test('SYLT in MPEG frames (not convertible) falls back to USLT', () async {
      final sylt = _frame(3, 'SYLT', [0, ...ascii.encode('eng'), 1, 1, 0, ...latin1.encode('x'), 0, ..._be32(5)]);
      final uslt = _frame(3, 'USLT', [0, ...ascii.encode('eng'), 0, ...latin1.encode('plain')]);
      expect(await extractEmbeddedLyrics(MemorySource(_id3(3, [sylt, uslt]))), 'plain');
    });

    test('ID3 without lyrics → null; garbage → null', () async {
      final title = _frame(3, 'TIT2', [0, ...latin1.encode('Song')]);
      expect(await extractEmbeddedLyrics(MemorySource(_id3(3, [title]))), isNull);
      expect(await extractEmbeddedLyrics(MemorySource(Uint8List.fromList(List.filled(100, 9)))), isNull);
      expect(await extractEmbeddedLyrics(MemorySource(Uint8List(3))), isNull);
    });

    test('truncated ID3 frame size does not throw', () async {
      final bad = _id3(3, [
        [...ascii.encode('USLT'), ..._be32(999999), 0, 0, 1, 2, 3],
      ], padding: 0);
      expect(await extractEmbeddedLyrics(MemorySource(bad)), isNull);
    });

    test('FLAC Vorbis comment LYRICS (prefers SYNCEDLYRICS when present)', () async {
      List<int> comment(String s) => [..._le32(utf8.encode(s).length), ...utf8.encode(s)];
      List<int> vorbis(List<String> cs) => [
            ..._le32(6), ...ascii.encode('vendor'),
            ..._le32(cs.length),
            for (final c in cs) ...comment(c),
          ];
      List<int> block(int type, List<int> body, {bool last = false}) => [
            (last ? 0x80 : 0) | type, (body.length >> 16) & 0xff, (body.length >> 8) & 0xff, body.length & 0xff, ...body,
          ];
      final plain = Uint8List.fromList([
        ...ascii.encode('fLaC'),
        ...block(0, List.filled(34, 0)),
        ...block(4, vorbis(['TITLE=x', 'lyrics=Ngoma\nYami']), last: true),
      ]);
      expect(await extractEmbeddedLyrics(MemorySource(plain)), 'Ngoma\nYami');

      final both = Uint8List.fromList([
        ...ascii.encode('fLaC'),
        ...block(4, vorbis(['LYRICS=plain', 'SYNCEDLYRICS=[00:02.00] timed']), last: true),
      ]);
      expect(await extractEmbeddedLyrics(MemorySource(both)), '[00:02.00] timed');
    });

    test('M4A ©lyr atom, with moov after mdat', () async {
      List<int> box(String type, List<int> body) => [..._be32(body.length + 8), ...latin1.encode(type), ...body];
      final data = box('data', [0, 0, 0, 1, 0, 0, 0, 0, ...utf8.encode('Sawubona\r\nBaba')]);
      final meta = box('meta', [0, 0, 0, 0, ...box('hdlr', List.filled(25, 0)), ...box('ilst', box('©lyr', data))]);
      final file = Uint8List.fromList([
        ...box('ftyp', ascii.encode('M4A mp42isom')),
        ...box('mdat', List.filled(30000, 1)),
        ...box('moov', [...box('mvhd', List.filled(100, 0)), ...box('udta', meta)]),
      ]);
      expect(await extractEmbeddedLyrics(MemorySource(file)), 'Sawubona\nBaba');
    });

    test('M4A without lyrics → null', () async {
      List<int> box(String type, List<int> body) => [..._be32(body.length + 8), ...latin1.encode(type), ...body];
      final file = Uint8List.fromList([...box('ftyp', ascii.encode('M4A mp42')), ...box('moov', box('mvhd', List.filled(20, 0)))]);
      expect(await extractEmbeddedLyrics(MemorySource(file)), isNull);
    });
  });
}
