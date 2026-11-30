const _ones = <String, int>{
  'zero': 0, 'one': 1, 'two': 2, 'three': 3, 'four': 4, 'five': 5,
  'six': 6, 'seven': 7, 'eight': 8, 'nine': 9, 'ten': 10,
  'eleven': 11, 'twelve': 12, 'thirteen': 13, 'fourteen': 14,
  'fifteen': 15, 'sixteen': 16, 'seventeen': 17, 'eighteen': 18,
  'nineteen': 19,
};

const _tens = <String, int>{
  'twenty': 20, 'thirty': 30, 'forty': 40, 'fourty': 40, 'fifty': 50,
  'sixty': 60, 'seventy': 70, 'eighty': 80, 'ninety': 90,
};

/// Words a speech recogniser often returns instead of a lone number.
/// Only used when the whole phrase is that one word ("volume for" is not 4).
const _homophones = <String, int>{'won': 1, 'to': 2, 'too': 2, 'for': 4, 'ate': 8};

/// Parses "50", "fifty", "fifty five", "one hundred", "75%" → int.
/// Returns null when no number is present.
int? parseSpokenNumber(String raw) {
  final clean = raw.toLowerCase().replaceAll(RegExp(r'percent|per cent|%'), ' ').trim();
  final digits = RegExp(r'\b(\d{1,3})\b').firstMatch(clean);
  if (digits != null) return int.parse(digits.group(1)!);
  if (clean.contains('hundred')) return 100;
  if (_homophones.containsKey(clean)) return _homophones[clean];

  var total = 0;
  var found = false;
  for (final w in clean.split(RegExp(r'[\s-]+'))) {
    final v = _tens[w] ?? _ones[w];
    if (v != null) {
      total += v;
      found = true;
    }
  }
  return found ? total : null;
}
