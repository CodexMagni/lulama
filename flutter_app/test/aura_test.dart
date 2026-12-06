import 'package:flutter_test/flutter_test.dart';
import 'package:lulama/core/theme/aura.dart';
import 'package:lulama/core/theme/typography.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  // Artwork colours across the whole wheel, from near-black to near-white.
  final seeds = [
    for (var hue = 0.0; hue < 360; hue += 30)
      for (final l in [0.05, 0.25, 0.5, 0.75, 0.95])
        for (final s in [0.0, 0.5, 1.0]) HSLColor.fromAHSL(1, hue, s, l).toColor(),
  ];

  for (final base in AuraBase.values) {
    test('${base.name}: artwork accent always reads at AA on the page and on cards', () {
      for (final seed in seeds) {
        final c = AuraColors.resolve(base: base, artwork: seed);
        expect(contrast(c.accent, c.background), greaterThanOrEqualTo(4.5), reason: '$seed');
        expect(contrast(c.accent, c.card), greaterThanOrEqualTo(4.5), reason: '$seed');
        expect(contrast(c.onAccent, c.accent), greaterThanOrEqualTo(4.5), reason: '$seed');
      }
    });

    test('${base.name}: text and secondary text read at AA on all three surfaces', () {
      for (final seed in seeds) {
        final c = AuraColors.resolve(base: base, artwork: seed);
        final header = Color.alphaBlend(c.tint.withValues(alpha: headerGlow), c.background);
        for (final surface in [c.background, c.card, c.raised, header]) {
          expect(contrast(c.text, surface), greaterThanOrEqualTo(4.5));
          expect(contrast(c.text2, surface), greaterThanOrEqualTo(4.5));
        }
      }
    });
  }

  test('dark base is near-black, never pure black; the accent keeps the artwork hue', () {
    final c = AuraColors.resolve(base: AuraBase.dark, artwork: const Color(0xFF0A2A80));
    expect(c.background, isNot(const Color(0xFF000000)));
    expect(c.background.computeLuminance(), lessThan(0.02));
    final hue = HSLColor.fromColor(c.accent).hue;
    expect((hue - HSLColor.fromColor(const Color(0xFF0A2A80)).hue).abs(), lessThan(2));
  });

  test('readableOn leaves colours that already pass alone', () {
    const mint = Color(0xFFA7E8D7);
    expect(readableOn(mint, AuraColors.darkBackground), mint);
  });

  test('tokens are the agreed scales', () {
    expect(AuraSpace.all, [4, 8, 12, 16, 24, 32, 48]);
    expect(AuraRadius.all, [8, 16, 28, 999]);
    expect([AuraIcon.small, AuraIcon.large], [20, 24]);
    expect([AuraMotion.fast, AuraMotion.normal, AuraMotion.slow].map((d) => d.inMilliseconds), [150, 250, 450]);
    expect(AuraType.display.fontFamily, 'InterTight');
    expect(AuraType.body.fontFamily, 'Inter');
  });

  test('every text helper lands on the one type scale', () {
    final scale = {for (final t in [AuraType.display, AuraType.title, AuraType.heading, AuraType.body, AuraType.caption]) t.fontSize};
    for (var size = 8.0; size <= 80; size += 0.5) {
      expect(scale, contains(T.body(size).fontSize), reason: 'T.body($size)');
      expect(scale, contains(T.display(size).fontSize), reason: 'T.display($size)');
      expect(scale, contains(T.editorial(size).fontSize), reason: 'T.editorial($size)');
    }
    expect(scale, contains(T.label().fontSize));
    expect(scale, contains(T.tag().fontSize));
  });

  testWidgets('a new song fades the accent over ~600 ms; reduce motion switches at once', (tester) async {
    final red = AuraColors.resolve(base: AuraBase.dark, artwork: const Color(0xFFD02020));
    final blue = AuraColors.resolve(base: AuraBase.dark, artwork: const Color(0xFF2050D0));
    late AuraColors seen;
    Widget app(AuraColors c, {bool reduce = false}) => AuraScope(
          colors: c,
          reduceMotion: reduce,
          child: Builder(builder: (context) {
            seen = Aura.of(context);
            return const SizedBox();
          }),
        );

    await tester.pumpWidget(app(red));
    expect(seen.accent, red.accent);
    await tester.pumpWidget(app(blue));
    await tester.pump(const Duration(milliseconds: 300));
    expect(seen.accent, isNot(red.accent));
    expect(seen.accent, isNot(blue.accent));
    await tester.pump(const Duration(milliseconds: 320));
    expect(seen.accent, blue.accent);

    await tester.pumpWidget(app(red, reduce: true));
    await tester.pump();
    expect(seen.accent, red.accent);
  });
}
