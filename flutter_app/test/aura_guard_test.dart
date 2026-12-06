import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Source guards for AURA: screens must take their text colours from
/// Aura.of(context) so they follow the artwork and stay readable.
void main() {
  Iterable<File> screens() => [Directory('lib/features'), Directory('lib/core/widgets')]
      .expand((d) => d.listSync(recursive: true))
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'));

  test('no screen uses the old fixed text, hairline or danger colours', () {
    final old = RegExp(r'LulamaTokens\.(text2|text3|hairline|salmon)\b');
    final hits = <String>[
      for (final f in screens())
        for (final (i, line) in f.readAsLinesSync().indexed)
          if (old.hasMatch(line)) '${f.path}:${i + 1}',
    ];
    expect(hits, isEmpty, reason: 'Use Aura.of(context).text2 / text3 / hairline / danger');
  });

  test('screen animations use Aura motion, not loose millisecond values', () {
    // Timers and delays are fine; AnimatedX / animateTo durations are not.
    final loose = RegExp(r'(duration|animateTo\(.*duration): const Duration\(milliseconds: (\d+)\)');
    final hits = <String>[
      for (final f in screens())
        for (final (i, line) in f.readAsLinesSync().indexed)
          if (loose.firstMatch(line) case final m? when int.parse(m.group(2)!) < 600) '${f.path}:${i + 1}',
    ];
    expect(hits, isEmpty, reason: 'Use AuraMotion.fast / normal / slow');
  });
}
