import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lulama/audio/player_controller.dart';
import 'package:lulama/core/atmosphere/aura_controller.dart';
import 'package:lulama/core/theme/aura.dart';
import 'package:lulama/core/widgets/aura_components.dart';
import 'package:lulama/data/repositories/settings_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> _container({AppSettings? settings}) async {
  SharedPreferences.setMockInitialValues({
    if (settings != null) 'lulama_settings_v1': jsonEncode(settings.toJson()),
  });
  final c = ProviderContainer(overrides: [
    prefsProvider.overrideWithValue(await SharedPreferences.getInstance()),
    currentTrackProvider.overrideWithValue(null),
  ]);
  addTearDown(c.dispose);
  return c;
}

void main() {
  group('Violet + Peach colours', () {
    final vp = AuraColors.violetPeach();

    test('the brand values', () {
      expect(vp.background, const Color(0xFF120A19));
      expect(vp.accent, const Color(0xFFFFBE98), reason: 'Peach Fuzz');
      expect(vp.primary, const Color(0xFFFFF8F4), reason: 'cream buttons');
      expect(vp.onPrimary, const Color(0xFF140B1C));
      expect(vp.warm, AuraColors.peach);
      expect(vp.isDark, isTrue);
    });

    test('every word is readable (WCAG AA 4.5:1)', () {
      for (final (name, surface) in [('background', vp.background), ('card', vp.card), ('raised', vp.raised)]) {
        expect(contrast(vp.text, surface), greaterThanOrEqualTo(4.5), reason: 'text on $name');
        expect(contrast(vp.text2, surface), greaterThanOrEqualTo(4.5), reason: 'text2 on $name');
        expect(contrast(vp.accent, surface), greaterThanOrEqualTo(4.5), reason: 'accent on $name');
      }
      expect(contrast(vp.onPrimary, vp.primary), greaterThanOrEqualTo(4.5), reason: 'cream buttons');
      expect(contrast(vp.onAccent, vp.accent), greaterThanOrEqualTo(4.5), reason: 'on peach');
      final header = Color.alphaBlend(vp.tint.withValues(alpha: headerGlow), vp.background);
      expect(contrast(vp.text2, header), greaterThanOrEqualTo(4.5), reason: 'text2 on the violet glow');
    });

    test('artwork colours keep using the accent for buttons', () {
      final art = AuraColors.resolve(base: AuraBase.dark, artwork: const Color(0xFF2E7D32));
      expect(art.primary, art.accent);
      expect(art.onPrimary, art.onAccent);
      expect(art.warm, isNull);
    });

    test('fading between the two looks is smooth and ends exactly', () {
      final art = AuraColors.resolve(base: AuraBase.dark, artwork: const Color(0xFF2E7D32));
      expect(AuraColors.lerp(art, vp, 1), vp);
      final mid = AuraColors.lerp(art, vp, 0.5);
      expect(mid.primary, Color.lerp(art.primary, vp.primary, 0.5));
      expect(mid.warm, isNotNull);
    });
  });

  group('Colour from artwork setting', () {
    test('on by default (Ambient Glass), saved and restored', () {
      expect(const AppSettings().colourFromArtwork, isTrue);
      final off = const AppSettings().copyWith(colourFromArtwork: false);
      expect(AppSettings.fromJson(off.toJson()).colourFromArtwork, isFalse);
      expect(AppSettings.fromJson(const {}).colourFromArtwork, isTrue, reason: 'older saved settings move to the new default');
    });

    test('off: the chosen palette (Monochrome first); on: the artwork look', () async {
      final c = await _container();
      c.read(settingsProvider.notifier).update((s) => s.copyWith(palette: 'monochrome', colourFromArtwork: false));
      expect(c.read(auraColorsProvider), AuraColors.palette(AuraPalette.monochrome));
      c.read(settingsProvider.notifier).update((s) => s.copyWith(palette: 'violetPeach'));
      expect(c.read(auraColorsProvider), AuraColors.violetPeach());
      c.read(settingsProvider.notifier).update((s) => s.copyWith(colourFromArtwork: true));
      expect(c.read(auraColorsProvider), AuraColors.resolve(base: AuraBase.dark), reason: 'nothing playing: brand fallback');
    });
  });

  group('Cream main buttons', () {
    Widget host(Widget child) => MaterialApp(
          home: AuraScope(colors: AuraColors.violetPeach(), child: Scaffold(body: Center(child: child))),
        );

    Color fillOf(WidgetTester tester, Finder f) {
      final box = tester.widget<Container>(find.descendant(of: f, matching: find.byType(Container)).first);
      return (box.decoration! as BoxDecoration).color!;
    }

    testWidgets('primary button and selected chip are cream with plum text', (tester) async {
      await tester.pumpWidget(host(Column(mainAxisSize: MainAxisSize.min, children: [
        AuraButton.primary(label: 'Continue', onTap: () {}),
        AuraButton.secondary(label: 'Skip', onTap: () {}),
      ])));
      expect(fillOf(tester, find.byType(AuraButton).first), AuraColors.cream);
      expect(tester.widget<Text>(find.text('Continue')).style!.color, AuraColors.plumInk);
      expect(fillOf(tester, find.byType(AuraButton).last), isNot(AuraColors.cream));

      await tester.pumpWidget(host(AuraChip(label: 'Recent', selected: true, onTap: () {})));
      await tester.pump(const Duration(milliseconds: 300));
      final chip = tester.widget<AnimatedContainer>(find.byType(AnimatedContainer));
      expect((chip.decoration! as BoxDecoration).color, AuraColors.cream);
    });
  });
}
