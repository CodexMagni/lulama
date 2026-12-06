import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lulama/core/theme/aura.dart';
import 'package:lulama/core/theme/icons.dart';
import 'package:lulama/core/widgets/aura_components.dart';
import 'package:lulama/data/models/track.dart';
import 'package:lulama/data/repositories/library_repository.dart';
import 'package:lulama/data/sources/art_cache.dart';
import 'package:lulama/data/sources/media_scanner.dart';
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
  Widget host(Widget child) => ProviderScope(
        overrides: [artCacheProvider.overrideWithValue(_NoArt())],
        child: MaterialApp(
          home: AuraScope(colors: AuraColors.resolve(base: AuraBase.dark), child: Scaffold(body: Center(child: child))),
        ),
      );

  testWidgets('buttons and chips: own node, spoken label, tap action, 48 dp target', (tester) async {
    var taps = 0;
    for (final w in <Widget>[
      AuraIconButton(icon: LI.play, label: 'Play', onTap: () => taps++),
      AuraButton.primary(label: 'Listen', onTap: () => taps++),
      AuraButton.secondary(label: 'Shuffle', onTap: () => taps++),
      AuraChip(label: 'Songs', selected: true, onTap: () => taps++),
    ]) {
      await tester.pumpWidget(host(w));
      final label = switch (w) {
        AuraIconButton(:final label) => label,
        AuraButton(:final label) => label,
        AuraChip(:final label) => label,
        _ => '',
      };
      final node = find.bySemanticsLabel(label);
      expect(node, findsOneWidget, reason: label);
      expect(tester.getSemantics(node), isSemantics(isButton: true, hasTapAction: true), reason: label);
      expect(tester.getSize(node).height, greaterThanOrEqualTo(48), reason: label);
      tester.semantics.tap(find.semantics.byLabel(label));
    }
    expect(taps, 4, reason: 'TalkBack double-tap reaches every one');
  });

  testWidgets('song row reads as one item; its menu button stays separate', (tester) async {
    var tapped = false, menu = false;
    const t = Track(id: 1, uri: 'u', title: 'Ngiyabonga', artist: 'Kelvin Momo', album: 'A', albumId: 1, durationMs: 200000);
    await tester.pumpWidget(host(AuraSongRow(track: t, onTap: () => tapped = true, onMore: () => menu = true, playing: true)));
    final row = find.bySemanticsLabel('Ngiyabonga by Kelvin Momo, playing');
    expect(row, findsOneWidget);
    expect(tester.getSemantics(row), isSemantics(isButton: true, hasTapAction: true, hasLongPressAction: true));
    tester.semantics.tap(find.semantics.byLabel('Ngiyabonga by Kelvin Momo, playing'));
    expect(tapped, isTrue);
    tester.semantics.tap(find.semantics.byLabel('More for Ngiyabonga'));
    expect(menu, isTrue);
    expect(tester.getSize(find.byType(AuraSongRow)).height, AuraSongRow.height);
  });

  testWidgets('album card and artist circle: one spoken label, fit their height at 1.3x text', (tester) async {
    var album = 0, artist = 0;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(host(SizedBox(
      height: AuraAlbumCard.heightFor(156, 1.3),
      child: AuraAlbumCard(cover: null, title: 'Sweet & Dust', subtitle: 'Kelvin Momo · 2023', onTap: () => album++),
    )));
    expect(tester.takeException(), isNull, reason: 'no overflow');
    tester.semantics.tap(find.semantics.byLabel('Album Sweet & Dust, Kelvin Momo · 2023'));
    expect(album, 1);

    await tester.pumpWidget(host(SizedBox(
      height: AuraArtistCircle.heightFor(92, 1.3),
      child: AuraArtistCircle(cover: null, name: 'Mick Man', onTap: () => artist++),
    )));
    expect(tester.takeException(), isNull, reason: 'no overflow');
    tester.semantics.tap(find.semantics.byLabel('Artist Mick Man'));
    expect(artist, 1);
  });

  testWidgets('empty, error and loading states render on small phones', (tester) async {
    tester.view.physicalSize = const Size(320, 480) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(host(const AuraEmptyState(icon: LI.music, title: 'No songs yet', message: 'Add music to your phone.')));
    expect(find.text('No songs yet'), findsOneWidget);
    var retried = false;
    await tester.pumpWidget(host(AuraErrorState(message: 'Could not read the file.', onRetry: () => retried = true)));
    await tester.tap(find.text('Try again'));
    expect(retried, isTrue);
    await tester.pumpWidget(host(const SingleChildScrollView(child: AuraSkeleton(rows: 3))));
    expect(find.bySemanticsLabel('Loading'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
