import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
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

    test('Video Violet is first and the fallback for unknown names', () {
      expect(AuraPalette.values.first, AuraPalette.videoViolet);
      expect(AuraPalette.byName('nope'), AuraPalette.videoViolet);
      expect(AuraPalette.byName(null), AuraPalette.videoViolet);
      expect(AuraPalette.byName('meshSky'), AuraPalette.meshSky);
      expect(AuraColors.palette(AuraPalette.violetPeach), AuraColors.violetPeach());
    });

    test('the palette is saved and restored; older settings get Video Violet', () {
      expect(const AppSettings().palette, 'videoViolet');
      final s = const AppSettings().copyWith(palette: 'monteAmber');
      expect(AppSettings.fromJson(s.toJson()).palette, 'monteAmber');
      expect(AppSettings.fromJson(const {}).palette, 'videoViolet');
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
    await tester.tap(find.text('Mesh Sky'));
    await tester.pumpAndSettle();
    expect(c.read(settingsProvider).palette, 'meshSky');
    expect(c.read(settingsProvider).colourFromArtwork, isFalse);
  });
}
