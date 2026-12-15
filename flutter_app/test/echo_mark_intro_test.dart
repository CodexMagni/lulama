import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lulama/audio/player_controller.dart';
import 'package:lulama/core/theme/aura.dart';
import 'package:lulama/core/widgets/lulama_logo.dart';
import 'package:lulama/data/repositories/settings_repository.dart';
import 'package:lulama/features/onboarding/splash_onboarding.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _splash(WidgetTester tester, {bool onboarded = false, bool reduce = false}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs)]);
  addTearDown(c.dispose);
  if (onboarded) c.read(settingsProvider.notifier).update((s) => s.copyWith(onboarded: true));
  final router = GoRouter(
    initialLocation: '/splash',
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/welcome', builder: (_, _) => const Text('welcome')),
      GoRoute(path: '/', builder: (_, _) => const Text('home')),
    ],
  );
  await tester.pumpWidget(UncontrolledProviderScope(
    container: c,
    child: MediaQuery(
      data: MediaQueryData(disableAnimations: reduce),
      child: MaterialApp.router(routerConfig: router),
    ),
  ));
}

void main() {
  group('Echo Mark and script', () {
    test('revealPath draws the given share of the length', () {
      final p = LulamaScriptGeometry.letters();
      double len(Path x) => x.computeMetrics().fold(0, (s, m) => s + m.length);
      final total = len(p);
      expect(total, greaterThan(500));
      expect(len(revealPath(p, 0.5)), closeTo(total / 2, 1));
      expect(len(revealPath(p, 0)), 0);
      expect(identical(revealPath(p, 1), p), isTrue);
    });

    test('the mark fits its grid and the bars sit inside the cradle', () {
      final b = EchoMarkGeometry.cradle().getBounds();
      expect(b.left, greaterThanOrEqualTo(0));
      expect(b.right, lessThanOrEqualTo(EchoMarkGeometry.grid));
      expect(b.bottom, lessThanOrEqualTo(EchoMarkGeometry.grid));
      for (var i = 0; i < 3; i++) {
        expect(EchoMarkGeometry.barX[i], inExclusiveRange(b.left, b.right));
        expect(EchoMarkGeometry.barCentreY + EchoMarkGeometry.barHeight[i] / 2, lessThan(b.bottom));
      }
      // The dot floats clear of the cradle stroke.
      final metric = EchoMarkGeometry.cradle().computeMetrics().single;
      var nearest = double.infinity;
      for (var d = 0.0; d <= metric.length; d += 0.5) {
        final pos = metric.getTangentForOffset(d)!.position;
        nearest = nearest < (pos - EchoMarkGeometry.dot).distance ? nearest : (pos - EchoMarkGeometry.dot).distance;
      }
      expect(nearest, greaterThan(EchoMarkGeometry.dotRadius + EchoMarkGeometry.strokeWidth / 2 + 2));
    });

    test('the script fits its grid', () {
      final g = Offset.zero & LulamaScriptGeometry.size;
      for (final p in [LulamaScriptGeometry.letters(), LulamaScriptGeometry.swash()]) {
        final b = p.getBounds();
        expect(g.contains(b.topLeft) && g.contains(b.bottomRight), isTrue, reason: '$b');
      }
    });

    test('the pop goes 1.55 → under → over → 1', () {
      expect(IntroFrame.popScale(0), 1.55);
      expect(IntroFrame.popScale(0.4), closeTo(0.92, 0.001));
      expect(IntroFrame.popScale(0.7), closeTo(1.04, 0.001));
      expect(IntroFrame.popScale(1), 1);
    });
  });

  group('header wordmark', () {
    Future<void> pump(WidgetTester tester, String name) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final c = ProviderContainer(overrides: [
        prefsProvider.overrideWithValue(prefs),
        playingProvider.overrideWith((ref) => Stream.value(false)),
      ]);
      addTearDown(c.dispose);
      c.read(settingsProvider.notifier).update((s) => s.copyWith(appName: name));
      await tester.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          home: AuraScope(colors: AuraColors.palette(AuraPalette.videoViolet), child: const Scaffold(body: Center(child: Wordmark(size: 16, logoHeight: 24)))),
        ),
      ));
      await tester.pump();
    }

    testWidgets('LULAMA is hand-written beside the living mark', (tester) async {
      await pump(tester, 'LULAMA');
      expect(find.byType(LivingEchoMark), findsOneWidget);
      expect(find.byType(LulamaScript), findsOneWidget);
      expect(find.bySemanticsLabel('LULAMA'), findsOneWidget);
    });

    testWidgets('a custom name is typed out', (tester) async {
      await pump(tester, 'Nandi');
      expect(find.byType(LulamaScript), findsNothing);
      expect(find.text('NANDI'), findsOneWidget);
    });
  });

  group('intro', () {
    testWidgets('first launch plays the full 5.4 s, then Welcome', (tester) async {
      await _splash(tester);
      await tester.pump(const Duration(milliseconds: 1000));
      expect(find.byKey(const ValueKey('intro-face')), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 2000));
      expect(find.byKey(const ValueKey('intro-mark')), findsOneWidget);
      expect(find.byKey(const ValueKey('intro-face')), findsNothing, reason: 'folded away');
      expect(find.text('welcome'), findsNothing);
      await tester.pump(const Duration(milliseconds: 2500));
      await tester.pump();
      expect(find.text('welcome'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('later launches are twice as fast and go Home', (tester) async {
      await _splash(tester, onboarded: true);
      await tester.pump(const Duration(milliseconds: 2000));
      expect(find.text('home'), findsNothing);
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pump();
      expect(find.text('home'), findsOneWidget);
    });

    testWidgets('a tap skips it', (tester) async {
      await _splash(tester);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byType(SplashScreen));
      await tester.pumpAndSettle();
      expect(find.text('welcome'), findsOneWidget);
    });

    testWidgets('reduced motion shows the finished logo and leaves in 0.4 s', (tester) async {
      await _splash(tester, reduce: true);
      await tester.pump();
      expect(find.byKey(const ValueKey('intro-mark')), findsOneWidget);
      expect(find.byKey(const ValueKey('intro-face')), findsNothing);
      expect(find.byKey(const ValueKey('intro-script')), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pump();
      expect(find.text('welcome'), findsOneWidget);
    });

    testWidgets('every stage renders without errors on a small phone', (tester) async {
      tester.view.physicalSize = const Size(320, 568) * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      for (final t in [0.0, 0.1, 0.17, 0.3, 0.4, 0.6, 0.8, 0.95, 1.0]) {
        await tester.pumpWidget(MaterialApp(home: Scaffold(body: IntroFrame(t: t, colors: AuraColors.palette(AuraPalette.videoViolet)))));
        expect(tester.takeException(), isNull, reason: 't=$t');
      }
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: IntroFrame(t: 1, colors: AuraColors.violetPeach(), name: 'NANDI'))));
      expect(find.text('NANDI'), findsOneWidget);
    });
  });
}
