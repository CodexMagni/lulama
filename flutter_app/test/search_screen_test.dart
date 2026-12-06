import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lulama/audio/player_controller.dart';
import 'package:lulama/core/widgets/glass.dart';
import 'package:lulama/data/models/track.dart';
import 'package:lulama/data/repositories/library_repository.dart';
import 'package:lulama/data/repositories/settings_repository.dart';
import 'package:lulama/data/sources/art_cache.dart';
import 'package:lulama/data/sources/media_scanner.dart';
import 'package:lulama/features/search/lyrics_search_controller.dart';
import 'package:lulama/features/search/search_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Track _t(int id, String title, String artist, String album) =>
    Track(id: id, uri: 'content://media/$id', title: title, artist: artist, album: album, albumId: album.hashCode, durationMs: 200000);

class _Lib extends LibraryNotifier {
  @override
  LibraryState build() => LibraryState.from([
        _t(1, 'Amapiano Mix Vol. 10', 'DJ Maphorisa', 'Sessions'),
        _t(2, 'Afraid', 'Kelvin Momo', 'Sewe'),
        _t(3, 'Volume 11 Intro', 'Somebody', 'Other'),
      ]);
}

class _Lists extends PlaylistsNotifier {
  @override
  List<Playlist> build() => const [Playlist(id: 9, name: 'Gym Mix', trackIds: [1, 2])];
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

void main() {
  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(840, 1800);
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
        queueProvider.overrideWith((ref) => Stream.value(const [])),
        queueIndexProvider.overrideWith((ref) => Stream.value(0)),
        lyricsIndexProvider.overrideWith((ref) async => const {
              2: '[ar:Kelvin Momo]\n[00:12.00]Ngiyabonga for the morning light\n[00:18.50]We dance until the sun goes down',
            }),
      ],
      child: const MaterialApp(home: Scaffold(body: SearchScreen())),
    ));
    await tester.pump();
  }

  Future<void> type(WidgetTester tester, String q) async {
    await tester.enterText(find.byType(TextField), q);
    await tester.pump(const Duration(milliseconds: 200)); // debounce
    await tester.pump();
  }

  testWidgets('typing finds formatted titles, playlists, and offers a correction', (tester) async {
    await pump(tester);

    await type(tester, 'volume 10');
    expect(find.text('Amapiano Mix Vol. 10'), findsOneWidget);
    expect(find.text('Volume 11 Intro'), findsNothing);

    await type(tester, 'gym');
    expect(find.text('Gym Mix'), findsOneWidget);
    expect(find.text('PLAYLISTS'), findsOneWidget);

    // Filter chips: only types with results, and picking one narrows the list.
    await type(tester, 'mix');
    expect(find.widgetWithText(GlassPill, 'All'), findsOneWidget);
    expect(find.widgetWithText(GlassPill, 'Playlists'), findsOneWidget);
    expect(find.widgetWithText(GlassPill, 'Genres'), findsNothing);
    await tester.tap(find.widgetWithText(GlassPill, 'Playlists'));
    await tester.pumpAndSettle();
    expect(find.text('Gym Mix'), findsOneWidget);
    expect(find.text('Amapiano Mix Vol. 10'), findsNothing);
    await tester.tap(find.widgetWithText(GlassPill, 'All'));
    await tester.pumpAndSettle();
    expect(find.text('Amapiano Mix Vol. 10'), findsOneWidget);

    await type(tester, 'kelvim momo');
    expect(find.textContaining('Did you mean'), findsOneWidget);
    await tester.tap(find.textContaining('Did you mean'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isNot('kelvim momo'));
    expect(find.text('Afraid'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('words from saved lyrics find the song and show the line', (tester) async {
    await pump(tester);
    await type(tester, 'until the sun');
    await tester.pump();
    expect(find.text('IN LYRICS'), findsOneWidget);
    expect(find.text('Afraid'), findsOneWidget);
    expect(find.textContaining('We dance until the sun goes down'), findsOneWidget);
    expect(find.text('No matches'), findsNothing, reason: 'a lyric match is a match');

    await type(tester, 'zzzz nothing');
    expect(find.text('IN LYRICS'), findsNothing);
    expect(find.text('No matches'), findsOneWidget);
  });
}
