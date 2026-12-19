// ignore_for_file: invalid_use_of_visible_for_testing_member, avoid_print
// Renders the main screens at a real phone size with the real fonts and
// writes PNGs to build/audit/, for checking sizes by eye.
//
//   flutter test test_audit/screens_audit_test.dart
//
// Not part of the normal suite (it lives outside test/).
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lulama/app/app.dart' show lulamaTheme;
import 'package:lulama/core/atmosphere/aura_controller.dart';
import 'package:lulama/core/theme/aura.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:lulama/audio/audio_handler.dart';
import 'package:lulama/audio/player_controller.dart';
import 'package:lulama/data/models/play_event.dart';
import 'package:lulama/data/models/track.dart';
import 'package:lulama/features/design_gallery/design_gallery_screen.dart';
import 'package:lulama/features/insights/insights_controller.dart';
import 'package:lulama/features/insights/recap_screen.dart';
import 'package:lulama/features/insights/stats_screen.dart';
import 'package:lulama/data/repositories/library_repository.dart';
import 'package:lulama/data/repositories/settings_repository.dart';
import 'package:lulama/data/sources/art_cache.dart';
import 'package:lulama/data/sources/media_scanner.dart';
import 'package:lulama/features/album/album_artist_screens.dart';
import 'package:lulama/features/album/album_booklet_screen.dart';
import 'package:lulama/features/design_studio/design_studio_screen.dart';
import 'package:lulama/features/discover/discover_screen.dart';
import 'package:lulama/features/identity_studio/identity_studio_screen.dart';
import 'package:lulama/features/lock_mode/lock_mode_screen.dart';
import 'package:lulama/features/lyrics/lyrics_screen.dart';
import 'package:lulama/features/motion_studio/motion_studio_screen.dart';
import 'package:lulama/features/onboarding/splash_onboarding.dart';
import 'package:lulama/features/sleep_timer/sleep_timer_screen.dart';
import 'package:lulama/features/voice/voice_screen.dart';
import 'package:lulama/features/equaliser/equaliser_screen.dart';
import 'package:lulama/features/home/home_screen.dart';
import 'package:lulama/features/library/library_screen.dart';
import 'package:lulama/features/now_playing/now_playing_screen.dart';
import 'package:lulama/features/permissions/permissions_screen.dart';
import 'package:lulama/features/playlists/playlists_screen.dart';
import 'package:lulama/features/queue/queue_screen.dart';
import 'package:lulama/features/search/search_screen.dart';
import 'package:lulama/features/settings/settings_screen.dart';
import 'package:lulama/features/settings/settings_section_screen.dart';
import 'package:lulama/features/shell/app_shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _tracks = [
  for (final (i, t, a, al) in [
    (1, 'East Wave', 'Mick Man, MlindoTee', 'Dreams'),
    (2, 'Ingress', 'Mick Man, Tsebebe Moroke', 'Dreams'),
    (3, 'Strings', 'Mick Man', 'Dreams'),
    (4, 'BORN FOR BASS (feat. Yumbs)', 'Mick Man', 'Dreams'),
    (5, 'Gintsa Feel (feat. Tshego De Deejay)', 'Mick Man, Snqobzin', 'Dreams'),
    (6, 'Pure Heart', 'Mick Man, Sam Deep', 'Dreams'),
    (7, 'MAVIS', 'De Mthuda, Sam Deep', 'Noise'),
    (8, 'High Hills', 'De Mthuda, Spumante', 'Noise'),
    (9, 'Afraid (feat. Stixx, Omit ST, TBO & Mashudu)', 'Kelvin Momo', 'Sewe'),
    (10, 'Mnandi (feat. Silas Africa)', 'Maero & Djy Biza', 'The Musical Experience'),
  ])
    Track(
      id: i,
      uri: 'content://media/$i',
      title: t,
      artist: a,
      album: al,
      albumId: al.hashCode,
      durationMs: 200000 + i * 17000,
      trackNo: i,
    ),
];

class _Lib extends LibraryNotifier {
  @override
  LibraryState build() => LibraryState.from(_tracks);
}

class _Lists extends PlaylistsNotifier {
  @override
  List<Playlist> build() => const [Playlist(id: 1, name: 'Morning Run', trackIds: [1, 2, 3, 6, 9, 10])];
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

Future<void> _loadFonts() async {
  Future<void> load(String family, String path) async {
    final l = FontLoader(family)..addFont(Future.value(ByteData.sublistView(File(path).readAsBytesSync())));
    await l.load();
  }

  await load('Inter', 'assets/fonts/Inter.ttf');
  await load('InterTight', 'assets/fonts/InterTight.ttf');
  // Stands in for Android's own serif (the italic headline accents).
  const serif = 'C:/Windows/Fonts/georgiai.ttf';
  if (File(serif).existsSync()) await load('serif', serif);
  final pub = Platform.environment['PUB_CACHE'] ?? '${Platform.environment['LOCALAPPDATA']}/Pub/Cache';
  final icons = Directory('$pub/hosted/pub.dev').listSync().whereType<Directory>().where((d) => d.path.contains('cupertino_icons-')).last;
  await load('packages/cupertino_icons/CupertinoIcons', '${icons.path}/assets/CupertinoIcons.ttf');
}

/// Stands in for the phone's audio player (screens only read it here).
class _FakeHandler extends Fake implements LulamaAudioHandler {
  @override
  List<bool> get manual => const [];
  @override
  int? get albumModeId => null;
}

void main() {
  setUpAll(_loadFonts);

  final screens = <String, Widget Function()>{
    'home': () => const _Tab(child: HomeScreen()),
    'library': () => const _Tab(child: LibraryScreen()),
    'playlists': () => const _Tab(child: PlaylistsScreen()),
    'search': () => const _Tab(child: SearchScreen()),
    'settings': () => const _Tab(child: SettingsScreen()),
    for (final s in SettingsSection.values) 'settings_${s.name}': () => SettingsSectionScreen(section: s),
    'now_playing': () => const NowPlayingScreen(),
    'queue': () => const QueueScreen(),
    'equaliser': () => const EqualiserScreen(),
    'permissions': () => const PermissionsScreen(),
    'onboarding': () => const OnboardingScreen(),
    'voice': () => const VoiceScreen(),
    'sleep': () => const SleepTimerScreen(),
    'lyrics': () => const LyricsScreen(),
    'album': () => AlbumScreen(albumId: 'Dreams'.hashCode),
    'artist': () => const ArtistScreen(name: 'Kelvin Momo'),
    'playlist': () => const PlaylistDetailScreen(id: 1),
    'collection': () => const CollectionScreen(kind: 'added'),
    'discover': () => const DiscoverScreen(),
    'lock': () => const LockModeScreen(),
    'design_studio': () => const DesignStudioScreen(),
    'identity': () => const IdentityStudioScreen(),
    'motion_studio': () => const MotionStudioScreen(),
    'booklet': () => AlbumBookletScreen(albumId: 'Dreams'.hashCode),
    'stats': () => const StatsScreen(),
    'recap': () => RecapScreen(year: DateTime.now().year),
    'design_gallery': () => const DesignGalleryScreen(),
  };

  for (final e in screens.entries) {
    testWidgets('audit ${e.key}', (tester) async {
      // AUDIT_SIZE=small | landscape | tablet (default: a 424x944 dp phone).
      final (size, dpr, top, bottom) = switch (Platform.environment['AUDIT_SIZE']) {
        'small' => (const Size(640, 1136), 2.0, 40.0, 0.0),
        'landscape' => (const Size(1604, 720), 1.7, 0.0, 0.0),
        'tablet' => (const Size(1600, 2560), 2.0, 48.0, 32.0),
        _ => (const Size(720, 1604), 1.7, 78.0, 40.0),
      };
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = dpr;
      tester.view.padding = FakeViewPadding(top: top, bottom: bottom);
      tester.view.viewPadding = FakeViewPadding(top: top, bottom: bottom);
      addTearDown(tester.view.reset);
      // AUDIT_PALETTE=crispLight renders the light look.
      final palette = Platform.environment['AUDIT_PALETTE'];
      SharedPreferences.setMockInitialValues({
        if (palette != null) 'lulama_settings_v1': jsonEncode({'palette3': palette}),
      });
      final prefs = await SharedPreferences.getInstance();
      final key = GlobalKey();
      final old = FlutterError.onError;
      FlutterError.onError = (d) {
        final first = d.exceptionAsString().split('\n').first;
        final creator = d.toString().split('\n').where((l) => l.contains('/lib/')).take(2);
        final ours = [...creator, ...d.stack.toString().split('\n').where((l) => l.contains('lulama')).take(6)].join('\n');
        print('FLUTTER ERROR in ${e.key}: $first\n$ours');
      };
      addTearDown(() => FlutterError.onError = old);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          prefsProvider.overrideWithValue(prefs),
          libraryProvider.overrideWith(_Lib.new),
          playlistsProvider.overrideWith(_Lists.new),
          artCacheProvider.overrideWithValue(_NoArt()),
          queueProvider.overrideWith((ref) => Stream.value(_tracks)),
          queueIndexProvider.overrideWith((ref) => Stream.value(8)),
          queueManualProvider.overrideWith((ref) => Stream.value([for (var i = 0; i < _tracks.length; i++) i == 9])),
          queueSourceProvider.overrideWith((ref) => Stream.value('Sewe')),
          audioHandlerProvider.overrideWithValue(_FakeHandler()),
          playsBetweenProvider.overrideWithValue((from, to) async {
            final now = DateTime.now();
            return [
              for (var d = 0; d < 60; d++)
                for (final h in [7, 13, 21])
                  if ((d + h) % 3 != 0)
                    PlayEvent(
                      trackId: _tracks[(d * 3 + h) % _tracks.length].id,
                      startedMs: now.subtract(Duration(days: d, hours: now.hour - h)).millisecondsSinceEpoch,
                      listenedMs: h == 21 ? 15000 : 200000,
                      completed: h != 21,
                    ),
            ].where((e) => e.startedMs >= from && e.startedMs < to).toList();
          }),
          positionProvider.overrideWith((ref) => Stream.value(const Duration(seconds: 74))),
          durationProvider.overrideWith((ref) => Stream.value(const Duration(minutes: 8, seconds: 8))),
          playingProvider.overrideWith((ref) => Stream.value(true)),
          shuffleProvider.overrideWith((ref) => Stream.value(false)),
          loopModeProvider.overrideWith((ref) => Stream.value(LoopMode.off)),
        ],
        child: RepaintBoundary(
          key: key,
          child: Consumer(
            builder: (context, ref, _) {
              final aura = ref.watch(auraColorsProvider);
              return MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: lulamaTheme(aura, ref.watch(skinProvider), ambient: ref.watch(auraPaletteProvider).ambient),
                builder: (context, child) => AuraScope(colors: aura, child: child ?? const SizedBox()),
                home: e.value(),
              );
            },
          ),
        ),
      ));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
      // Image decodes finish in real time, not fake time: let them land.
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
        await tester.pump(const Duration(milliseconds: 150));
      }
      // Errors from fakes (DB etc.) must not stop the picture; log them.
      final ex = tester.takeException();
      if (ex != null) {
        print('EXCEPTION in ${e.key}: $ex');
      }
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final img = await boundary.toImage(pixelRatio: dpr);
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        final size = Platform.environment['AUDIT_SIZE'];
        final suffix = '${size == null ? '' : '_$size'}${palette == null ? '' : '_$palette'}';
        final out = File('build/audit/${e.key}$suffix.png')..createSync(recursive: true);
        out.writeAsBytesSync(png!.buffer.asUint8List());
      });
    });
  }
}

/// A tab page with the floating mini player + nav, like the real shell.
class _Tab extends StatelessWidget {
  const _Tab({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Scaffold(
        extendBody: true,
        body: Stack(children: [
          Positioned.fill(child: child),
          Positioned(
            left: 16,
            right: 16,
            bottom: MediaQuery.paddingOf(context).bottom + 12,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Padding(padding: EdgeInsets.only(bottom: 10), child: MiniPlayer()),
              GlassNav(index: 0, onTap: (_) {}),
            ]),
          ),
        ]),
      );
}
