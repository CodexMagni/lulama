import '../../data/models/track.dart';
import 'search_text.dart';

/// A song whose saved lyrics contain what was typed, with the line it's in.
class LyricHit {
  const LyricHit(this.track, this.line);
  final Track track;
  final String line;
}

final _tag = RegExp(r'\[[^\]]*\]');
final _meta = RegExp(r'^\s*\[(ar|ti|al|by|offset|length|re|ve|au|la|id):', caseSensitive: false);

/// The words of an .lrc (or plain) lyric, one line each: timestamps and
/// [ar:]/[ti:] style headers removed, blank lines dropped.
List<String> lyricLines(String lrc) => [
      for (final raw in lrc.split('\n'))
        if (!_meta.hasMatch(raw))
          if (raw.replaceAll(_tag, '').trim() case final l when l.isNotEmpty) l,
    ];

/// Songs whose saved lyrics contain [query] as a phrase (accents, case and
/// punctuation ignored). Needs at least 4 letters so a single short word
/// doesn't match half the library. One hit per song, at most [limit].
List<LyricHit> searchLyrics(String query, Map<int, String> lyrics, Map<int, Track> byId, {int limit = 20}) {
  final q = normalizeText(query);
  if (q.compact.length < 4) return const [];
  final whole = RegExp('(^| )${RegExp.escape(q.text)}( |\$)');
  final word = <LyricHit>[], part = <LyricHit>[];
  for (final MapEntry(key: id, value: lrc) in lyrics.entries) {
    final t = byId[id];
    if (t == null) continue;
    LyricHit? partial;
    var found = false;
    for (final line in lyricLines(lrc)) {
      final n = normalizeText(line).text;
      if (!n.contains(q.text)) continue;
      if (whole.hasMatch(n)) {
        word.add(LyricHit(t, line));
        found = true;
        break;
      }
      partial ??= LyricHit(t, line);
    }
    if (!found && partial != null) part.add(partial);
  }
  int byTitle(LyricHit a, LyricHit b) => a.track.title.toLowerCase().compareTo(b.track.title.toLowerCase());
  return [...(word..sort(byTitle)), ...(part..sort(byTitle))].take(limit).toList();
}
