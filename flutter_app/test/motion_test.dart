import 'package:flutter_test/flutter_test.dart';
import 'package:lulama/core/theme/motion.dart';

void main() {
  tearDown(() {
    Motion.prefs = const MotionPrefs();
    Motion.systemReduce = false;
  });

  test('prefs survive a save and load', () {
    const p = MotionPrefs(style: MotionStyle.cinematic, pace: 1.2, artwork: false, haptics: false);
    expect(MotionPrefs.fromJson(p.toJson()), p);
    expect(MotionPrefs.fromJson(null), const MotionPrefs());
    expect(MotionPrefs.fromJson({'pace': 9}).pace, 1.4, reason: 'pace is clamped');
  });

  test('styles and pace scale durations', () {
    expect(Motion.standard, const Duration(milliseconds: 260));
    Motion.prefs = const MotionPrefs(style: MotionStyle.cinematic);
    expect(Motion.standard.inMilliseconds, greaterThan(260));
    Motion.prefs = const MotionPrefs(pace: 0.7);
    expect(Motion.standard.inMilliseconds, lessThan(260));
  });

  test('reduce motion, minimal style and the phone setting all stop animation', () {
    for (final setup in [
      () => Motion.prefs = const MotionPrefs(reduce: true),
      () => Motion.prefs = const MotionPrefs(style: MotionStyle.minimal),
      () => Motion.systemReduce = true,
    ]) {
      Motion.prefs = const MotionPrefs();
      Motion.systemReduce = false;
      setup();
      expect(Motion.expressive, Duration.zero);
      expect(Motion.artwork, isFalse);
    }
  });

  test('switches turn off their own kind of motion', () {
    Motion.prefs = const MotionPrefs(background: false, navigation: false);
    expect(Motion.background, Duration.zero);
    expect(Motion.navigation, Duration.zero);
    expect(Motion.standard, isNot(Duration.zero));
  });

  test('every style curve starts at 0 and ends at 1', () {
    for (final s in MotionStyle.values) {
      expect(s.enter.transform(0), closeTo(0, 1e-9), reason: s.name);
      expect(s.enter.transform(1), closeTo(1, 1e-9), reason: s.name);
    }
  });
}
