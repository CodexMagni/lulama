import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lulama/audio/player_controller.dart';
import 'package:lulama/core/logic/validators.dart';
import 'package:lulama/core/skins/skin_config.dart';
import 'package:lulama/core/theme/aura.dart';
import 'package:lulama/core/theme/tokens.dart';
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
  group('Aura replaces the fixed designs', () {
    test('the default look is the Ambient Glass player with the Liquid Dock', () async {
      final c = await _container({});
      final skin = c.read(skinProvider);
      final aura = AuraColors.palette(AuraPalette.ambientGlass);
      expect(skin.nav, NavStyle.liquidDock);
      expect(skin.homeCard, HomeCardStyle.glassCard);
      expect(skin.glow2, aura.warm, reason: 'the second light');
      expect(skin.player, NowPlayingLayout.ambientGlass);
      expect(skin.tone, aura.background);
      expect(skin.accent, aura.accent);
      expect(skin.glow, aura.tint);
      expect(contrastRatio(skin.onAccent, skin.accent), greaterThanOrEqualTo(4.5), reason: 'button text');
    });

    test('old saved colours are ignored; layout choices are kept across launches', () async {
      final old = const AppSettings().copyWith(
        skin: defaultLook.copyWith(name: 'Pink Noise', tone: const Color(0xFF14060F), accent: const Color(0xFFF25BAA), player: NowPlayingLayout.capsule),
        onboarded: true,
      );
      final c = await _container({_settingsKey: jsonEncode(old.toJson())});
      expect(c.read(skinProvider).player, NowPlayingLayout.capsule);
      expect(c.read(skinProvider).accent, isNot(const Color(0xFFF25BAA)));
      expect(c.read(skinProvider).tone, AuraColors.ambientCharcoal);
      c.read(settingsProvider.notifier).update((s) => s.copyWith(skin: s.skin.copyWith(nav: NavStyle.orbit)));
      expect(_reopen(c.read(prefsProvider)).read(skinProvider).nav, NavStyle.orbit);
    });

    test('grey text reads on the header glow for any artwork', () {
      for (var hue = 0.0; hue < 360; hue += 20) {
        final aura = AuraColors.resolve(base: AuraBase.dark, artwork: HSLColor.fromAHSL(1, hue, 0.9, 0.5).toColor());
        // The brightest spot behind text: the main light at its strongest.
        final header = Color.alphaBlend(aura.tint.withValues(alpha: 0.58), aura.background);
        expect(contrastRatio(LulamaTokens.text2, header), greaterThanOrEqualTo(4.5), reason: 'hue $hue');
        expect(contrastRatio(LulamaTokens.white, header), greaterThanOrEqualTo(4.5), reason: 'hue $hue');
      }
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
