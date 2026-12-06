import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:lulama/audio/player_controller.dart';
import 'package:lulama/core/theme/aura.dart';
import 'package:lulama/data/repositories/settings_repository.dart';
import 'package:lulama/features/now_playing/player_controls.dart';
import 'package:lulama/features/sleep_timer/sleep_timer_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Layout on small phones (320 x 568 dp) and in landscape: no overflow, and
/// the transport controls keep usable touch targets.
void main() {
  Future<Widget> host(Widget child) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    return ProviderScope(
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        shuffleProvider.overrideWith((ref) => Stream.value(false)),
        loopModeProvider.overrideWith((ref) => Stream.value(LoopMode.off)),
        playingProvider.overrideWith((ref) => Stream.value(false)),
      ],
      child: MaterialApp(home: AuraScope(colors: AuraColors.resolve(base: AuraBase.dark), child: child)),
    );
  }

  void size(WidgetTester tester, Size s) {
    tester.view.physicalSize = s * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
  }

  for (final (name, s) in [('small phone', Size(320, 568)), ('landscape', Size(800, 360))]) {
    testWidgets('sleep timer fits on a $name and Start stays reachable', (tester) async {
      size(tester, s);
      await tester.pumpWidget(await host(const SleepTimerScreen()));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull, reason: 'no overflow');
      await tester.scrollUntilVisible(find.text('Start timer'), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text('Start timer').hitTestable(), findsOneWidget);
      expect(find.text('End of song'), findsOneWidget, reason: 'option label is shown in full');
    });
  }

  testWidgets('transport row fits 272 dp and keeps ~48 dp targets', (tester) async {
    size(tester, const Size(320, 568));
    await tester.pumpWidget(await host(const Scaffold(body: Center(child: SizedBox(width: 272, child: TransportRow(playSize: 68))))));
    await tester.pump();
    expect(tester.takeException(), isNull, reason: 'no overflow');
    final shuffle = tester.getSize(find.bySemanticsLabel('Shuffle off'));
    expect(shuffle.width, greaterThanOrEqualTo(46), reason: 'scaled only slightly');
    expect(tester.getRect(find.byType(TransportRow)).width, lessThanOrEqualTo(272));
  });
}
