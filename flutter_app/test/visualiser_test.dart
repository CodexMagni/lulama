import 'package:flutter_test/flutter_test.dart';
import 'package:lulama/core/theme/aura.dart';
import 'package:lulama/data/repositories/settings_repository.dart';
import 'package:lulama/features/now_playing/visualiser.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('levels: same song and time give the same picture, within range, moving over time', () {
    final a = visualiserLevels(42, 3.0, 24);
    expect(a, visualiserLevels(42, 3.0, 24));
    expect(a.length, 24);
    expect(a.every((v) => v >= 0.12 && v <= 1), isTrue);
    expect(visualiserLevels(42, 3.5, 24), isNot(a));
    expect(visualiserLevels(7, 3.0, 24), isNot(a), reason: 'each song has its own pattern');
  });

  test('off by default; unknown names fall back to off', () {
    expect(const AppSettings().visualiser, 'off');
    expect(VisualiserStyle.fromName('bars'), VisualiserStyle.bars);
    expect(VisualiserStyle.fromName('spectrum'), VisualiserStyle.off);
    expect(AppSettings.fromJson(const AppSettings().copyWith(visualiser: 'wave').toJson()).visualiser, 'wave');
  });

  Widget host(Widget v, {bool reduce = false}) => MaterialApp(
        home: AuraScope(colors: AuraColors.resolve(base: AuraBase.dark), reduceMotion: reduce, child: Scaffold(body: Center(child: v))),
      );

  testWidgets('animates only while playing; draws nothing when off', (tester) async {
    await tester.pumpWidget(host(const Visualiser(style: VisualiserStyle.bars, playing: true, seed: 1)));
    expect(tester.binding.hasScheduledFrame, isTrue, reason: 'ticking while playing');
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.binding.hasScheduledFrame, isTrue);

    await tester.pumpWidget(host(const Visualiser(style: VisualiserStyle.bars, playing: false, seed: 1)));
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse, reason: 'paused: no frames, no battery');

    await tester.pumpWidget(host(const Visualiser(style: VisualiserStyle.off, playing: true, seed: 1)));
    await tester.pump();
    expect(find.byType(CustomPaint).evaluate().where((e) => e.findAncestorWidgetOfExactType<Visualiser>() != null), isEmpty);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('reduce motion: still', (tester) async {
    await tester.pumpWidget(host(const Visualiser(style: VisualiserStyle.wave, playing: true, seed: 1), reduce: true));
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('each style paints without errors and is hidden from screen readers', (tester) async {
    for (final s in [VisualiserStyle.bars, VisualiserStyle.wave, VisualiserStyle.dots]) {
      await tester.pumpWidget(host(SizedBox(width: 300, child: Visualiser(style: s, playing: true, seed: 3))));
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.takeException(), isNull, reason: s.name);
      expect(find.descendant(of: find.byType(Visualiser), matching: find.byType(ExcludeSemantics)), findsOneWidget);
    }
    await tester.pumpWidget(const SizedBox());
  });
}
