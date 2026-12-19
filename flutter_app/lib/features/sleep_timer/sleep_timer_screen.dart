import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme/aura.dart';
import '../../audio/sleep_timer.dart';
import '../../core/theme/icons.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/duration_format.dart';
import '../../core/widgets/atmosphere_background.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass.dart';
import '../../data/repositories/settings_repository.dart';
import '../landscape/landscape_player.dart';

/// Sleep timer (7.13).
class SleepTimerScreen extends ConsumerStatefulWidget {
  const SleepTimerScreen({super.key});
  @override
  ConsumerState<SleepTimerScreen> createState() => _SleepTimerScreenState();
}

class _SleepTimerScreenState extends ConsumerState<SleepTimerScreen> {
  int? _minutes = 30; // null = end of song

  @override
  Widget build(BuildContext context) {
    final sleep = ref.watch(sleepTimerProvider);
    final s = ref.watch(settingsProvider);
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    final fmt = DateFormat(MediaQuery.alwaysUse24HourFormatOf(context) ? 'HH:mm' : 'h:mm a');
    final active = sleep.active;

    final String big;
    final String caption;
    final double ring;
    if (active && sleep.endOfSong) {
      big = '♪';
      caption = 'stops after this song';
      ring = 1;
    } else if (active) {
      final r = sleep.remaining;
      big = r.inMinutes >= 1 ? '${(r.inSeconds / 60).ceil()}' : fmtDuration(r);
      caption = 'minutes · stops at ${fmt.format(sleep.endsAt!)}';
      ring = sleep.total.inMilliseconds == 0 ? 0 : r.inMilliseconds / sleep.total.inMilliseconds;
    } else if (_minutes == null) {
      big = '♪';
      caption = 'stops when this song ends';
      ring = 1;
    } else {
      big = '$_minutes';
      caption = 'minutes · stops at ${fmt.format(now.add(Duration(minutes: _minutes!)))}';
      ring = _minutes! / 90;
    }

    Widget option(int? m) => GlassPill(
      label: m == null ? 'End of song' : '$m min',
      height: 52,
      fontSize: 15,
      expand: true,
      selected: !active && _minutes == m,
      onTap: active ? null : () => setState(() => _minutes = m),
    );

    return Scaffold(
      backgroundColor: ref.watch(skinProvider).tone,
      body: AtmosphereBackground(
        light: const Alignment(0, -0.45),
        useArtwork: false,
        fadeStop: 0.7,
        child: SafeArea(
          // Small phones and landscape: the ring shrinks to fit and the page
          // scrolls if it still doesn't; the button stays at the bottom.
          child: LayoutBuilder(
            builder: (context, k) {
              final dial = math.max(160.0, math.min(290.0, math.min(k.maxWidth - 2 * AuraSpace.lg, k.maxHeight * 0.42)));
              return SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: k.maxHeight),
                  child: IntrinsicHeight(
                    child: Column(
                      children: [
                        const ScreenHeader(title: 'Sleep timer'),
                        const SizedBox(height: AuraSpace.md),
                        SizedBox.square(
                          dimension: dial,
                          child: CustomPaint(
                            painter: _Ring(ring.clamp(0.0, 1.0), ref.watch(skinProvider).accent),
                            child: Center(
                              child: SizedBox.square(
                                dimension: dial * 0.814,
                                child: Glass(
                                  shape: BoxShape.circle,
                                  child: Padding(
                                    padding: EdgeInsets.all(dial * 0.08),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: SizedBox(
                                        width: 236 - 2 * AuraSpace.lg,
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(LI.moon, color: Aura.of(context).text, size: 30),
                                            const SizedBox(height: AuraSpace.xs),
                                            Text(big, style: T.display(64, weight: FontWeight.w200)),
                                            Text(
                                              caption,
                                              textAlign: TextAlign.center,
                                              style: T.body(15, color: Aura.of(context).text2),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: AuraSpace.xl),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(child: option(15)),
                                  const SizedBox(width: AuraSpace.sm),
                                  Expanded(child: option(30)),
                                  const SizedBox(width: AuraSpace.sm),
                                  Expanded(child: option(45)),
                                ],
                              ),
                              const SizedBox(height: AuraSpace.sm),
                              Row(
                                children: [
                                  Expanded(child: option(60)),
                                  const SizedBox(width: AuraSpace.sm),
                                  Expanded(child: option(90)),
                                  const SizedBox(width: AuraSpace.sm),
                                  Expanded(child: option(null)),
                                ],
                              ),
                              const SizedBox(height: AuraSpace.md),
                              Glass(
                                blur: false,
                                radius: 30,
                                padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.md, AuraSpace.md, AuraSpace.md),
                                child: Row(
                                  children: [
                                    Expanded(child: Text('Fade out over the last 10 seconds', style: T.body(17))),
                                    GlassSwitch(
                                      value: s.sleepFade,
                                      label: 'Fade out',
                                      onChanged: (v) => ref.read(settingsProvider.notifier).update((x) => x.copyWith(sleepFade: v)),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(AuraSpace.lg, 0, AuraSpace.lg, AuraSpace.md),
                          child: active
                              ? GlassPill(
                                  label: 'Cancel timer',
                                  expand: true,
                                  height: 52,
                                  fontSize: 16,
                                  onTap: () => ref.read(sleepTimerProvider.notifier).cancel(),
                                )
                              : LimePill(
                                  label: 'Start timer',
                                  expand: true,
                                  height: 52,
                                  fontSize: 16,
                                  onTap: () {
                                    final n = ref.read(sleepTimerProvider.notifier);
                                    if (_minutes == null) {
                                      n.startEndOfSong(fade: s.sleepFade);
                                    } else {
                                      n.start(Duration(minutes: _minutes!), fade: s.sleepFade);
                                    }
                                    showToast(context, _minutes == null ? 'Stops after this song' : 'Sleep in $_minutes min');
                                  },
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Ring extends CustomPainter {
  _Ring(this.f, this.accent);
  final double f;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: size.width / 2 - 4);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    canvas.drawOval(rect, p..color = Colors.white.withValues(alpha: 0.18));
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * f, false, p..color = accent);
  }

  @override
  bool shouldRepaint(_Ring o) => o.f != f || o.accent != accent;
}
