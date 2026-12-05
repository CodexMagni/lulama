import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lulama/core/widgets/glass.dart';
import 'package:lulama/core/widgets/reduce_effects.dart';
import 'package:lulama/data/repositories/settings_repository.dart';

void main() {
  test('effects are reduced by hand, or with Battery Saver when allowed', () {
    expect(ReduceEffects.decide(setting: false, withSaver: true, saverOn: false), isFalse);
    expect(ReduceEffects.decide(setting: false, withSaver: true, saverOn: true), isTrue);
    expect(ReduceEffects.decide(setting: false, withSaver: false, saverOn: true), isFalse);
    expect(ReduceEffects.decide(setting: true, withSaver: false, saverOn: false), isTrue);
    const d = AppSettings();
    expect(d.reduceEffects, isFalse);
    expect(d.reduceEffectsWithSaver, isTrue);
  });

  testWidgets('glass drops its blur under Reduce effects', (tester) async {
    Future<int> blurs(bool reduced) async {
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: ReduceEffects(reduced: reduced, child: const Glass(child: SizedBox(width: 40, height: 40))),
      ));
      return find.byType(BackdropFilter).evaluate().length;
    }

    expect(await blurs(false), 1);
    expect(await blurs(true), 0);
  });
}
