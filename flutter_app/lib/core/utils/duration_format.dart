/// Formats durations the way LULAMA shows them: `3:52`, `1:02:09`.
String fmtDuration(Duration d) {
  final total = d.inSeconds.abs();
  final h = total ~/ 3600;
  final m = (total % 3600) ~/ 60;
  final s = total % 60;
  final sign = d.isNegative ? '−' : '';
  if (h > 0) {
    return '$sign$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }
  return '$sign$m:${s.toString().padLeft(2, '0')}';
}

String fmtMs(int ms) => fmtDuration(Duration(milliseconds: ms));

/// "29 mins", "1 h 12 min".
String fmtTotalMinutes(int totalMs) {
  final mins = (totalMs / 60000).round();
  if (mins < 60) return '$mins min${mins == 1 ? '' : 's'}';
  final h = mins ~/ 60;
  final m = mins % 60;
  return m == 0 ? '$h h' : '$h h $m min';
}

/// 1284 → "1,284".
String fmtCount(int n) {
  final s = n.toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
    buf.write(s[i]);
  }
  return buf.toString();
}

String twoDigits(int n) => n.toString().padLeft(2, '0');
