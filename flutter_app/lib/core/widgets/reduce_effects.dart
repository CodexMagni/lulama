import 'package:flutter/widgets.dart';

/// Whether costly visual effects (backdrop blur, blurred artwork, decorative
/// motion) are off: by hand in Settings, or automatically with Battery
/// Saver. Provided once at the app root; widgets that draw effects read it
/// and rebuild when it flips, without resetting navigation.
class ReduceEffects extends InheritedWidget {
  const ReduceEffects({super.key, required this.reduced, required super.child});

  final bool reduced;

  /// False when there's no scope above (tests, previews): effects on.
  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<ReduceEffects>()?.reduced ?? false;

  /// Settings choice + power state → effects off?
  static bool decide({required bool setting, required bool withSaver, required bool saverOn}) => setting || (withSaver && saverOn);

  @override
  bool updateShouldNotify(ReduceEffects old) => old.reduced != reduced;
}
