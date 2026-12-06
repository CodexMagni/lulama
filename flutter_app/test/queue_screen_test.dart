import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:lulama/audio/audio_handler.dart';
import 'package:lulama/audio/player_controller.dart';
import 'package:lulama/core/theme/aura.dart';
import 'package:lulama/data/models/track.dart';
import 'package:lulama/data/repositories/library_repository.dart';
import 'package:lulama/data/repositories/settings_repository.dart';
import 'package:lulama/data/sources/art_cache.dart';
import 'package:lulama/data/sources/media_scanner.dart';
import 'package:lulama/features/queue/queue_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoArt extends ArtCache {
  _NoArt() : super(MediaScanner());
  @override
  bool isKnown(int albumId) => true;
  @override
  String? peek(int albumId) => null;
  @override
  Future<String?> pathFor(Track t) async => null;
}

class _Lib extends LibraryNotifier {
  @override
  LibraryState build() => const LibraryState();
}

/// Records what the queue screen asks the player to do.
class _FakeHandler extends Fake implements LulamaAudioHandler {
  _FakeHandler(this.manual);
  @override
  final List<bool> manual;
  final calls = <String>[];

  @override
  Future<void> removeAt(int at) async => calls.add('remove $at');
  @override
  Future<void> insertAt(int at, Track t, {required bool manual}) async => calls.add('insert $at ${t.id} manual=$manual');
  @override
  Future<void> skipToQueueItem(int index) async => calls.add('skip $index');
  @override
  Future<void> clearUpNext() async => calls.add('clear');
  @override
  Future<void> setShuffle(bool on) async => calls.add('shuffle $on');
  @override
  Future<void> cycleRepeat() async => calls.add('repeat');
}

Track _t(int id) => Track(id: id, uri: 'u$id', title: 'Song $id', artist: 'Artist $id', album: 'Album', albumId: 1, durationMs: 180000);

void main() {
  // Played 1–5, playing 6, Playing next 99 (by hand), then 7 and 8 from the album.
  final tracks = [_t(1), _t(2), _t(3), _t(4), _t(5), _t(6), _t(99), _t(7), _t(8)];
  final manual = [false, false, false, false, false, false, true, false, false];

  Future<_FakeHandler> pump(WidgetTester tester, {Size size = const Size(400, 860)}) async {
    tester.view.physicalSize = size * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final h = _FakeHandler(manual);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        libraryProvider.overrideWith(_Lib.new),
        artCacheProvider.overrideWithValue(_NoArt()),
        audioHandlerProvider.overrideWithValue(h),
        queueProvider.overrideWith((ref) => Stream.value(tracks)),
        queueIndexProvider.overrideWith((ref) => Stream.value(5)),
        queueManualProvider.overrideWith((ref) => Stream.value(manual)),
        queueSourceProvider.overrideWith((ref) => Stream.value('Kid Cudi')),
        positionProvider.overrideWith((ref) => Stream.value(const Duration(seconds: 60))),
        durationProvider.overrideWith((ref) => Stream.value(const Duration(minutes: 3))),
        shuffleProvider.overrideWith((ref) => Stream.value(false)),
        loopModeProvider.overrideWith((ref) => Stream.value(LoopMode.off)),
      ],
      child: MaterialApp(
        home: AuraScope(colors: AuraColors.resolve(base: AuraBase.dark), child: const QueueScreen()),
      ),
    ));
    await tester.pumpAndSettle();
    return h;
  }

  testWidgets('timeline: played history, now playing, Playing next and the source', (tester) async {
    await pump(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('NOW PLAYING'), findsOneWidget);
    expect(find.text('Song 6'), findsOneWidget);
    expect(find.text('Playing next'), findsOneWidget);
    expect(find.text('From Kid Cudi'), findsOneWidget);
    // 3 to come; 2 min left of this song + 3 × 3 min.
    expect(find.text('3 songs · 11 min left'), findsOneWidget);

    // Only the last 3 played show, newest nearest the playing song.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 2000));
    await tester.pumpAndSettle();
    expect(find.text('Played'), findsOneWidget);
    expect(find.text('Song 1'), findsNothing);
    expect(find.text('Song 3'), findsOneWidget);
    expect(find.text('2 earlier'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Song 5')).dy, greaterThan(tester.getTopLeft(find.text('Song 3')).dy));

    await tester.tap(find.text('Show all history'));
    await tester.pumpAndSettle();
    expect(find.text('Song 1'), findsOneWidget);
  });

  testWidgets('opens scrolled to the playing song; "Now playing" brings it back', (tester) async {
    await pump(tester, size: const Size(360, 480));
    expect(find.text('NOW PLAYING').hitTestable(), findsOneWidget);
    expect(find.widgetWithText(Semantics, 'Now playing'), findsNothing);

    // Scroll up through the whole history, past the playing song.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 3000));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show all history'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 3000));
    await tester.pumpAndSettle();
    expect(find.text('NOW PLAYING').hitTestable(), findsNothing);
    final jump = find.bySemanticsLabel('Now playing');
    expect(jump, findsOneWidget);
    await tester.tap(jump);
    await tester.pumpAndSettle();
    expect(find.text('NOW PLAYING').hitTestable(), findsOneWidget);
  });

  testWidgets('tap a played song to hear it again', (tester) async {
    final h = await pump(tester);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 2000));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Song 4'));
    expect(h.calls.last, 'skip 3');
  });

  testWidgets('swipe away a Playing-next song, then Undo puts it back as Playing next', (tester) async {
    final h = await pump(tester);
    await tester.drag(find.text('Song 99'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(h.calls.last, 'remove 6');
    expect(find.text('Removed Song 99'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pump();
    expect(h.calls.last, 'insert 6 99 manual=true');
  });

  testWidgets('shuffle, repeat and clear sit at the bottom with spoken labels', (tester) async {
    final h = await pump(tester);
    for (final label in ['Shuffle off', 'Repeat off', 'Clear upcoming', 'Save queue as playlist']) {
      final f = find.bySemanticsLabel(label);
      expect(f, findsOneWidget, reason: label);
      expect(tester.getCenter(f).dy, greaterThan(860 * 0.85), reason: '$label within thumb reach');
      expect(tester.getSize(f).height, greaterThanOrEqualTo(48), reason: '$label target');
    }
    await tester.tap(find.bySemanticsLabel('Shuffle off'));
    await tester.tap(find.bySemanticsLabel('Repeat off'));
    await tester.tap(find.bySemanticsLabel('Clear upcoming'));
    expect(h.calls, ['shuffle true', 'repeat', 'clear']);
  });
}
