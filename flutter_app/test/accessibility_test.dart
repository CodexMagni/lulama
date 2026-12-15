import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:lulama/audio/audio_handler.dart';
import 'package:lulama/audio/player_controller.dart';
import 'package:lulama/core/theme/aura.dart';
import 'package:lulama/core/widgets/glass.dart';
import 'package:lulama/core/widgets/pressable.dart';
import 'package:lulama/features/home/home_sections.dart';
import 'package:lulama/data/models/track.dart';
import 'package:lulama/data/repositories/library_repository.dart';
import 'package:lulama/data/repositories/settings_repository.dart';
import 'package:lulama/data/sources/art_cache.dart';
import 'package:lulama/data/sources/media_scanner.dart';
import 'package:lulama/features/album/album_artist_screens.dart';
import 'package:lulama/features/equaliser/equaliser_screen.dart';
import 'package:lulama/features/library/library_screen.dart';
import 'package:lulama/features/now_playing/now_playing_screen.dart';
import 'package:lulama/features/playlists/playlists_screen.dart';
import 'package:lulama/features/queue/queue_screen.dart';
import 'package:lulama/features/search/search_screen.dart';
import 'package:lulama/features/settings/settings_screen.dart';
import 'package:lulama/features/sleep_timer/sleep_timer_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Every tappable control on the main screens has a spoken label (TalkBack)
/// and a touch target of at least 48 dp (Android guideline).
final _tracks = [
  for (var i = 1; i <= 6; i++)
    Track(
      id: i,
      uri: 'content://media/$i',
      title: i == 3 ? 'A very long title — with emoji 🎧 and 多语言 text that keeps going and going' : 'Song $i',
      artist: i.isEven ? 'Artist A' : 'Artist B',
      album: i < 4 ? 'First' : 'Second',
      albumId: i < 4 ? 1 : 2,
      durationMs: 180000 + i * 1000,
      trackNo: i,
    ),
];

class _Lib extends LibraryNotifier {
  @override
  LibraryState build() => LibraryState.from(_tracks);
}

class _Lists extends PlaylistsNotifier {
  @override
  List<Playlist> build() => const [Playlist(id: 1, name: 'Morning', trackIds: [1, 2, 3])];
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
  @override
  List<bool> get manual => const [];
  @override
  int? get albumModeId => null;
}

void main() {
  testWidgets('a small labelled pill keeps its look but takes taps in a 48 dp box', (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
      home: Center(child: Pressable(semanticLabel: 'Tiny', onTap: () => taps++, child: const SizedBox(width: 30, height: 20))),
    ));
    expect(tester.getSize(find.byType(SizedBox).last), const Size(30, 20), reason: 'what is drawn is unchanged');
    expect(tester.getSize(find.byType(MinTapTarget)), const Size(48, 48));
    // 20 dp above the centre: outside the 20 dp tall pill, inside the target.
    await tester.tapAt(tester.getCenter(find.byType(MinTapTarget)) - const Offset(0, 20));
    expect(taps, 1);
  });

  testWidgets('the switch uses the palette colour when on (no violet in Monochrome)', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(
      overrides: [prefsProvider.overrideWithValue(prefs)],
      child: MaterialApp(
        home: AuraScope(
          colors: AuraColors.monochrome(),
          child: Center(child: GlassSwitch(value: true, label: 'Fade out', onChanged: (_) {})),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    final box = tester.widget<AnimatedContainer>(find.byType(AnimatedContainer)).decoration! as BoxDecoration;
    expect(box.color, Colors.white);
    expect(box.gradient, isNull);
    expect(tester.getSize(find.byType(MinTapTarget)).height, 48);
  });

  test('the avatar letter is readable in every palette', () {
    for (final p in AuraPalette.values) {
      final a = AuraColors.palette(p);
      final mid = Color.lerp(a.tint, a.warm ?? a.accent, 0.5)!;
      expect(contrast(avatarInk(a), mid), greaterThanOrEqualTo(3), reason: p.label);
    }
  });

  final screens = <String, Widget Function()>{
    'Library': () => const Scaffold(body: LibraryScreen()),
    'Search': () => const Scaffold(body: SearchScreen()),
    'Playlists': () => const Scaffold(body: PlaylistsScreen()),
    'Settings': () => const Scaffold(body: SettingsScreen()),
    'Now Playing': () => const NowPlayingScreen(),
    'Queue': () => const QueueScreen(),
    'Equaliser': () => const EqualiserScreen(),
    'Sleep timer': () => const SleepTimerScreen(),
    'Album': () => const AlbumScreen(albumId: 1),
  };

  for (final e in screens.entries) {
    testWidgets('${e.key}: labelled controls and 48 dp targets', (tester) async {
      tester.view.physicalSize = const Size(412, 915) * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(ProviderScope(
        overrides: [
          prefsProvider.overrideWithValue(prefs),
          libraryProvider.overrideWith(_Lib.new),
          playlistsProvider.overrideWith(_Lists.new),
          artCacheProvider.overrideWithValue(_NoArt()),
          queueProvider.overrideWith((ref) => Stream.value(_tracks)),
          queueIndexProvider.overrideWith((ref) => Stream.value(2)),
          queueManualProvider.overrideWith((ref) => Stream.value(List.filled(_tracks.length, false))),
          queueSourceProvider.overrideWith((ref) => Stream.value('First')),
          audioHandlerProvider.overrideWithValue(_FakeHandler()),
          positionProvider.overrideWith((ref) => Stream.value(const Duration(seconds: 30))),
          durationProvider.overrideWith((ref) => Stream.value(const Duration(minutes: 3))),
          playingProvider.overrideWith((ref) => Stream.value(true)),
          shuffleProvider.overrideWith((ref) => Stream.value(false)),
          loopModeProvider.overrideWith((ref) => Stream.value(LoopMode.off)),
        ],
        child: MaterialApp(home: AuraScope(colors: AuraColors.monochrome(), child: e.value())),
      ));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
      tester.takeException();
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    });
  }
}
