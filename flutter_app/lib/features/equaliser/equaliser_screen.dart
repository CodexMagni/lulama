import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/aura.dart';
import '../../audio/effects/sound_controller.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/atmosphere_background.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass.dart';
import '../../data/repositories/settings_repository.dart';
import '../settings/settings_widgets.dart';
import '../../core/theme/motion.dart';

/// Equaliser & Bass (7.12). Changes the real audio on Android.
class EqualiserScreen extends ConsumerWidget {
  const EqualiserScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final sound = ref.read(soundProvider);
    final skin = ref.watch(skinProvider);
    final a = Aura.of(context);
    return Scaffold(
      backgroundColor: skin.tone,
      body: AtmosphereBackground(
        light: const Alignment(0, -0.6),
        useArtwork: false,
        fadeStop: 0.45,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.only(bottom: AuraSpace.xl),
            children: [
              ScreenHeader(
                title: 'Sound',
                trailing: Padding(
                  padding: const EdgeInsets.only(right: AuraSpace.xxs),
                  child: GlassSwitch(value: s.eqEnabled, label: 'Equaliser on', onChanged: eqSupported ? sound.setEnabled : (_) {}),
                ),
              ),
              const SizedBox(height: AuraSpace.md),
              Center(
                child: BassDial(value: s.bassDb, accent: skin.accent, enabled: eqSupported, onChanged: sound.setBass),
              ),
              const SizedBox(height: AuraSpace.lg),
              Center(child: Text('Drag to boost bass (0 to +12 dB)', style: T.body(16, color: Aura.of(context).text2))),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AuraSpace.xl),
                child: SliderTheme(
                  data: SliderThemeData(
                    activeTrackColor: a.text,
                    inactiveTrackColor: a.text.withValues(alpha: 0.24),
                    thumbColor: a.text,
                    overlayColor: a.text.withValues(alpha: 0.12),
                    trackHeight: 8,
                  ),
                  child: Slider(
                    value: s.bassDb,
                    max: maxBassDb,
                    divisions: 12,
                    label: '+${s.bassDb.round()} dB',
                    semanticFormatterCallback: (v) => 'Bass plus ${v.round()} decibels',
                    onChanged: eqSupported ? sound.setBass : null,
                  ),
                ),
              ),
              const SizedBox(height: AuraSpace.sm),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
                child: Glass(
                  blur: false,
                  radius: 34,
                  fill: skin.surface,
                  highlight: false,
                  padding: const EdgeInsets.fromLTRB(AuraSpace.xs, AuraSpace.lg, AuraSpace.xs, AuraSpace.md),
                  child: Row(
                    children: [
                      for (var i = 0; i < 5; i++)
                        Expanded(
                          child: _Band(
                            label: eqBandLabels[i],
                            value: s.eqBands[i],
                            accent: skin.accent,
                            enabled: eqSupported,
                            onChanged: (v) => sound.setBand(i, v),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SectionLabel('Presets'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final p in eqPresets)
                      GlassPill(
                        label: p.name,
                        height: 50,
                        fontSize: 15,
                        selected: s.eqEnabled && s.eqPreset == p.name,
                        onTap: eqSupported ? () => sound.applyPreset(p) : null,
                      ),
                    if (s.eqPreset == 'Custom')
                      GlassPill(label: 'Custom', height: 42, fontSize: 15, selected: s.eqEnabled, onTap: () => sound.setEnabled(true)),
                  ],
                ),
              ),
              if (eqSupported) ...[
                const SectionLabel('Level'),
                SettingsCard(children: [
                  SettingsToggle(
                    title: 'Volume match',
                    subtitle: s.eqVolumeMatch
                        ? 'Boosting never makes music quieter. A limiter stops loud songs from clipping.'
                        : 'Off: boosts are applied as they are, which can distort loud songs.',
                    value: s.eqVolumeMatch,
                    onChanged: sound.setVolumeMatch,
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(AuraSpace.md, AuraSpace.md, AuraSpace.md, AuraSpace.xs),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text('Loudness boost', style: T.body(15, weight: FontWeight.w500))),
                        Text('+${s.loudnessBoostDb.round()} dB', style: T.body(13, color: Aura.of(context).text2).copyWith(fontFeatures: T.tabular)),
                      ]),
                      const SizedBox(height: AuraSpace.xxs),
                      Text('Extra level for quiet songs or weak speakers.', style: T.body(12.5, color: Aura.of(context).text2)),
                      Slider(
                        value: s.loudnessBoostDb.clamp(0.0, maxLoudnessBoostDb),
                        max: maxLoudnessBoostDb,
                        divisions: maxLoudnessBoostDb.round(),
                        activeColor: skin.accent,
                        inactiveColor: a.text.withValues(alpha: 0.24),
                        label: '+${s.loudnessBoostDb.round()} dB',
                        semanticFormatterCallback: (v) => 'Loudness boost plus ${v.round()} decibels',
                        onChanged: s.eqEnabled ? sound.setLoudnessBoost : null,
                      ),
                    ]),
                  ),
                ]),
              ],
              const SizedBox(height: AuraSpace.lg),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AuraSpace.xl),
                child: Text(
                  eqSupported
                      ? 'Changes the real audio through the phone\'s equaliser. The bass knob lifts the 60 Hz and 230 Hz bands. '
                          'Your volume stays where you set it: LULAMA keeps the level inside the sound effects instead of turning you down.'
                      : 'Not available on iPhone yet: it needs LULAMA\'s iOS sound module. Nothing here changes the audio until then.',
                  textAlign: TextAlign.center,
                  style: T.body(14, color: Aura.of(context).text2, height: 1.4),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 240 px dial with a lime arc 0 → +12 dB. Drag around it.
class BassDial extends StatelessWidget {
  const BassDial({super.key, required this.value, required this.accent, required this.onChanged, this.enabled = true});
  final double value;
  final Color accent;
  final ValueChanged<double> onChanged;
  final bool enabled;

  static const startDeg = 135.0; // canvas degrees (lower-left)
  static const sweepDeg = 270.0;

  void _drag(Offset p, Size s) {
    final v = p - s.center(Offset.zero);
    final deg = math.atan2(v.dy, v.dx) * 180 / math.pi;
    var d = (deg - startDeg) % 360;
    if (d < 0) d += 360;
    if (d > sweepDeg) d = d > sweepDeg + 45 ? 0 : sweepDeg;
    final next = (d / sweepDeg * maxBassDb).roundToDouble();
    if (next != value) Motion.tick();
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    const size = Size.square(240);
    return Semantics(
      slider: true,
      label: 'Bass boost',
      value: '+${value.round()} dB',
      increasedValue: '+${math.min(maxBassDb, value + 1).round()} dB',
      decreasedValue: '+${math.max(0, value - 1).round()} dB',
      onIncrease: enabled ? () => onChanged(math.min(maxBassDb, value + 1)) : null,
      onDecrease: enabled ? () => onChanged(math.max(0, value - 1)) : null,
      child: GestureDetector(
        onPanDown: enabled ? (d) => _drag(d.localPosition, size) : null,
        onPanUpdate: enabled ? (d) => _drag(d.localPosition, size) : null,
        child: SizedBox.fromSize(
          size: size,
          child: CustomPaint(
            painter: _DialPainter(value / maxBassDb, accent, Aura.of(context).text),
            child: Center(
              child: SizedBox.square(
                dimension: 160,
                child: Glass(
                  shape: BoxShape.circle,
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text('+${value.round()}', style: T.display(58, weight: FontWeight.w300)),
                    Text('BASS dB', style: T.label(color: Aura.of(context).text2)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DialPainter extends CustomPainter {
  _DialPainter(this.f, this.accent, this.ink);
  final double f;
  final Color accent;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: size.width / 2 - 12);
    double r(double d) => d * math.pi / 180;
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 16
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, r(BassDial.startDeg), r(BassDial.sweepDeg), false, p..color = ink.withValues(alpha: 0.12));
    if (f > 0) canvas.drawArc(rect, r(BassDial.startDeg), r(BassDial.sweepDeg * f), false, p..color = accent);
  }

  @override
  bool shouldRepaint(_DialPainter o) => o.f != f || o.accent != accent || o.ink != ink;
}

/// One vertical band (−12 … +12 dB). Shows the band's own slider value;
/// the bass knob is added on top inside the audio engine.
class _Band extends StatelessWidget {
  const _Band({required this.label, required this.value, required this.accent, required this.onChanged, required this.enabled});
  final String label;
  final double value;
  final Color accent;
  final ValueChanged<double> onChanged;
  final bool enabled;

  static const h = 200.0;

  @override
  Widget build(BuildContext context) {
    double toY(double v) => h / 2 - (v.clamp(-12, 12) / 12) * (h / 2 - 18);
    void set(double dy) => onChanged(((h / 2 - dy) / (h / 2 - 18) * 12).clamp(-12.0, 12.0).roundToDouble());
    final y = toY(value);
    return Semantics(
      slider: true,
      label: '$label hertz band',
      value: '${value >= 0 ? '+' : ''}${value.round()} dB',
      increasedValue: _db(math.min(12, value + 1)),
      decreasedValue: _db(math.max(-12, value - 1)),
      onIncrease: enabled ? () => onChanged(math.min(12, value + 1)) : null,
      onDecrease: enabled ? () => onChanged(math.max(-12, value - 1)) : null,
      child: Column(children: [
        Text('${value > 0 ? '+' : ''}${value.round()}', style: T.body(16, weight: FontWeight.w600)),
        const SizedBox(height: AuraSpace.sm),
        GestureDetector(
          onVerticalDragUpdate: enabled ? (d) => set(d.localPosition.dy) : null,
          onTapDown: enabled ? (d) => set(d.localPosition.dy) : null,
          child: SizedBox(
            width: 48,
            height: h,
            child: Stack(alignment: Alignment.topCenter, children: [
              Container(width: 10, height: h, decoration: BoxDecoration(color: Aura.of(context).text.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AuraRadius.small))),
              Positioned(
                top: math.min(y, h / 2),
                child: Container(width: 10, height: (y - h / 2).abs(), decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(AuraRadius.small))),
              ),
              Positioned(
                top: y - 18,
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Colors.black45, blurRadius: 8)]),
                ),
              ),
            ]),
          ),
        ),
        const SizedBox(height: AuraSpace.sm),
        Text(label, style: T.body(14, color: Aura.of(context).text2)),
      ]),
    );
  }
}

String _db(num v) => '${v >= 0 ? '+' : ''}${v.round()} dB';
