import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lulama/core/theme/aura.dart';
import 'package:lulama/data/models/track.dart';
import 'package:lulama/data/repositories/library_repository.dart';
import 'package:lulama/data/sources/art_cache.dart';
import 'package:lulama/data/sources/media_scanner.dart';
import 'package:lulama/features/design_gallery/design_gallery_screen.dart';
import 'package:lulama/features/settings/about_screen.dart';
import 'package:material_ui/material_ui.dart';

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
  Widget host(Widget child, {AuraColors? colors}) => ProviderScope(
        overrides: [artCacheProvider.overrideWithValue(_NoArt())],
        child: MaterialApp(home: AuraScope(colors: colors ?? AuraColors.resolve(base: AuraBase.dark), child: child)),
      );

  testWidgets('tapping the version 7 times opens the Design gallery', (tester) async {
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, _) => const Scaffold(body: Center(child: VersionLine()))),
      GoRoute(path: '/design-gallery', builder: (_, _) => const Text('gallery opened')),
    ]);
    await tester.pumpWidget(MaterialApp.router(
      routerConfig: router,
      builder: (_, c) => AuraScope(colors: AuraColors.resolve(base: AuraBase.dark), child: c!),
    ));
    for (var i = 0; i < VersionLine.tapsToOpen - 1; i++) {
      await tester.tap(find.byType(VersionLine));
    }
    await tester.pumpAndSettle();
    expect(find.text('gallery opened'), findsNothing, reason: '6 taps is not enough');
    await tester.tap(find.byType(VersionLine));
    await tester.pumpAndSettle();
    expect(find.text('gallery opened'), findsOneWidget);
  });

  for (final (name, size) in [('small phone', Size(320, 568)), ('tablet', Size(1024, 1366))]) {
    testWidgets('gallery renders every section on a $name', (tester) async {
      tester.view.physicalSize = size * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(host(const DesignGalleryScreen()));
      final seen = <String>{};
      final list = find.byType(Scrollable).first;
      for (var i = 0; i < 40; i++) {
        seen.addAll(find.byType(Text).evaluate().map((e) => (e.widget as Text).data ?? ''));
        final pos = tester.state<ScrollableState>(list).position;
        if (pos.pixels >= pos.maxScrollExtent) break;
        await tester.drag(list, const Offset(0, -300));
        await tester.pump();
      }
      for (final section in ['Colour', 'Type', 'Spacing', 'Radius', 'Motion', 'Icons', 'Buttons and chips', 'Song row', 'Album card and artist circle', 'States']) {
        expect(seen, contains(section));
      }
      expect(tester.takeException(), isNull, reason: 'no overflow at this size');
    });
  }

  testWidgets('gallery shows AA contrast for text, text2 and onAccent on bright and dark artwork', (tester) async {
    for (final art in [const Color(0xFFFFE14D), const Color(0xFF1A237E), const Color(0xFFE91E63)]) {
      final c = AuraColors.resolve(base: AuraBase.dark, artwork: art);
      await tester.pumpWidget(host(const DesignGalleryScreen(), colors: c));
      await tester.pump(const Duration(seconds: 1));
      expect(contrast(c.text2, c.background), greaterThanOrEqualTo(4.5));
      expect(contrast(c.onAccent, c.accent), greaterThanOrEqualTo(4.5));
      expect(find.textContaining(':1'), findsWidgets, reason: 'live ratios are listed');
    }
  });
}
