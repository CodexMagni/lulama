import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:lulama/audio/audio_handler.dart';
import 'package:lulama/audio/player_controller.dart';
import 'package:lulama/core/theme/aura.dart';
import 'package:lulama/core/widgets/glass.dart';
import 'package:lulama/core/widgets/reduce_effects.dart';
import 'package:lulama/data/models/track.dart';
import 'package:lulama/data/repositories/library_repository.dart';
import 'package:lulama/data/repositories/settings_repository.dart';
import 'package:lulama/data/sources/art_cache.dart';
import 'package:lulama/data/sources/media_scanner.dart';
import 'package:lulama/features/lyrics/lyrics_screen.dart';
import 'package:lulama/features/now_playing/cover_flow_player.dart';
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

class _FakeHandler extends Fake implements LulamaAudioHandler {
  final skips = <int>[];
  @override
  Future<void> skipToQueueItem(int index) async => skips.add(index);
}

Track _t(int id) => Track(id: id, uri: 'u$id.flac', title: 'Song $id', artist: 'Artist $id', album: 'Album $id', albumId: id, durationMs: 200000);

void main() {
  test('pose: centre flat and full size, neighbours turned 18° at 90 %, far ones fade', () {
    final c = coverFlowPose(0);
    expect(c.angle, 0);
    expect(c.scale, 1);
    expect(c.opacity, 1);
    final right = coverFlowPose(1), left = coverFlowPose(-1);
    expect(right.angle, closeTo(-18 * math.pi / 180, 1e-9));
    expect(left.angle, closeTo(18 * math.pi / 180, 1e-9));
    expect(right.scale, closeTo(0.9, 1e-9));
    expect(right.opacity, 1);
    expect(coverFlowPose(2).opacity, closeTo(0.2, 1e-9));
    expect(coverFlowPose(5).opacity, closeTo(0.2, 1e-9), reason: 'clamped');
  });

  group('carousel', () {
    late _FakeHandler h;
    late StreamController<int> index;

    Future<void> pump(WidgetTester tester, {String? lyrics}) async {
      tester.view.physicalSize = const Size(412, 900) * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      h = _FakeHandler();
      index = StreamController<int>.broadcast();
      addTearDown(index.close);
      final tracks = [_t(1), _t(2), _t(3), _t(4)];
      await tester.pumpWidget(ProviderScope(
        overrides: [
          prefsProvider.overrideWithValue(prefs),
          libraryProvider.overrideWith(_Lib.new),
          artCacheProvider.overrideWithValue(_NoArt()),
          audioHandlerProvider.overrideWithValue(h),
          queueProvider.overrideWith((ref) => Stream.value(tracks)),
          queueIndexProvider.overrideWith((ref) async* {
            yield 1;
            yield* index.stream;
          }),
          positionProvider.overrideWith((ref) => Stream.value(const Duration(seconds: 12))),
          durationProvider.overrideWith((ref) => Stream.value(const Duration(seconds: 200))),
          playingProvider.overrideWith((ref) => Stream.value(false)),
          shuffleProvider.overrideWith((ref) => Stream.value(false)),
          loopModeProvider.overrideWith((ref) => Stream.value(LoopMode.off)),
          lyricsProvider.overrideWith((ref, t) async => lyrics == null ? null : LyricsData(raw: lyrics, source: 'test')),
        ],
        child: MaterialApp(
          home: AuraScope(
            colors: AuraColors.palette(AuraPalette.videoViolet),
            child: Scaffold(body: Builder(builder: (context) => CoverFlowPlayer(track: _t(2), size: MediaQuery.sizeOf(context)))),
          ),
        ),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('shows the playing song in the middle with its format badge and neighbours to tap', (tester) async {
      await pump(tester);
      expect(tester.takeException(), isNull);
      expect(find.bySemanticsLabel(RegExp(r'^Artwork, Song 2')), findsOneWidget);
      expect(find.text('FLAC'), findsOneWidget);
      expect(find.bySemanticsLabel('Play Song 1'), findsOneWidget);
      expect(find.bySemanticsLabel('Play Song 3'), findsOneWidget);
      expect(find.text('From Album 2'), findsOneWidget, reason: 'no lyrics: where it comes from');

      await tester.tap(find.bySemanticsLabel('Play Song 3'));
      await tester.pumpAndSettle();
      expect(h.skips, [2]);
    });

    testWidgets('a drag that settles on the next cover plays it', (tester) async {
      await pump(tester);
      await tester.drag(find.bySemanticsLabel(RegExp(r'^Artwork, Song 2')), const Offset(-200, 0));
      await tester.pumpAndSettle();
      expect(h.skips, [2]);
    });

    testWidgets('follows the player when the song changes', (tester) async {
      await pump(tester);
      index.add(3);
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel(RegExp(r'^Artwork, Song 4')), findsOneWidget);
      expect(h.skips, isEmpty, reason: 'following is not a new request');
    });

    testWidgets('synced lyrics: the pill shows the line being sung', (tester) async {
      await pump(tester, lyrics: '[00:05.00]first line\n[00:10.00]the line now\n[00:20.00]later');
      expect(find.text('the line now'), findsOneWidget);
      expect(find.text('From Album 2'), findsNothing);
    });

    testWidgets('utility pills for EQ, lyrics, sleep and queue', (tester) async {
      await pump(tester);
      for (final l in ['EQ', 'Lyrics', 'Sleep', 'Queue']) {
        expect(find.text(l), findsOneWidget);
      }
    });
  });

  group('liquid glass', () {
    testWidgets('glass gets the diagonal fill and a specular rim; Reduce effects drops the blur', (tester) async {
      Widget host(bool reduce) => MaterialApp(
            home: ReduceEffects(
              reduced: reduce,
              child: const Center(child: Glass(child: SizedBox.square(dimension: 80))),
            ),
          );
      await tester.pumpWidget(host(false));
      final paint = tester.widgetList<CustomPaint>(find.descendant(of: find.byType(Glass), matching: find.byType(CustomPaint)));
      expect(paint.any((p) => p.foregroundPainter is SpecularRimPainter), isTrue);
      final box = tester.widget<DecoratedBox>(find.descendant(of: find.byType(Glass), matching: find.byType(DecoratedBox)).first);
      expect((box.decoration as BoxDecoration).gradient, isA<LinearGradient>());
      expect(find.byType(BackdropFilter), findsOneWidget);
      await tester.pumpWidget(host(true));
      expect(find.byType(BackdropFilter), findsNothing);
    });

    test('the fill is lighter at the corners than in the middle', () {
      const base = Color(0xFF20103A);
      final g = liquidFill(base);
      expect(g.colors.first.computeLuminance(), greaterThan(g.colors[1].computeLuminance()));
      expect(g.colors.last.computeLuminance(), greaterThan(g.colors[1].computeLuminance()));
    });
  });
}
