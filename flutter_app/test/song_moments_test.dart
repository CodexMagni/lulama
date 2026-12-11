import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lulama/audio/audio_handler.dart';
import 'package:lulama/audio/player_controller.dart';
import 'package:lulama/core/logic/ab_loop.dart';
import 'package:lulama/core/theme/aura.dart';
import 'package:lulama/core/widgets/glass_progress_bar.dart';
import 'package:lulama/data/models/track.dart';
import 'package:lulama/data/repositories/library_repository.dart';
import 'package:lulama/data/repositories/settings_repository.dart';
import 'package:lulama/data/repositories/song_moments.dart';
import 'package:lulama/features/now_playing/song_moments_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _s = Duration(seconds: 1);

class _Lib extends LibraryNotifier {
  @override
  LibraryState build() => const LibraryState();
}

class _FakeHandler extends Fake implements LulamaAudioHandler {
  final calls = <String>[];
  @override
  Future<void> seek(Duration position) async => calls.add('seek ${position.inSeconds}');
  @override
  void tapAbLoop() => calls.add('ab');
}

Track _t(int id) => Track(id: id, uri: 'u$id', title: 'Song $id', artist: 'Artist', album: 'Album', albumId: 1, durationMs: 180000);

void main() {
  group('A–B loop', () {
    test('tap sets A, then B, then stops', () {
      var l = AbLoop.none;
      expect(l.active, isFalse);
      l = l.tap(_s * 10);
      expect(l.waitingForB, isTrue);
      expect(l.a, _s * 10);
      l = l.tap(_s * 25);
      expect(l.active, isTrue);
      expect(l.b, _s * 25);
      expect(l.tap(_s * 30), AbLoop.none);
    });

    test('B before or right after A moves A instead', () {
      final l = AbLoop.none.tap(_s * 40);
      expect(l.tap(_s * 20), const AbLoop(a: Duration(seconds: 20)));
      expect(l.tap(_s * 40 + const Duration(milliseconds: 500)).active, isFalse);
    });

    test('jumps back to A only at or after B', () {
      final l = const AbLoop(a: Duration(seconds: 10), b: Duration(seconds: 20));
      expect(l.jumpFrom(_s * 15), isNull);
      expect(l.jumpFrom(_s * 20), _s * 10);
      expect(l.jumpFrom(_s * 90), _s * 10);
      expect(const AbLoop(a: Duration(seconds: 10)).jumpFrom(_s * 90), isNull);
      expect(AbLoop.none.jumpFrom(_s * 90), isNull);
    });

    test('labels say what the next tap does', () {
      expect(AbLoop.none.label, 'A–B loop · set A here');
      expect(const AbLoop(a: Duration(seconds: 62)).label, 'A–B loop · set B here (A 1:02)');
      expect(const AbLoop(a: Duration(seconds: 62), b: Duration(seconds: 90)).label, 'Stop A–B loop (1:02–1:30)');
    });
  });

  group('song moments store', () {
    test('pins sort, replace a pin within 2 s, trim labels and cap the count', () {
      var l = SongMomentsStore.withPin(const [], _s * 100, '  the bridge  ');
      l = SongMomentsStore.withPin(l, _s * 30, '');
      expect(l, const [SongMoment(30000), SongMoment(100000, 'the bridge')]);
      l = SongMomentsStore.withPin(l, _s * 31, 'intro');
      expect(l, const [SongMoment(31000, 'intro'), SongMoment(100000, 'the bridge')]);
      expect(SongMomentsStore.withPin(const [], _s, 'x' * 99).single.label.length, SongMomentsStore.maxLabel);
      expect(SongMomentsStore.withPin(const [], -_s, '').single.ms, 0);

      var many = <SongMoment>[];
      for (var i = 0; i < 20; i++) {
        many = SongMomentsStore.withPin(many, _s * (i * 10), '');
      }
      expect(many.length, SongMomentsStore.maxPerSong);
      expect(many.last.ms, 190000, reason: 'the newest pin always stays');
    });

    test('saved on the phone and read back; bad data is ignored', () async {
      SharedPreferences.setMockInitialValues({
        SongMomentsStore.key: '{"7":[{"ms":5000,"l":"a"},{"ms":-1},"junk"],"x":[{"ms":1}],"8":[]}',
      });
      final prefs = await SharedPreferences.getInstance();
      final c = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs)]);
      addTearDown(c.dispose);
      expect(c.read(songMomentsProvider), {7: const [SongMoment(5000, 'a')]});

      final n = c.read(songMomentsProvider.notifier);
      n.pin(9, _s * 42, label: 'drop');
      n.rename(7, const SongMoment(5000, 'a'), ' intro ');
      expect(n.forSong(7), const [SongMoment(5000, 'intro')]);

      final again = SongMomentsStore(prefs).read();
      expect(again[9], const [SongMoment(42000, 'drop')]);
      expect(again[7], const [SongMoment(5000, 'intro')]);

      n.remove(7, const SongMoment(5000, 'intro'));
      n.remove(9, const SongMoment(42000, 'drop'));
      expect(c.read(songMomentsProvider), isEmpty);
      expect(prefs.getString(SongMomentsStore.key), isNull);
    });

    test('keeps at most keepSongs songs, dropping the oldest pinned', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final c = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs)]);
      addTearDown(c.dispose);
      final n = c.read(songMomentsProvider.notifier);
      for (var i = 0; i <= SongMomentsStore.keepSongs; i++) {
        n.pin(i, _s);
      }
      final all = c.read(songMomentsProvider);
      expect(all.length, SongMomentsStore.keepSongs);
      expect(all.containsKey(0), isFalse);
      expect(all.containsKey(SongMomentsStore.keepSongs), isTrue);
    });
  });

  testWidgets('seek bar draws moment dots and the loop band', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: AuraScope(
        colors: AuraColors.violetPeach(),
        child: Center(
          child: SizedBox(
            width: 300,
            child: SeekBar(
              position: _s * 30,
              duration: _s * 300,
              accent: AuraColors.peach,
              onSeek: (_) {},
              marks: const [Duration(seconds: 60), Duration(seconds: 150)],
              loopFrom: _s * 60,
              loopTo: _s * 120,
            ),
          ),
        ),
      ),
    ));
    expect(tester.takeException(), isNull);
    final bar = tester.getTopLeft(find.byType(SeekBar)).dx;
    expect(tester.getTopLeft(find.byKey(const ValueKey('seek-mark-60000'))).dx - bar, closeTo(60 - 4, 0.5));
    expect(tester.getTopLeft(find.byKey(const ValueKey('seek-mark-150000'))).dx - bar, closeTo(150 - 4, 0.5));
    final band = tester.getRect(find.byKey(const ValueKey('seek-loop')));
    expect(band.left - bar, closeTo(60, 0.5));
    expect(band.width, closeTo(60, 0.5));
  });

  testWidgets('moments sheet pins, jumps, removes and sets the loop', (tester) async {
    tester.view.physicalSize = const Size(400, 860) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final h = _FakeHandler();
    final loop = StreamController<AbLoop>();
    addTearDown(loop.close);
    late WidgetRef r;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        libraryProvider.overrideWith(_Lib.new),
        audioHandlerProvider.overrideWithValue(h),
        queueProvider.overrideWith((ref) => Stream.value([_t(5)])),
        queueIndexProvider.overrideWith((ref) => Stream.value(0)),
        positionProvider.overrideWith((ref) => Stream.value(const Duration(seconds: 102))),
        abLoopProvider.overrideWith((ref) => loop.stream),
      ],
      child: MaterialApp(
        home: AuraScope(
          colors: AuraColors.violetPeach(),
          child: Consumer(builder: (context, ref, _) {
            r = ref;
            return Scaffold(body: Center(child: TextButton(onPressed: () => showSongMomentsSheet(context), child: const Text('open'))));
          }),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('No moments in this song yet.'), findsOneWidget);
    expect(find.text('A–B loop · set A here'), findsOneWidget);

    await tester.tap(find.text('Pin this moment · 1:42'));
    await tester.pumpAndSettle();
    expect(r.read(songMomentsProvider)[5], const [SongMoment(102000)]);
    expect(find.byKey(const ValueKey('moment-102000')), findsOneWidget);

    await tester.tap(find.text('Moment'));
    expect(h.calls, contains('seek 102'));

    await tester.tap(find.text('A–B loop · set A here'));
    expect(h.calls, contains('ab'));
    loop.add(const AbLoop(a: Duration(seconds: 62)));
    await tester.pumpAndSettle();
    expect(find.text('A–B loop · set B here (A 1:02)'), findsOneWidget);

    await tester.tap(find.byTooltip('Remove moment 1:42'));
    await tester.pumpAndSettle();
    expect(r.read(songMomentsProvider), isEmpty);
    expect(find.text('No moments in this song yet.'), findsOneWidget);
  });
}
