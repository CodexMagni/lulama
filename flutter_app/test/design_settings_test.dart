import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lulama/audio/player_controller.dart';
import 'package:lulama/core/logic/validators.dart';
import 'package:lulama/core/skins/skin_config.dart';
import 'package:lulama/core/theme/tokens.dart';
import 'package:lulama/core/widgets/atmosphere_background.dart';
import 'package:lulama/core/widgets/glass.dart';
import 'package:lulama/core/widgets/pressable.dart';
import 'package:lulama/data/models/track.dart';
import 'package:lulama/data/repositories/library_repository.dart';
import 'package:lulama/data/repositories/settings_repository.dart';
import 'package:lulama/data/sources/art_cache.dart';
import 'package:lulama/data/sources/media_scanner.dart';
import 'package:lulama/features/settings/settings_screen.dart';
import 'package:lulama/features/settings/settings_section_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Lib extends LibraryNotifier {
  @override
  LibraryState build() => const LibraryState();
}

class _Lists extends PlaylistsNotifier {
  @override
  List<Playlist> build() => const [Playlist(id: 4, name: 'Morning run', trackIds: [])];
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

const _settingsKey = 'lulama_settings_v1';

Future<ProviderContainer> _container(Map<String, Object> stored) async {
  SharedPreferences.setMockInitialValues(stored);
  final prefs = await SharedPreferences.getInstance();
  return _reopen(prefs);
}

/// A new container on the same storage, like the next launch of the app.
ProviderContainer _reopen(SharedPreferences prefs) {
  final c = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs)]);
  addTearDown(c.dispose);
  return c;
}

void main() {
  group('default design: LULAMA Orchid (the VIO cup)', () {
    test('is the default and uses the exact palette', () {
      const s = AppSettings();
      expect(s.skin, orchidSkin);
      expect(skinPresets.first, orchidSkin);
      expect(toHex(s.skin.tone), '#171317');
      expect(toHex(s.skin.glow), '#64165D');
      expect(toHex(s.skin.accent), '#A7E8D7');
      expect(s.skin.onAccent, LulamaTokens.orchidInk, reason: 'dark text on the mint lid');
      expect(s.widgetBg, 0xFF171317);
      expect(s.widgetAccent, 0xFFA7E8D7);
    });

    // Every skin in Design Studio, including the ones from reference palettes.
    for (final s in skinPresets) {
      test('${s.name}: text readable on page, cards, header glow and buttons', () {
        final header = Color.alphaBlend(s.glow.withValues(alpha: 0.58), s.tone);
        for (final bg in [s.tone, s.surface, header]) {
          expect(contrastRatio(LulamaTokens.white, bg), greaterThanOrEqualTo(4.5), reason: 'white on ${toHex(bg)}');
          expect(contrastRatio(LulamaTokens.text2, bg), greaterThanOrEqualTo(4.5), reason: 'grey on ${toHex(bg)}');
        }
        // The far light at full strength sits where the main light has faded
        // to its shoulder (35 %): the brightest spot text can land on there.
        final shoulder = Color.alphaBlend(s.glow.withValues(alpha: 0.58 * 0.35), s.tone);
        final lit = Color.alphaBlend(s.glow2.withValues(alpha: 0.58 * AtmosphereBackground.farLight), shoulder);
        expect(contrastRatio(LulamaTokens.text2, lit), greaterThanOrEqualTo(4.5), reason: 'grey under both lights');
        expect(contrastRatio(s.accent, s.tone), greaterThanOrEqualTo(3), reason: 'accent icons on the page');
        expect(contrastRatio(s.onAccent, s.accent), greaterThanOrEqualTo(4.5), reason: 'button text');
      });
    }

    test('skin names are unique', () {
      final names = [for (final s in skinPresets) s.name];
      expect(names.toSet().length, names.length);
    });

    test('cards on LULAMA Midnight look as they did before', () {
      expect(midnightSkin.surface.toARGB32(), LulamaTokens.card.toARGB32());
    });
  });

  group('one-time move to the default colours', () {
    test('changes colours, keeps layout choices and widget colours the person picked', () {
      final before = const AppSettings().copyWith(
        skin: midnightSkin.copyWith(player: NowPlayingLayout.cinematic, nav: NavStyle.iconsOnly, cornerScale: 0.8),
        widgetBg: 0xFF0B1020,
        widgetAccent: 0xFFFF0000,
      );
      final after = adoptDefaultColours(before);
      expect(after.skin.tone, orchidSkin.tone);
      expect(after.skin.glow, orchidSkin.glow);
      expect(after.skin.accent, orchidSkin.accent);
      expect(after.skin.player, NowPlayingLayout.cinematic);
      expect(after.skin.nav, NavStyle.iconsOnly);
      expect(after.skin.cornerScale, 0.8);
      expect(after.widgetBg, 0xFF171317, reason: 'old default moves');
      expect(after.widgetAccent, 0xFFFF0000, reason: 'own choice stays');
    });

    test('keeps an unsaved custom look; presets are not duplicated', () {
      final custom = midnightSkin.copyWith(name: 'Mine', accent: const Color(0xFFABCDEF));
      final kept = adoptDefaultColours(const AppSettings().copyWith(skin: custom)).savedSkins;
      expect(kept.single.name, 'My previous look');
      expect(kept.single.accent, custom.accent);
      expect(adoptDefaultColours(const AppSettings().copyWith(skin: midnightSkin)).savedSkins, isEmpty);
    });

    test('runs once: a skin picked afterwards survives the next launch', () async {
      final old = const AppSettings().copyWith(skin: midnightSkin, onboarded: true);
      final c = await _container({_settingsKey: jsonEncode(old.toJson())});
      expect(c.read(skinProvider).name, orchidSkin.name);
      expect(c.read(settingsProvider).onboarded, isTrue);
      c.read(settingsProvider.notifier).update((s) => s.copyWith(skin: inkSkin));
      expect(_reopen(c.read(prefsProvider)).read(skinProvider), inkSkin);
    });

    test('people on LULAMA Teal move to Orchid too (once), keeping their layout', () async {
      final old = const AppSettings().copyWith(skin: tealSkin.copyWith(player: NowPlayingLayout.capsule), onboarded: true, widgetBg: 0xFF313838);
      final c = await _container({_settingsKey: jsonEncode(old.toJson()), 'lulama_teal_design_v1': true});
      expect(c.read(skinProvider).accent, orchidSkin.accent);
      expect(c.read(skinProvider).player, NowPlayingLayout.capsule);
      expect(c.read(settingsProvider).widgetBg, 0xFF171317);
    });

    test('fresh install: the first skin picked survives the next launch', () async {
      final c = await _container({});
      expect(c.read(skinProvider), orchidSkin);
      c.read(settingsProvider.notifier).update((s) => s.copyWith(skin: inkSkin));
      expect(_reopen(c.read(prefsProvider)).read(skinProvider), inkSkin);
    });
  });

  testWidgets('labelled buttons can be pressed with TalkBack and keep their own label', (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
      home: ListView(children: [
        Row(children: [
          const Text('Page title'),
          Pressable(onTap: () => taps++, semanticLabel: 'Back', child: const SizedBox.square(dimension: 48)),
        ]),
      ]),
    ));
    final back = find.bySemanticsLabel('Back');
    expect(tester.getSemantics(back), isSemantics(label: 'Back', isButton: true, hasTapAction: true));
    tester.semantics.tap(find.semantics.byLabel('Back'));
    expect(taps, 1);
  });

  group('Settings', () {
    Future<ProviderContainer> pumpSettings(WidgetTester tester, double width, {String at = '/settings'}) async {
      tester.view.physicalSize = Size(width * 2, 1800);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(overrides: [
        prefsProvider.overrideWithValue(prefs),
        libraryProvider.overrideWith(_Lib.new),
        playlistsProvider.overrideWith(_Lists.new),
        artCacheProvider.overrideWithValue(_NoArt()),
        queueProvider.overrideWith((ref) => Stream.value(const [])),
        queueIndexProvider.overrideWith((ref) => Stream.value(0)),
        monthListenProvider.overrideWith((ref) async => const {}),
      ]);
      addTearDown(container.dispose);
      final router = GoRouter(initialLocation: at, routes: [
        GoRoute(path: '/settings', builder: (_, _) => const Scaffold(body: SettingsScreen())),
        GoRoute(
          path: '/settings/:section',
          builder: (_, s) => SettingsSectionScreen(section: SettingsSection.fromName(s.pathParameters['section'])),
        ),
      ]);
      addTearDown(router.dispose);
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ));
      await tester.pumpAndSettle();
      return container;
    }

    for (final width in [320.0, 424.0]) {
      testWidgets('hub opens every category at ${width.toInt()} dp without overflow', (tester) async {
        await pumpSettings(tester, width);
        for (final section in SettingsSection.values) {
          final row = find.text(section.title);
          await tester.scrollUntilVisible(row, 200, scrollable: find.byType(Scrollable).first);
          // Clear of the bottom edge, so the tap lands on the row.
          await tester.ensureVisible(row);
          await tester.pumpAndSettle();
          await tester.tap(row);
          await tester.pumpAndSettle();
          expect(find.byType(SettingsSectionScreen), findsOneWidget, reason: section.name);
          expect(tester.takeException(), isNull, reason: section.name);
          await tester.tap(find.bySemanticsLabel('Back'));
          await tester.pumpAndSettle();
          expect(find.byType(SettingsSectionScreen), findsNothing, reason: section.name);
        }
      });
    }

    testWidgets('controls save: crossfade, notification switch, widget playlist', (tester) async {
      var c = await pumpSettings(tester, 424, at: '/settings/playback');
      await tester.tap(find.text('6 s'));
      await tester.pumpAndSettle();
      expect(c.read(settingsProvider).crossfadeSeconds, 6);

      await tester.pumpWidget(const SizedBox());
      c = await pumpSettings(tester, 424, at: '/settings/notification');
      // TalkBack reads the row once, as a switch it can toggle.
      final row = find.bySemanticsLabel(RegExp(r'^Keep it while paused\nYou can swipe[^\n]*$'));
      expect(row, findsOneWidget);
      expect(tester.getSemantics(row), isSemantics(hasToggledState: true, isToggled: false, hasTapAction: true));
      await tester.tap(find.byType(GlassSwitch));
      await tester.pumpAndSettle();
      expect(c.read(settingsProvider).notificationKeepWhenPaused, isTrue);

      await tester.pumpWidget(const SizedBox());
      c = await pumpSettings(tester, 424, at: '/settings/widgets');
      await tester.tap(find.text('Playlist to show'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Morning run'));
      await tester.pumpAndSettle();
      expect(c.read(settingsProvider).widgetPlaylistId, 4);
    });
  });
}
