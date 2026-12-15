import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lulama/core/atmosphere/atmosphere_controller.dart';
import 'package:lulama/core/atmosphere/aura_controller.dart';
import 'package:lulama/core/atmosphere/palette_extractor.dart';
import 'package:lulama/features/widgets/widget_sync.dart';
import 'package:lulama/core/theme/aura.dart';
import 'package:lulama/data/repositories/settings_repository.dart';
import 'package:lulama/features/settings/palette_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('palettes', () {
    for (final p in AuraPalette.values) {
      test('${p.label} passes WCAG AA', () {
        final c = AuraColors.palette(p);
        for (final (name, surface) in [('background', c.background), ('card', c.card), ('raised', c.raised)]) {
          expect(contrast(c.text, surface), greaterThanOrEqualTo(4.5), reason: 'text on $name');
          expect(contrast(c.text2, surface), greaterThanOrEqualTo(4.5), reason: 'text2 on $name');
        }
        expect(contrast(c.accent, c.background), greaterThanOrEqualTo(4.5), reason: 'accent on background');
        expect(contrast(c.accent, c.card), greaterThanOrEqualTo(4.5), reason: 'accent on card');
        expect(contrast(c.onAccent, c.accent), greaterThanOrEqualTo(4.5), reason: 'on the accent');
        expect(contrast(c.onPrimary, c.primary), greaterThanOrEqualTo(4.5), reason: 'main button text');
        expect(c.isDark, isTrue);
        expect(c.warm, isNotNull);
      });
    }

    test('Monochrome is first and the fallback for unknown names', () {
      expect(AuraPalette.values.first, AuraPalette.monochrome);
      expect(AuraPalette.byName('nope'), AuraPalette.monochrome);
      expect(AuraPalette.byName(null), AuraPalette.monochrome);
      expect(AuraPalette.byName('meshSky'), AuraPalette.meshSky);
      expect(AuraColors.palette(AuraPalette.violetPeach), AuraColors.violetPeach());
    });

    test('the palette is saved and restored; older settings get Monochrome', () {
      expect(const AppSettings().palette, 'monochrome');
      final s = const AppSettings().copyWith(palette: 'monteAmber');
      expect(AppSettings.fromJson(s.toJson()).palette, 'monteAmber');
      expect(AppSettings.fromJson(const {}).palette, 'monochrome');
      expect(AppSettings.fromJson(const {'palette': 'videoViolet'}).palette, 'monochrome',
          reason: 'the old key always held the old default');
    });

    test('Monochrome uses the brief: black, white and greys only', () {
      final c = AuraColors.palette(AuraPalette.monochrome);
      expect(c.background, const Color(0xFF080808));
      expect(c.card, const Color(0xFF111111));
      expect(c.raised, const Color(0xFF1C1C1C));
      expect(c.hairline, const Color(0xFF292929));
      expect(c.text, const Color(0xFFFFFFFF));
      expect(c.primary, const Color(0xFFFFFFFF));
      for (final x in [c.background, c.card, c.raised, c.text2, c.accent, c.tint, c.warm!]) {
        expect(x.r, closeTo(x.g, 0.001));
        expect(x.g, closeTo(x.b, 0.001));
      }
    });

    test('Theme Studio presets are all there', () {
      expect(AuraPalette.values.map((p) => p.label),
          containsAll(['Monochrome', 'Midnight', 'Graphite', 'Ocean', 'Sunset', 'Forest', 'Video Violet']));
    });

    test('a HEX accent is made readable and saved', () {
      for (final p in AuraPalette.values) {
        for (final hex in [const Color(0xFF1B0033), const Color(0xFFFF5A5F), const Color(0xFFFFFF00)]) {
          final c = AuraColors.palette(p).withAccent(hex);
          expect(contrast(c.accent, c.background), greaterThanOrEqualTo(4.5), reason: '${p.label} $hex');
          expect(contrast(c.accent, c.card), greaterThanOrEqualTo(4.5), reason: '${p.label} $hex');
          expect(contrast(c.onAccent, c.accent), greaterThanOrEqualTo(4.5), reason: '${p.label} $hex');
          expect(contrast(c.onPrimary, c.primary), greaterThanOrEqualTo(4.5), reason: '${p.label} $hex');
        }
      }
      final s = const AppSettings().copyWith(accentHex: '#FF5A5F');
      expect(AppSettings.fromJson(s.toJson()).accentHex, '#FF5A5F');
      expect(const AppSettings().accentHex, '');
    });

    test('covers without colour glow in the palette colour, not the old purple', () {
      final mono = AuraColors.monochrome().tint;
      expect(glowFor(null, fallback: mono), mono);
      expect(glowFor(ArtPalette.fallback, fallback: mono), mono, reason: 'black-and-white art');
      const red = ArtPalette(dominant: Color(0xFFAA2222), vibrant: Color(0xFFE53935), dark: Color(0xFF220000), chromatic: true);
      expect(glowFor(red, fallback: mono), isNot(mono), reason: 'colourful art keeps its own glow');
    });

    test('home-screen widgets use the live palette, not the saved skin', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final c = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs)]);
      addTearDown(c.dispose);
      final s = c.read(settingsProvider);
      final w = widgetColours(s.copyWith(widgetStyle: 'dark'), Colors.black, live: c.read(skinProvider));
      expect(w.accent, Colors.white.toARGB32(), reason: 'Monochrome accent');
    });

    test('the colours provider applies the HEX accent', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final c = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs)]);
      addTearDown(c.dispose);
      expect(c.read(auraColorsProvider), AuraColors.monochrome());
      c.read(settingsProvider.notifier).update((s) => s.copyWith(accentHex: '#FF5A5F'));
      expect(c.read(auraColorsProvider).accent, AuraColors.monochrome().withAccent(const Color(0xFFFF5A5F)).accent);
      expect(c.read(auraColorsProvider).background, AuraColors.monoBlack);
    });
  });

  testWidgets('picking a palette selects it and turns off colour from artwork', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs)]);
    addTearDown(c.dispose);
    c.read(settingsProvider.notifier).update((s) => s.copyWith(colourFromArtwork: true));
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp(
        home: AuraScope(
          colors: AuraColors.palette(AuraPalette.videoViolet),
          child: const Scaffold(body: SingleChildScrollView(child: PalettePicker())),
        ),
      ),
    ));
    expect(tester.takeException(), isNull);
    for (final p in AuraPalette.values) {
      expect(find.text(p.label), findsOneWidget);
    }
    await tester.ensureVisible(find.text('Mesh Sky'));
    await tester.tap(find.text('Mesh Sky'));
    await tester.pumpAndSettle();
    expect(c.read(settingsProvider).palette, 'meshSky');
    expect(c.read(settingsProvider).colourFromArtwork, isFalse);

    // Your own accent: a bad code is refused, a good one saved, Reset clears.
    await tester.ensureVisible(find.text('Apply'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(find.text('Use 6 hex digits, like #FF5A5F.'), findsOneWidget);
    expect(c.read(settingsProvider).accentHex, '');
    await tester.enterText(find.byType(TextField), 'ff5a5f');
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(c.read(settingsProvider).accentHex, '#FF5A5F');
    expect(find.text('#FF5A5F'), findsOneWidget);
    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();
    expect(c.read(settingsProvider).accentHex, '');
    expect(find.text('Reset'), findsNothing);
  });
}
