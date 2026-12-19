import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lulama/core/theme/icons.dart';
import 'package:lulama/core/theme/aura.dart';
import 'package:lulama/core/widgets/like_button.dart';
import 'package:material_ui/material_ui.dart';

class _Host extends StatefulWidget {
  const _Host({this.reduce = false});
  final bool reduce;
  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  var liked = false;
  @override
  Widget build(BuildContext context) => MaterialApp(
        home: AuraScope(
          colors: AuraColors.resolve(base: AuraBase.dark),
          reduceMotion: widget.reduce,
          child: Scaffold(body: Center(child: AuraLikeButton(liked: liked, what: 'Afraid', onToggle: () => setState(() => liked = !liked)))),
        ),
      );
}

bool burst(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.descendant(of: find.byType(AuraLikeButton), matching: find.byType(CustomPaint)))
    .any((p) => p.painter != null);

void main() {
  final haptics = <String>[];
  setUp(() {
    haptics.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') haptics.add('${call.arguments}');
      return null;
    });
  });

  testWidgets('liking pops and bursts with a firm haptic; unliking is quiet', (tester) async {
    await tester.pumpWidget(const _Host());
    final node = find.bySemanticsLabel('Like Afraid');
    expect(tester.getSemantics(node), isSemantics(isButton: true, hasToggledState: true, isToggled: false, hasTapAction: true));
    expect(tester.getSize(node).width, greaterThanOrEqualTo(48));

    await tester.tap(find.byType(AuraLikeButton));
    await tester.pump();
    await tester.pump(AuraLikeButton.duration ~/ 3);
    final scale = tester.widget<Transform>(find.descendant(of: find.byType(AuraLikeButton), matching: find.byType(Transform))).transform.getMaxScaleOnAxis();
    expect(scale, greaterThan(1.05), reason: 'mid-pop the heart is bigger');
    expect(burst(tester), isTrue);
    await tester.pumpAndSettle();
    expect(find.byIcon(LI.heartFill), findsOneWidget);
    expect(tester.getSemantics(find.bySemanticsLabel('Unlike Afraid')), isSemantics(isButton: true, hasToggledState: true, isToggled: true, hasTapAction: true));
    expect(haptics, ['HapticFeedbackType.mediumImpact']);

    await tester.tap(find.byType(AuraLikeButton));
    await tester.pump();
    expect(haptics.last, 'HapticFeedbackType.lightImpact');
    expect(burst(tester), isFalse, reason: 'no burst on unlike');
  });

  testWidgets('reduce motion: the heart just changes', (tester) async {
    await tester.pumpWidget(const _Host(reduce: true));
    await tester.tap(find.byType(AuraLikeButton));
    await tester.pump();
    expect(find.byIcon(LI.heartFill), findsOneWidget);
    await tester.pump(AuraLikeButton.duration ~/ 3);
    expect(burst(tester), isFalse, reason: 'no burst');
    final scale = tester.widget<Transform>(find.descendant(of: find.byType(AuraLikeButton), matching: find.byType(Transform))).transform.getMaxScaleOnAxis();
    expect(scale, 1.0, reason: 'no pop');
  });
}
