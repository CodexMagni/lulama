import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lulama/core/theme/aura.dart';
import 'package:lulama/core/theme/icons.dart';
import 'package:lulama/core/widgets/aura_components.dart';
import 'package:lulama/data/repositories/settings_repository.dart';
import 'package:lulama/features/home/home_controllers.dart';
import 'package:lulama/features/home/home_sections.dart';
import 'package:lulama/features/now_playing/hotspots.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _host(Widget child) => MaterialApp(
      home: AuraScope(colors: AuraColors.violetPeach(), child: Scaffold(body: Center(child: child))),
    );

/// A router with stub pages, to see where a button goes.
Future<GoRouter> _routed(WidgetTester tester, Widget child) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final router = GoRouter(routes: [
    GoRoute(path: '/', builder: (_, _) => AuraScope(colors: AuraColors.violetPeach(), child: Scaffold(body: Center(child: child)))),
    for (final p in ['/search', '/voice', '/sound', '/identity'])
      GoRoute(path: p, builder: (_, _) => Scaffold(body: Text('page $p'))),
  ]);
  await tester.pumpWidget(ProviderScope(
    key: UniqueKey(),
    overrides: [prefsProvider.overrideWithValue(prefs)],
    child: MaterialApp.router(routerConfig: router),
  ));
  return router;
}

void main() {
  testWidgets('editorial headline: one word in serif italics and peach, read as plain text', (tester) async {
    await tester.pumpWidget(_host(EditorialText(lead: 'Up ', accent: 'next', header: true, style: AuraType.display)));
    expect(find.text('Up next'), findsOneWidget);
    final span = tester.widget<Text>(find.text('Up next')).textSpan! as TextSpan;
    final accent = span.children!.whereType<TextSpan>().firstWhere((s) => s.text == 'next');
    expect(accent.style!.fontStyle, FontStyle.italic);
    expect(accent.style!.fontFamily, 'serif');
    expect(accent.style!.color, AuraColors.peach);
    final handle = tester.ensureSemantics();
    expect(tester.getSemantics(find.text('Up next')), matchesSemantics(label: 'Up next', isHeader: true));
    handle.dispose();
  });

  testWidgets('Home filter pills: Recent, Unplayed, Top; the chosen one is cream', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    var tab = HomeTab.recent;
    late StateSetter set;
    await tester.pumpWidget(ProviderScope(
      overrides: [prefsProvider.overrideWithValue(prefs)],
      child: _host(StatefulBuilder(builder: (_, s) {
        set = s;
        return HomeFilterPills(tab: tab, onTab: (t) => set(() => tab = t));
      })),
    ));
    for (final l in ['Recent', 'Unplayed', 'Top']) {
      expect(find.text(l), findsOneWidget);
    }
    await tester.tap(find.text('Top'));
    await tester.pumpAndSettle();
    expect(tab, HomeTab.top);
    expect(tester.widget<Text>(find.text('Top').last).style!.color, AuraColors.plumInk, reason: 'plum text on the cream pill');
  });

  testWidgets('Home search bar opens Search, Voice and the equaliser', (tester) async {
    final handle = tester.ensureSemantics();
    for (final (label, page) in [
      ('Search songs, artists and lyrics', '/search'),
      ('Voice control', '/voice'),
      ('Equaliser', '/sound'),
    ]) {
      await _routed(tester, const SizedBox(width: 380, child: HomeSearchBar()));
      expect(find.bySemanticsLabel(label), findsWidgets, reason: label);
      await tester.tap(switch (page) {
        '/search' => find.text('Search songs, artists, lyrics…'),
        '/voice' => find.byIcon(LI.mic),
        _ => find.byIcon(LI.eq),
      });
      await tester.pumpAndSettle();
      expect(find.text('page $page'), findsOneWidget, reason: label);
    }
    handle.dispose();
  });

  testWidgets('profile orb shows your initial and opens Identity Studio', (tester) async {
    await _routed(tester, Builder(builder: (c) => ProfileOrb(name: 'thandi', onTap: () => GoRouter.of(c).push('/identity'))));
    expect(find.text('T'), findsOneWidget);
    await tester.tap(find.byType(ProfileOrb));
    await tester.pumpAndSettle();
    expect(find.text('page /identity'), findsOneWidget);
  });

  group('Now Playing hotspots', () {
    testWidgets('a small orb stands alone: no buttons crowd it', (tester) async {
      await tester.pumpWidget(_host(SizedBox(
        width: 320,
        child: HotspotRing(diameter: 110, onOpen: (_) {}, child: const SizedBox.square(dimension: 110)),
      )));
      expect(find.byType(HotspotNode), findsNothing);
    });

    for (final width in [320.0, 412.0]) {
      testWidgets('four labelled buttons around the orb, on screen at $width dp', (tester) async {
        tester.view.physicalSize = Size(width, 700);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final handle = tester.ensureSemantics();
        final opened = <String>[];
        await tester.pumpWidget(_host(SizedBox(
          width: width,
          child: HotspotRing(
            diameter: width * 0.62,
            onOpen: opened.add,
            child: SizedBox.square(dimension: width * 0.62, child: const ColoredBox(color: Colors.black, key: Key('orb'))),
          ),
        )));
        expect(tester.takeException(), isNull);
        final orb = tester.getRect(find.byKey(const Key('orb')));
        for (final s in nowPlayingHotspots) {
          final f = find.bySemanticsLabel(s.label);
          expect(f, findsOneWidget, reason: s.label);
          final r = tester.getRect(find.ancestor(of: find.byIcon(s.icon), matching: find.byType(SizedBox)).first);
          expect(r.width, greaterThanOrEqualTo(48), reason: 'touch target');
          expect(r.left, greaterThanOrEqualTo(0));
          expect(r.right, lessThanOrEqualTo(width));
          // The button sits outside the (round) artwork.
          final gap = (tester.getCenter(find.byIcon(s.icon)) - orb.center).distance - orb.width / 2;
          expect(gap, greaterThan(HotspotRing.node / 2 - 4), reason: '${s.label} covers the orb');
          await tester.tap(find.byIcon(s.icon));
          await tester.pump(const Duration(milliseconds: 300));
        }
        expect(opened, ['/sound', '/sleep', '/lock', '/lyrics']);
        handle.dispose();
      });
    }
  });
}
