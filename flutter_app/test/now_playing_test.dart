import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:lulama/audio/player_controller.dart';
import 'package:lulama/core/skins/skin_config.dart';
import 'package:lulama/data/models/track.dart';
import 'package:lulama/data/repositories/library_repository.dart';
import 'package:lulama/data/repositories/settings_repository.dart';
import 'package:lulama/data/sources/art_cache.dart';
import 'package:lulama/data/sources/media_scanner.dart';
import 'package:lulama/features/now_playing/now_playing_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeLibrary extends LibraryNotifier {
  @override
  LibraryState build() => const LibraryState();
}

/// No cover files in tests: every album falls back to the person artwork.
class _NoArt extends ArtCache {
  _NoArt() : super(MediaScanner());
  @override
  bool isKnown(int albumId) => true;
  @override
  String? peek(int albumId) => null;
  @override
  Future<String?> pathFor(Track t) async => null;
}

const _track = Track(
  id: 1,
  uri: 'content://media/1',
  title: 'Afraid (feat. Stixx, Omit ST, TBO & Mashudu)',
  artist: 'Kelvin Momo',
  album: 'Sewe',
  albumId: 7,
  durationMs: 488000,
);

void main() {
  // The reporter's phone: 720×1604 px at density 272 → 423.5×943.5 dp.
  const phone = Size(720, 1604);
  const dpr = 272 / 160;

  for (final layout in NowPlayingLayout.values) {
    testWidgets('Now Playing ${layout.name} lays out on a 424×944 dp phone', (tester) async {
      tester.view.physicalSize = phone;
      tester.view.devicePixelRatio = dpr;
      tester.view.padding = const FakeViewPadding(top: 78);
      tester.view.viewPadding = const FakeViewPadding(top: 78);
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(overrides: [
        prefsProvider.overrideWithValue(prefs),
        libraryProvider.overrideWith(_FakeLibrary.new),
        artCacheProvider.overrideWithValue(_NoArt()),
        queueProvider.overrideWith((ref) => Stream.value(const [_track, _track])),
        queueIndexProvider.overrideWith((ref) => Stream.value(0)),
        positionProvider.overrideWith((ref) => Stream.value(const Duration(seconds: 14))),
        durationProvider.overrideWith((ref) => Stream.value(const Duration(minutes: 8, seconds: 8))),
        playingProvider.overrideWith((ref) => Stream.value(true)),
        shuffleProvider.overrideWith((ref) => Stream.value(false)),
        loopModeProvider.overrideWith((ref) => Stream.value(LoopMode.off)),
      ]);
      addTearDown(container.dispose);
      container.read(settingsProvider.notifier).update((s) => s.copyWith(skin: s.skin.copyWith(player: layout)));

      final errors = <FlutterErrorDetails>[];
      final old = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = old);

      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: NowPlayingScreen()),
      ));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      FlutterError.onError = old;
      for (final e in errors) {
        final s = e.toString();
        if (s.contains('overflowed') || s.contains('error state')) {
          // ignore: avoid_print
          print('=== ${layout.name}\n${s.length > 2500 ? s.substring(0, 2500) : s}');
        }
      }
      expect(errors.map((e) => e.exceptionAsString()).toList(), isEmpty);
      // Visible, not just present: hitTestable() fails when the title is
      // laid out but clipped away (the blank Vinyl Arc bug).
      expect(find.text(_track.title).hitTestable(), findsWidgets);
      expect(find.byTooltip('Player menu').hitTestable(), findsOneWidget);
    });
  }
}
