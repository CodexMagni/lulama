import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lulama/audio/player_controller.dart';
import 'package:lulama/core/logic/listening_insights.dart';
import 'package:lulama/core/theme/aura.dart';
import 'package:lulama/data/models/play_event.dart';
import 'package:lulama/data/models/track.dart';
import 'package:lulama/data/repositories/library_repository.dart';
import 'package:lulama/data/sources/art_cache.dart';
import 'package:lulama/data/sources/media_scanner.dart';
import 'package:lulama/features/insights/insight_sections.dart';
import 'package:lulama/features/insights/insights_controller.dart';
import 'package:lulama/features/insights/recap_screen.dart';
import 'package:lulama/features/insights/stats_screen.dart';
import 'package:material_ui/material_ui.dart';

final _tracks = [
  for (var i = 1; i <= 8; i++)
    Track(id: i, uri: 'u$i', title: 'Song $i', artist: i.isEven ? 'Sjava' : 'Kelvin Momo', album: 'Album ${i % 3}', albumId: i % 3, durationMs: 200000),
];

class _Lib extends LibraryNotifier {
  @override
  LibraryState build() => LibraryState(tracks: _tracks, byId: {for (final t in _tracks) t.id: t}, loaded: true);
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

PlayEvent _p(int id, DateTime at, {int ms = 200000}) =>
    PlayEvent(trackId: id, startedMs: at.millisecondsSinceEpoch, listenedMs: ms, completed: ms >= 160000);

final _now = DateTime(2026, 12, 6, 7, 30); // Sunday morning

/// A year of listening: mornings, a skip, and plays on 6 December 2025.
final _history = [
  for (var d = 0; d < 30; d++) _p(1 + d % 6, DateTime(2026, 11, 1 + d, 7)),
  _p(7, DateTime(2026, 12, 1, 23), ms: 8000),
  _p(3, DateTime(2025, 12, 6, 8)),
  _p(5, DateTime(2025, 12, 6, 9)),
];

void main() {
  Widget host(Widget child, {List<PlayEvent>? history}) => ProviderScope(
        key: UniqueKey(),
        overrides: [
          libraryProvider.overrideWith(_Lib.new),
          artCacheProvider.overrideWithValue(_NoArt()),
          insightsNowProvider.overrideWithValue(() => _now),
          currentTrackProvider.overrideWithValue(null),
          playsBetweenProvider.overrideWithValue((from, to) async => [
                for (final e in history ?? _history)
                  if (e.startedMs >= from && e.startedMs < to) e,
              ]),
        ],
        child: MaterialApp(
          home: AuraScope(colors: AuraColors.resolve(base: AuraBase.dark), child: Scaffold(body: child)),
        ),
      );

  testWidgets('stats: empty history explains itself', (tester) async {
    await tester.pumpWidget(host(const StatsScreen(), history: const []));
    await tester.pumpAndSettle();
    expect(find.text('Nothing to count yet'), findsOneWidget);
  });

  testWidgets('stats: numbers, charts and top songs; period chips change the range', (tester) async {
    await tester.pumpWidget(host(const StatsScreen()));
    await tester.pumpAndSettle();
    // This month (December 2026): only the skip on 1 December.
    expect(find.bySemanticsLabel('1 play'), findsOneWidget);
    expect(find.bySemanticsLabel('100% skipped'), findsOneWidget);

    await tester.tap(find.text('This year'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('31 plays'), findsOneWidget);
    expect(find.textContaining('Most around 7 am'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Minutes by hour of day\. 7 am 90 min')), findsOneWidget,
        reason: 'screen readers get the chart as text');
    await tester.scrollUntilVisible(find.text('Top songs'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('Top songs'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('stats offers the recap once there is enough listening', (tester) async {
    await tester.pumpWidget(host(const StatsScreen()));
    await tester.pumpAndSettle();
    expect(recapYear(_now), 2026);
    expect(find.text('Your 2026 recap'), findsOneWidget);
  });

  testWidgets('recap: story cards in order, share button, not-enough state', (tester) async {
    tester.view.physicalSize = const Size(360, 740) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(host(const RecapScreen(year: 2026)));
    await tester.pumpAndSettle();
    expect(find.text('YOUR 2026 IN MUSIC'), findsOneWidget);
    expect(find.text('100 minutes'), findsOneWidget, reason: '30 full plays of 200 s + an 8 s skip');
    expect(find.bySemanticsLabel('Share this card as a picture'), findsOneWidget);
    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('YOUR SONG OF THE YEAR'), findsOneWidget);
    expect(find.bySemanticsLabel('Card 2 of 6'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(host(const RecapScreen(year: 2025)));
    await tester.pumpAndSettle();
    expect(find.text('Not enough listening yet'), findsOneWidget);
  });

  test('recap cards leave out what has nothing to say', () {
    final r = recapFor(2026, [for (var i = 0; i < 20; i++) _p(1, DateTime(2026, 1, 1 + i))], {for (final t in _tracks) t.id: t})!;
    final cards = recapCards(r);
    expect(cards.map((c) => c.kicker), ['Your 2026 in music', 'Your song of the year', 'Your top artists', 'Album you lived in', 'When you listened', 'New to you']);
    expect(cards[2].lines, isEmpty, reason: 'one artist only');
  });

  testWidgets('Home: morning mix first at 7:30, hidden without enough songs', (tester) async {
    await tester.pumpWidget(host(const SingleChildScrollView(child: MoodShelf())));
    await tester.pumpAndSettle();
    expect(find.text('Mixes for you'), findsOneWidget);
    final first = tester.getTopLeft(find.text('Morning')).dx;
    expect(find.text('6 songs'), findsWidgets);
    expect(find.text('Late night'), findsNothing, reason: 'a single skipped late play is not a mix');
    expect(first, lessThan(100), reason: 'the mood for now comes first');

    await tester.pumpWidget(host(const MoodShelf(), history: [_p(1, DateTime(2026, 11, 1, 7))]));
    await tester.pumpAndSettle();
    expect(find.text('Mixes for you'), findsNothing);
  });

  testWidgets('Home: On this day shows last year\'s songs, or nothing', (tester) async {
    await tester.pumpWidget(host(const SingleChildScrollView(child: OnThisDaySection())));
    await tester.pumpAndSettle();
    expect(find.text('On this day'), findsOneWidget);
    expect(find.text('A year ago today'), findsOneWidget);
    expect(find.text('Song 3'), findsOneWidget);
    expect(find.text('Song 5'), findsOneWidget);

    await tester.pumpWidget(host(const OnThisDaySection(), history: const []));
    await tester.pumpAndSettle();
    expect(find.text('On this day'), findsNothing);
  });
}
