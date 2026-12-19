import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lulama/audio/player_controller.dart';
import 'package:lulama/core/skins/skin_config.dart';
import 'package:lulama/core/theme/tokens.dart';
import 'package:lulama/core/widgets/arc_seek_bar.dart';
import 'package:lulama/core/widgets/common.dart';
import 'package:lulama/core/widgets/ui_scale.dart';
import 'package:lulama/data/repositories/settings_repository.dart';
import 'package:lulama/features/design_studio/design_studio_screen.dart';
import 'package:lulama/features/identity_studio/identity_studio_screen.dart';
import 'package:lulama/features/onboarding/splash_onboarding.dart';
import 'package:lulama/features/shell/app_shell.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<List<Override>> _overrides() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  return [
    prefsProvider.overrideWithValue(prefs),
    queueProvider.overrideWith((ref) => Stream.value(const [])),
    queueIndexProvider.overrideWith((ref) => Stream.value(0)),
  ];
}

Widget _host(Widget child, List<Override> o) => ProviderScope(
  overrides: o,
  child: MaterialApp(home: child),
);

void main() {
  group('ArcSeekBar', () {
    test('maps canvas angles along the 200° → −20° arc', () {
      expect(ArcSeekBar.fractionForAngle(200), 0);
      expect(ArcSeekBar.fractionForAngle(90), closeTo(0.5, 0.001)); // bottom
      expect(ArcSeekBar.fractionForAngle(-20), closeTo(1, 0.001));
      // In the top gap: snaps to the nearer end.
      expect(ArcSeekBar.fractionForAngle(-60), 1);
      expect(ArcSeekBar.fractionForAngle(-150), 0);
    });

    testWidgets('tapping the bottom of the arc seeks to the middle', (
      tester,
    ) async {
      Duration? sought;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: ArcSeekBar(
                radius: 100,
                progress: 0.1,
                duration: const Duration(minutes: 4),
                accent: LulamaTokens.lime,
                onSeek: (d) => sought = d,
              ),
            ),
          ),
        ),
      );
      final center = tester.getCenter(find.byType(ArcSeekBar));
      await tester.tapAt(center + const Offset(0, 100));
      await tester.pump();
      expect(sought, isNotNull);
      expect(sought!.inSeconds, closeTo(120, 3));
    });
  });

  for (final nav in [NavStyle.liquidDock, NavStyle.glassPill, NavStyle.orbit]) {
    for (final width in [320.0, 412.0]) {
      testWidgets(
        'GlassNav (${nav.name}) animates between tabs without overflow at ${width.toInt()} dp',
        (tester) async {
          tester.view.physicalSize = Size(width * 2.6, 2400);
          tester.view.devicePixelRatio = 2.6;
          addTearDown(tester.view.reset);
          var index = 0;
          await tester.pumpWidget(
            _host(
              Scaffold(
                body: Align(
                  alignment: Alignment.bottomCenter,
                  child: StatefulBuilder(
                    builder: (context, set) => Padding(
                      padding: const EdgeInsets.all(16),
                      child: GlassNav(
                        index: index,
                        onTap: (i) => set(() => index = i),
                      ),
                    ),
                  ),
                ),
              ),
              [
                ...await _overrides(),
                skinProvider.overrideWithValue(defaultLook.copyWith(nav: nav)),
              ],
            ),
          );
          await tester.pump();
          for (final label in [
            'Settings tab',
            'Library tab',
            'Search tab',
            'Home tab',
          ]) {
            await tester.tap(find.bySemanticsLabel(RegExp('^$label')));
            // Step through the spring frame by frame, interrupting mid-way once.
            for (var f = 0; f < 8; f++) {
              await tester.pump(const Duration(milliseconds: 30));
            }
            expect(tester.takeException(), isNull);
          }
          await tester.pumpAndSettle();
          if (nav == NavStyle.orbit) {
            // Orbit is icons only; the name is there for screen readers.
            expect(find.bySemanticsLabel('Home tab, selected'), findsOneWidget);
          } else {
            expect(find.text('Home'), findsOneWidget);
          }
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'UiScale shrinks the interface and taps still hit their buttons',
    (tester) async {
      tester.view.physicalSize = const Size(720, 1604);
      tester.view.devicePixelRatio = 1.7;
      tester.view.padding = const FakeViewPadding(top: 78);
      addTearDown(tester.view.reset);
      var tapped = 0;
      late Size seenSize;
      late EdgeInsets seenPadding;
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => UiScale(scale: 0.8, child: child!),
          home: Builder(
            builder: (context) {
              seenSize = MediaQuery.sizeOf(context);
              seenPadding = MediaQuery.paddingOf(context);
              return Scaffold(
                body: Align(
                  alignment: Alignment.bottomRight,
                  child: SizedBox(
                    width: 100,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: () => tapped++,
                      child: const Text('Go'),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      );
      final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
      expect(seenSize.width, closeTo(screen.width / 0.8, 0.01));
      expect(seenPadding.top, closeTo(78 / 1.7 / 0.8, 0.01));
      // Drawn at 80 %: 100 dp-wide button now covers 80 dp on screen.
      final b = find.byType(ElevatedButton);
      expect(
        (tester.getBottomRight(b) - tester.getTopLeft(b)).dx,
        closeTo(80, 0.5),
      );
      await tester.tap(find.text('Go'));
      expect(tapped, 1);
    },
  );

  testWidgets('Sheets opened from a tab sit above the floating nav', (
    tester,
  ) async {
    // Same shape as the app: a tab's own Navigator under a floating bar.
    final o = await _overrides();
    late BuildContext tabContext;
    await tester.pumpWidget(
      _host(
        Stack(
          children: [
            Navigator(
              onGenerateRoute: (_) => MaterialPageRoute(
                builder: (ctx) {
                  tabContext = ctx;
                  return const Scaffold();
                },
              ),
            ),
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 200,
              child: ColoredBox(color: Colors.red, child: Text('NAV')),
            ),
          ],
        ),
        o,
      ),
    );
    showLulamaSheet<void>(
      tabContext,
      builder: (_) => const Column(
        mainAxisSize: MainAxisSize.min,
        children: [SizedBox(height: 300), Text('Last action')],
      ),
    );
    await tester.pumpAndSettle();
    // The bottom item must receive taps, not the bar drawn over it.
    expect(find.text('Last action').hitTestable(), findsOneWidget);
  });

  testWidgets('Splash plays its animation then leaves', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final router = GoRouter(
      initialLocation: '/splash',
      routes: [
        GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
        GoRoute(path: '/welcome', builder: (_, _) => const Text('welcome')),
        GoRoute(path: '/', builder: (_, _) => const Text('home')),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [prefsProvider.overrideWithValue(prefs)],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pump(const Duration(milliseconds: 2500));
    expect(find.text('welcome'), findsNothing); // first launch: the full 5.4 s intro
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(milliseconds: 3000));
    await tester.pump();
    expect(find.text('welcome'), findsOneWidget);
  });

  testWidgets('Identity Studio counter and 15-letter limit', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _host(const IdentityStudioScreen(), await _overrides()),
    );
    await tester.pump();
    expect(find.text('6 / 15'), findsOneWidget); // "LULAMA"
    final field = find.byType(TextField).first;
    await tester.enterText(field, 'Phathutshedzo');
    await tester.pump();
    expect(find.text('13 / 15'), findsOneWidget);
    await tester.enterText(field, 'ABCDEFGHIJKLMNOP'); // 16 letters
    await tester.pump();
    expect(find.text('15 / 15'), findsOneWidget);
    await tester.enterText(field, '   ');
    await tester.pump();
    expect(find.text("The name can't be empty."), findsOneWidget);
  });

  testWidgets('Design Studio applies layout choices live', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    final o = await _overrides();
    late WidgetRef captured;
    await tester.pumpWidget(
      _host(
        Consumer(
          builder: (context, ref, _) {
            captured = ref;
            return const DesignStudioScreen();
          },
        ),
        o,
      ),
    );
    await tester.pump();
    expect(find.text('LULAMA Orchid'), findsNothing, reason: 'no colour designs any more');
    await tester.tap(find.text('Capsule'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.scrollUntilVisible(find.text('Icons only'), 200, scrollable: find.byType(Scrollable).first);
    // Lift it clear of the floating "Use this design" button.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -160));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Icons only'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Use this design'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(captured.read(skinProvider).player, NowPlayingLayout.capsule);
    expect(captured.read(skinProvider).nav, NavStyle.iconsOnly);
    await tester.pump(const Duration(seconds: 3)); // let the toast finish
  });
}
