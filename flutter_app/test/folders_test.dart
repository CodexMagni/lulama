import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lulama/core/logic/folders.dart';
import 'package:lulama/core/theme/aura.dart';
import 'package:lulama/data/models/track.dart';
import 'package:lulama/data/repositories/library_repository.dart';
import 'package:lulama/data/repositories/settings_repository.dart';
import 'package:lulama/data/sources/art_cache.dart';
import 'package:lulama/data/sources/media_scanner.dart';
import 'package:lulama/features/library/folders_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _root = '/storage/emulated/0';

Track _t(int id, String? path, {int no = 0}) =>
    Track(id: id, uri: 'content://media/$id', path: path, title: 'Song $id', artist: 'A', album: 'B', albumId: 1, durationMs: 1000, trackNo: no);

final _tracks = [
  _t(1, '$_root/Music/Amapiano/a.mp3'),
  _t(2, '$_root/Music/Amapiano/Live/b.mp3'),
  _t(3, '$_root/Music/Jazz/c.flac'),
  _t(4, '$_root/Music/top.mp3'),
  _t(5, '$_root/WhatsApp/Audio/voice.opus'),
  _t(6, null),
];

void main() {
  group('rules', () {
    test('folder of a song; within means the folder or below it', () {
      expect(folderOf(_tracks[0]), '$_root/Music/Amapiano');
      expect(folderOf(_tracks[5]), isNull);
      expect(isWithin('/a/b', '/a'), isTrue);
      expect(isWithin('/a', '/a/'), isTrue);
      expect(isWithin('/ab', '/a'), isFalse, reason: 'a name prefix is not a subfolder');
    });

    test('hide a folder (and everything inside it)', () {
      final r = FolderRules(exclude: ['$_root/Music/Amapiano']);
      expect(r.apply(_tracks).map((t) => t.id), [3, 4, 5, 6]);
    });

    test('only some folders; hidden wins inside an included one; unknown folder stays', () {
      final r = FolderRules(include: ['$_root/Music'], exclude: ['$_root/Music/Jazz']);
      expect(r.apply(_tracks).map((t) => t.id), [1, 2, 4, 6]);
      expect(const FolderRules().apply(_tracks), same(_tracks));
    });
  });

  group('browse', () {
    test('starts at the shared root, counts songs at any depth', () {
      final v = browseFolder(_tracks);
      expect(v.dir, _root);
      expect([for (final f in v.folders) (f.name, f.songs)], [('Music', 4), ('WhatsApp', 1)]);
      expect(v.songs, isEmpty);
    });

    test('a folder shows its subfolders and the songs directly in it', () {
      final v = browseFolder(_tracks, '$_root/Music');
      expect([for (final f in v.folders) (f.name, f.songs)], [('Amapiano', 2), ('Jazz', 1)]);
      expect(v.songs.map((t) => t.id), [4]);
    });

    test('songs sort by track number when they have one', () {
      final v = browseFolder([_t(1, '/x/a/1.mp3', no: 2), _t(2, '/x/a/2.mp3', no: 1)], '/x/a');
      expect(v.songs.map((t) => t.id), [2, 1]);
    });

    test('all in one folder: the root is its parent so the folder shows', () {
      expect(commonRoot(['/s/Music', '/s/Music']), '/s');
      expect(commonRoot(['/s/Music/A', '/s/Music/B']), '/s/Music');
      expect(commonRoot([]), '');
    });
  });

  group('screen', () {
    Future<ProviderContainer> pump(WidgetTester tester, Widget child) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final c = ProviderContainer(overrides: [
        prefsProvider.overrideWithValue(prefs),
        libraryProvider.overrideWith(_Lib.new),
        artCacheProvider.overrideWithValue(_NoArt()),
      ]);
      addTearDown(c.dispose);
      await tester.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: MaterialApp(home: AuraScope(colors: AuraColors.resolve(base: AuraBase.dark), child: child)),
      ));
      await tester.pump();
      return c;
    }

    testWidgets('lists folders with counts; Hide puts the folder in the rules, Undo takes it out', (tester) async {
      final c = await pump(tester, const FoldersScreen());
      expect(find.text('Music'), findsOneWidget);
      expect(find.text('4 songs'), findsOneWidget);
      expect(find.bySemanticsLabel('Folder WhatsApp, 1 songs'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('More for folder WhatsApp'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hide this folder'));
      await tester.pumpAndSettle();
      expect(c.read(settingsProvider).excludedFolders, ['$_root/WhatsApp']);
      expect(find.text('WhatsApp hidden. Files are not deleted.'), findsOneWidget);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(c.read(settingsProvider).excludedFolders, isEmpty);
    });

    testWidgets('settings card lists each rule and removes it', (tester) async {
      final c = await pump(tester, const Scaffold(body: FolderRulesCard()));
      c.read(settingsProvider.notifier).update((s) => s.copyWith(excludedFolders: ['$_root/WhatsApp'], includedFolders: ['$_root/Music']));
      await tester.pump();
      expect(find.text('Hidden · $_root/WhatsApp'), findsOneWidget);
      expect(find.text('Only these · $_root/Music'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Remove rule for $_root/WhatsApp'));
      await tester.pump();
      expect(c.read(settingsProvider).excludedFolders, isEmpty);
      expect(c.read(settingsProvider).includedFolders, ['$_root/Music']);
    });
  });
}

class _Lib extends LibraryNotifier {
  @override
  LibraryState build() => LibraryState.from(_tracks);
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
