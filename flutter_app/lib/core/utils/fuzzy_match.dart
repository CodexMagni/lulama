import 'dart:math' as math;

/// Classic Levenshtein edit distance (case-insensitive). No AI.
int levenshtein(String a, String b) {
  final s = a.toLowerCase();
  final t = b.toLowerCase();
  if (s == t) return 0;
  if (s.isEmpty) return t.length;
  if (t.isEmpty) return s.length;
  final dp = List<int>.generate(t.length + 1, (i) => i);
  for (var i = 1; i <= s.length; i++) {
    var prev = dp[0];
    dp[0] = i;
    for (var j = 1; j <= t.length; j++) {
      final tmp = dp[j];
      final cost = s.codeUnitAt(i - 1) == t.codeUnitAt(j - 1) ? 0 : 1;
      dp[j] = math.min(math.min(dp[j] + 1, dp[j - 1] + 1), prev + cost);
      prev = tmp;
    }
  }
  return dp[t.length];
}

String normalise(String s) => s
    .toLowerCase()
    .replaceAll(RegExp(r"[^\p{L}\p{N}\s]", unicode: true), '')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// 0..1 similarity used for voice "play X" and search ranking.
double fuzzyScore(String query, String candidate) {
  final q = normalise(query);
  final c = normalise(candidate);
  if (q.isEmpty || c.isEmpty) return 0;
  if (c == q) return 1;
  if (c.startsWith(q)) return 0.95;
  if (c.contains(q)) return 0.85;
  var best = 1 - levenshtein(q, c) / math.max(q.length, c.length);
  for (final w in c.split(' ')) {
    final ws = 1 - levenshtein(q, w) / math.max(q.length, w.length);
    if (ws > best) best = ws;
  }
  return best;
}

/// Fast search score (no edit distance) for live typing over thousands of rows.
/// Returns 0 when there is no match.
double quickScore(String q, String haystack) {
  if (q.isEmpty) return 0;
  final h = haystack.toLowerCase();
  if (h == q) return 1;
  if (h.startsWith(q)) return 0.9;
  final idx = h.indexOf(' $q');
  if (idx >= 0) return 0.8;
  if (h.contains(q)) return 0.6;
  return 0;
}
