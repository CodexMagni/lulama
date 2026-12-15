import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:lulama/audio/player_controller.dart';
import 'package:lulama/core/skins/skin_config.dart';
import 'package:lulama/core/atmosphere/color_drift.dart';
import 'package:lulama/core/theme/aura.dart';
import 'package:lulama/data/models/track.dart';
import 'package:lulama/data/repositories/library_repository.dart';
import 'package:lulama/data/repositories/settings_repository.dart';
import 'package:lulama/data/sources/art_cache.dart';
import 'package:lulama/data/sources/media_scanner.dart';
import 'package:lulama/features/now_playing/now_playing_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Lib extends LibraryNotifier {
  @override
  LibraryState build() => const LibraryState();
}

class _NoArt extends ArtCache {
  _NoArt() : super(MediaScanner());
  @override
  bool isKnown(int albumId) => true;
  @override
  String? peek(int albumId) => null;
  @override
  Future<String?> pathFor(Track t) async => null;
}

const _track = Track(id: 1, uri: 'content://media/1', title: 'Afraid', artist: 'Kelvin Momo', album: 'Sewe', albumId: 7, durationMs: 488000);

void main() {
  group('colour drift', () {
    const plum = Color(0xFF8E2C84);
    test('swings the hue a little either way and comes back', () {
      final h0 = HSLColor.fromColor(plum);
      final quarter = HSLColor.fromColor(driftColor(plum, 0.25));
      final threeQ = HSLColor.fromColor(driftColor(plum, 0.75));
      expect((quarter.hue - h0.hue), closeTo(10, 0.6));
      expect((threeQ.hue - h0.hue), closeTo(-10, 0.6));
      expect(quarter.saturation, closeTo(h0.saturation, 0.01), reason: 'only hue moves, so contrast holds');
      expect(quarter.lightness, closeTo(h0.lightness, 0.01));
      expect(driftColor(plum, 1.0).toARGB32(), plum.toARGB32());
    });

    test('greys do not drift; hue wraps around 360', () {
      expect(driftColor(const Color(0xFF808080), 0.25), const Color(0xFF808080));
      final red = HSLColor.fromAHSL(1, 2, 0.8, 0.5).toColor();
      expect(HSLColor.fromColor(driftColor(red, 0.75)).hue, closeTo(352, 0.6));
    });

    Widget host({required bool active, bool reduce = false}) => MaterialApp(
          home: AuraScope(
            colors: AuraColors.resolve(base: AuraBase.dark),
            reduceMotion: reduce,
            child: ColorDrift(
              color: plum,
              active: active,
              step: const Duration(seconds: 6),
              builder: (_, c) => ColoredBox(color: c, child: const SizedBox.expand()),
            ),
          ),
        );
    Color shown(WidgetTester t) => t.widget<ColoredBox>(find.byType(ColoredBox).last).color;

    testWidgets('steps every 6 s while playing; still when paused or with reduce motion', (tester) async {
      await tester.pumpWidget(host(active: true));
      expect(shown(tester), plum);
      await tester.pump(const Duration(seconds: 6));
      expect(shown(tester), isNot(plum));
      expect(tester.binding.hasScheduledFrame, isFalse, reason: 'no frame-by-frame repaint between steps');

      await tester.pumpWidget(host(active: false));
      expect(shown(tester), plum);
      await tester.pump(const Duration(seconds: 12));
      expect(shown(tester), plum);

      await tester.pumpWidget(host(active: true, reduce: true));
      await tester.pump(const Duration(seconds: 12));
      expect(shown(tester), plum);
    });
  });

  for (final (layout, target) in [
    (NowPlayingLayout.orb, 'PLAYING FROM'),
    (NowPlayingLayout.coverFlow, 'Artwork, '),
  ]) {
    testWidgets('long-press on Now Playing (${layout.name}) opens the song actions', (tester) async {
      tester.view.physicalSize = const Size(720, 1604);
      tester.view.devicePixelRatio = 1.7;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final c = ProviderContainer(overrides: [
        prefsProvider.overrideWithValue(prefs),
        libraryProvider.overrideWith(_Lib.new),
        artCacheProvider.overrideWithValue(_NoArt()),
        queueProvider.overrideWith((ref) => Stream.value(const [_track])),
        queueIndexProvider.overrideWith((ref) => Stream.value(0)),
        positionProvider.overrideWith((ref) => Stream.value(const Duration(seconds: 14))),
        durationProvider.overrideWith((ref) => Stream.value(const Duration(minutes: 8))),
        playingProvider.overrideWith((ref) => Stream.value(false)),
        shuffleProvider.overrideWith((ref) => Stream.value(false)),
        loopModeProvider.overrideWith((ref) => Stream.value(LoopMode.off)),
      ]);
      addTearDown(c.dispose);
      c.read(settingsProvider.notifier).update((s) => s.copyWith(skin: s.skin.copyWith(player: layout)));
      await tester.pumpWidget(UncontrolledProviderScope(container: c, child: const MaterialApp(home: NowPlayingScreen())));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.longPress(layout == NowPlayingLayout.orb
          ? find.textContaining(target)
          : find.bySemanticsLabel(RegExp('^$target')));
      await tester.pumpAndSettle();
      for (final a in ['Lyrics', 'Sleep timer', 'Equaliser', 'Add to playlist', 'Go to album', 'Go to artist', 'Share']) {
        expect(find.widgetWithText(ListTile, a), findsOneWidget, reason: a);
      }
    });
  }
}
