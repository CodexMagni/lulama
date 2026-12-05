import 'dart:math' as math;

// Text normalisation and matching primitives for LULAMA's search. Plain
// string rules (no AI, no network): the same normalisation is applied to the
// library and to what the person types, so formatting never decides a match.

/// A normalised piece of text: canonical [tokens], their [text] joined by
/// spaces, and a [compact] form with no spaces at all (so "DJMaphorisa"
/// and "DJ Maphorisa" meet).
class NormText {
  NormText(this.tokens)
      : text = tokens.join(' '),
        compact = tokens.join();

  final List<String> tokens;
  final String text;
  final String compact;

  bool get isEmpty => tokens.isEmpty;

  @override
  String toString() => text;
}

/// Short and long forms that mean the same thing in music titles. Both
/// sides map to one canonical token.
const _canonical = <String, String>{
  'volume': 'vol', 'vol': 'vol', 'vols': 'vol',
  'featuring': 'feat', 'feat': 'feat', 'ft': 'feat', 'ftg': 'feat',
  'part': 'pt', 'pt': 'pt', 'pts': 'pt',
  'number': 'no', 'no': 'no', 'nr': 'no', 'num': 'no',
  'chapter': 'ch', 'ch': 'ch', 'chap': 'ch',
  'remix': 'remix', 'rmx': 'remix',
  'instrumental': 'inst', 'instr': 'inst', 'inst': 'inst',
  'extended': 'ext', 'ext': 'ext',
  'deluxe': 'dlx', 'dlx': 'dlx',
  'edition': 'ed', 'ed': 'ed',
  'version': 'ver', 'ver': 'ver',
  'original': 'orig', 'orig': 'orig',
  'versus': 'vs', 'vs': 'vs',
  'mister': 'mr', 'mr': 'mr',
  'doctor': 'dr', 'dr': 'dr',
  'okay': 'ok', 'ok': 'ok',
};

/// Number words become digits, so "Volume Ten" meets "Vol. 10".
const _numberWords = <String, String>{
  'zero': '0', 'one': '1', 'two': '2', 'three': '3', 'four': '4', 'five': '5',
  'six': '6', 'seven': '7', 'eight': '8', 'nine': '9', 'ten': '10',
  'eleven': '11', 'twelve': '12', 'thirteen': '13', 'fourteen': '14', 'fifteen': '15',
  'sixteen': '16', 'seventeen': '17', 'eighteen': '18', 'nineteen': '19', 'twenty': '20',
};

/// Roman numerals, only right after a numbering word ("Vol. II", "Part IV"),
/// so a word like "mix" or "I" elsewhere is left alone.
const _roman = <String, String>{
  'i': '1', 'ii': '2', 'iii': '3', 'iv': '4', 'v': '5', 'vi': '6', 'vii': '7',
  'viii': '8', 'ix': '9', 'x': '10', 'xi': '11', 'xii': '12',
};
const _numbering = {'vol', 'pt', 'no', 'ch'};

const _accentsFrom = 'àáâãäåāăąçćčďèéêëēėęěìíîïīįłñńňòóôõöøōőřśšşťùúûüūůűųýÿźžżß';
const _accentsTo = 'aaaaaaaaacccdeeeeeeeeiiiiiilnnnoooooooorsssstuuuuuuuuyyzzzs';

String _foldAccents(String s) {
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final i = _accentsFrom.indexOf(ch);
    b.write(i >= 0 ? _accentsTo[i] : ch);
  }
  return b.toString();
}

final _apostrophes = RegExp("['’‘`´]");
final _thousands = RegExp(r'(?<=\d)[,.](?=\d{3}(?!\d))');
final _nonWord = RegExp(r'[^\p{L}\p{N}]+', unicode: true);
final _letterDigit = RegExp(r'(?<=\p{L})(?=\p{N})|(?<=\p{N})(?=\p{L})', unicode: true);
final _digits = RegExp(r'^\d+$');

bool isNumeric(String token) => _digits.hasMatch(token);

/// Normalises [raw] for searching:
/// * lower case, accents folded (é → e), apostrophes dropped ("don't" → dont);
/// * "&" and "+" → "and"; dots, commas, hyphens, underscores, brackets → spaces;
/// * letters and digits split apart ("Vol10" → vol 10, "Track01" → track 1);
/// * thousands separators removed ("1,000" → 1000), leading zeros dropped;
/// * abbreviations and number words unified (vol/volume, ft/featuring, ten → 10).
NormText normalizeText(String raw) {
  if (raw.isEmpty) return NormText(const []);
  var s = _foldAccents(raw.toLowerCase());
  s = s.replaceAll(_apostrophes, '').replaceAll('&', ' and ').replaceAll('+', ' and ');
  s = s.replaceAll(_thousands, '');
  s = s.replaceAll(_nonWord, ' ').replaceAll(_letterDigit, ' ');
  final out = <String>[];
  for (final w in s.split(' ')) {
    if (w.isEmpty) continue;
    var t = w;
    if (isNumeric(t)) {
      t = t.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    } else if (out.isNotEmpty && _numbering.contains(out.last) && _roman.containsKey(t)) {
      t = _roman[t]!;
    } else {
      t = _canonical[t] ?? _numberWords[t] ?? t;
    }
    out.add(t);
  }
  return NormText(out);
}

/// Optimal-string-alignment distance (edits, with adjacent swaps counting as
/// one: "teh" → "the" is 1). Returns [max] + 1 as soon as it can't be within
/// [max], so long words cost little.
int editDistance(String a, String b, int max) {
  if (a == b) return 0;
  if ((a.length - b.length).abs() > max) return max + 1;
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;
  var prevPrev = List<int>.filled(b.length + 1, 0);
  var prev = List<int>.generate(b.length + 1, (j) => j);
  var cur = List<int>.filled(b.length + 1, 0);
  for (var i = 1; i <= a.length; i++) {
    cur[0] = i;
    var rowMin = cur[0];
    final ai = a.codeUnitAt(i - 1);
    for (var j = 1; j <= b.length; j++) {
      final bj = b.codeUnitAt(j - 1);
      final cost = ai == bj ? 0 : 1;
      var v = math.min(math.min(prev[j] + 1, cur[j - 1] + 1), prev[j - 1] + cost);
      if (i > 1 && j > 1 && ai == b.codeUnitAt(j - 2) && a.codeUnitAt(i - 2) == bj) {
        v = math.min(v, prevPrev[j - 2] + 1);
      }
      cur[j] = v;
      if (v < rowMin) rowMin = v;
    }
    if (rowMin > max) return max + 1;
    final t = prevPrev;
    prevPrev = prev;
    prev = cur;
    cur = t;
  }
  return prev[b.length];
}

/// Typos allowed for a word of [length] letters: none for short words
/// (where one letter changes the meaning), more for long ones.
int allowedTypos(int length) => length < 4
    ? 0
    : length < 6
        ? 1
        : length < 12
            ? 2
            : 3;

/// A rough "sounds like" key for approximate matching of names spelt by
/// ear ("Maforisa" ~ "Maphorisa", "Kabsa" ~ "Kabza"). First letter kept,
/// common sound-alike spellings unified, later vowels dropped.
String soundKey(String word) {
  if (word.length < 3 || isNumeric(word)) return word;
  // A real "x" is expanded first; "sh"/"ch" then share one marker (%).
  var s = word
      .replaceAll('x', 'ks')
      .replaceAll('ph', 'f')
      .replaceAll('ck', 'k')
      .replaceAll('sch', 'sk')
      .replaceAll('sh', '%')
      .replaceAll('ch', '%')
      .replaceAll('th', 't')
      .replaceAll('wh', 'w')
      .replaceAll('qu', 'kw')
      .replaceAll('q', 'k')
      .replaceAll(RegExp(r'c(?=[eiy])'), 's')
      .replaceAll('c', 'k')
      .replaceAll('z', 's');
  final first = s[0];
  final rest = s.substring(1).replaceAll(RegExp('[aeiouyhw]'), '');
  final b = StringBuffer(first);
  for (final ch in rest.split('')) {
    final last = b.toString()[b.length - 1];
    if (ch != last) b.write(ch);
  }
  return b.toString();
}

/// How well one typed word matches one library word (0 = no match).
/// Numbers only ever match exactly ("Vol 10" never finds "Vol 11").
/// [typing] = the word being typed right now, so a prefix is enough.
double wordScore(String query, String word, {bool typing = false, String? wordSound}) {
  if (query == word) return 1;
  if (isNumeric(query) || isNumeric(word)) return 0;
  if (word.startsWith(query) && (query.length >= 2 || typing)) {
    return 0.86 + 0.08 * query.length / word.length;
  }
  final typos = allowedTypos(query.length);
  if (typos > 0 && (query.length - word.length).abs() <= typos) {
    final d = editDistance(query, word, typos);
    if (d <= typos) return 0.82 - 0.08 * d;
  }
  // Typing a long word with a slip: "maphor" → compare with "maphorisa"'s start.
  if (typing && query.length >= 4 && word.length > query.length) {
    if (editDistance(query, word.substring(0, query.length), 1) <= 1) return 0.7;
  }
  if (query.length >= 4 && word.length >= 4 && query[0] == word[0] && (wordSound ?? soundKey(word)) == soundKey(query)) {
    return 0.7;
  }
  return 0;
}

/// 0..1 similarity of two whole strings (1 = same), used for "closest
/// matches" when nothing matches properly.
double similarity(String a, String b) {
  if (a.isEmpty || b.isEmpty) return 0;
  final n = math.max(a.length, b.length);
  return 1 - editDistance(a, b, n) / n;
}
