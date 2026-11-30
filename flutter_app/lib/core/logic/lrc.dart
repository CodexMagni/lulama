import '../../data/models/track.dart';

final _tag = RegExp(r'\[(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?\]');

/// Parses an .lrc file into time-sorted lines. Lines without a timestamp are
/// ignored (metadata tags like [ar:] don't match the time pattern).
List<LyricLine> parseLrc(String raw) {
  final out = <LyricLine>[];
  for (final line in raw.split(RegExp(r'\r?\n'))) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) continue;
    final times = <Duration>[];
    for (final m in _tag.allMatches(trimmed)) {
      final frac = (m.group(3) ?? '0').padRight(3, '0').substring(0, 3);
      times.add(Duration(
        minutes: int.parse(m.group(1)!),
        seconds: int.parse(m.group(2)!),
        milliseconds: int.parse(frac),
      ));
    }
    final text = trimmed.replaceAll(_tag, '').trim();
    if (times.isEmpty || text.isEmpty) continue;
    for (final t in times) {
      out.add(LyricLine(t, text));
    }
  }
  out.sort((a, b) => a.time.compareTo(b.time));
  return out;
}

/// True when the text has at least one timestamp (synced lyrics).
bool isSyncedLrc(String raw) => _tag.hasMatch(raw);

/// Index of the line that is playing at [position], or -1 before the first.
int activeLyricIndex(List<LyricLine> lines, Duration position) {
  var lo = 0;
  var hi = lines.length - 1;
  var ans = -1;
  final p = position + const Duration(milliseconds: 150);
  while (lo <= hi) {
    final mid = (lo + hi) >> 1;
    if (lines[mid].time <= p) {
      ans = mid;
      lo = mid + 1;
    } else {
      hi = mid - 1;
    }
  }
  return ans;
}

String serializeLrc(List<LyricLine> lines) {
  String two(int n) => n.toString().padLeft(2, '0');
  final sorted = [...lines]..sort((a, b) => a.time.compareTo(b.time));
  return sorted.map((l) {
    final ms = l.time.inMilliseconds;
    return '[${two(ms ~/ 60000)}:${two((ms ~/ 1000) % 60)}.${two((ms % 1000) ~/ 10)}] ${l.text}';
  }).join('\n');
}
