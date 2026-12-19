import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/icons.dart';
import '../../core/theme/aura.dart';
import '../../core/theme/motion.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/atmosphere_background.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/spinning.dart';
import '../../data/repositories/settings_repository.dart';

/// Motion Studio: how LULAMA moves. A style sets the overall feel; the
/// switches below fine-tune it. A live preview shows the result. None of
/// this affects playback.
class MotionStudioScreen extends ConsumerWidget {
  const MotionStudioScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = ref.watch(motionPrefsProvider);
    final skin = ref.watch(skinProvider);
    final systemOff = MediaQuery.disableAnimationsOf(context);
    void set(MotionPrefs Function(MotionPrefs) f) =>
        ref.read(settingsProvider.notifier).update((s) => s.copyWith(motion: f(s.motion)));

    Widget toggle(String title, String about, bool value, ValueChanged<bool> onChanged) => Padding(
          padding: const EdgeInsets.symmetric(vertical: AuraSpace.xs),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: T.body(15, weight: FontWeight.w500)),
                Text(about, style: T.body(12, color: Aura.of(context).text2)),
              ]),
            ),
            GlassSwitch(value: value, onChanged: onChanged, label: title),
          ]),
        );

    return Scaffold(
      backgroundColor: skin.tone,
      body: AtmosphereBackground(
        light: const Alignment(0.6, -1),
        useArtwork: false,
        fadeStop: 0.4,
        child: SafeArea(
          child: ListView(padding: const EdgeInsets.only(bottom: AuraSpace.xl), children: [
            const ScreenHeader(title: 'Motion Studio'),
            Padding(
              padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.sm, AuraSpace.lg, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Motion Studio', style: T.display(30, weight: FontWeight.w700)),
                const SizedBox(height: AuraSpace.xxs),
                Text('How LULAMA moves. Music keeps playing the same either way.', style: T.body(14, color: Aura.of(context).text2)),
                if (systemOff) ...[
                  const SizedBox(height: AuraSpace.sm),
                  Glass(
                    blur: false,
                    padding: const EdgeInsets.all(AuraSpace.sm),
                    child: Text("Your phone's \"Remove animations\" setting is on, so LULAMA keeps motion to a minimum.",
                        style: T.body(13)),
                  ),
                ],
              ]),
            ),
            const SizedBox(height: AuraSpace.md),
            Center(child: _Preview(key: ValueKey(m), accent: skin.accent, glow: skin.glow)),
            const SectionLabel('Style'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
              child: Column(children: [
                for (final style in MotionStyle.values)
                  _StyleRow(
                    style: style,
                    selected: m.style == style,
                    accent: skin.accent,
                    onTap: () => set((p) => p.copyWith(style: style)),
                  ),
              ]),
            ),
            const SectionLabel('Speed'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
              child: Row(children: [
                Text('Faster', style: T.body(12, color: Aura.of(context).text2)),
                Expanded(
                  child: Slider(
                    value: m.pace,
                    min: 0.7,
                    max: 1.4,
                    divisions: 7,
                    activeColor: skin.accent,
                    inactiveColor: Colors.white24,
                    label: '${(m.pace * 100).round()}%',
                    onChanged: (v) => set((p) => p.copyWith(pace: v)),
                  ),
                ),
                Text('Slower', style: T.body(12, color: Aura.of(context).text2)),
              ]),
            ),
            const SectionLabel('Fine-tune'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
              child: Column(children: [
                toggle('Artwork motion', 'Spinning vinyl, artwork crossfades, screen entrances', m.artwork,
                    (v) => set((p) => p.copyWith(artwork: v))),
                toggle('Background motion', 'Colours drifting to match the artwork', m.background,
                    (v) => set((p) => p.copyWith(background: v))),
                toggle('Navigation motion', 'Screen transitions and the tab indicator', m.navigation,
                    (v) => set((p) => p.copyWith(navigation: v))),
                toggle('Haptic feedback', 'Small vibrations on taps, seeks and the roulette', m.haptics,
                    (v) => set((p) => p.copyWith(haptics: v))),
                toggle('Reduce motion', 'Turns almost all animation off. Also saves battery.', m.reduce,
                    (v) => set((p) => p.copyWith(reduce: v))),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.md, AuraSpace.lg, 0),
              child: GlassPill(
                label: 'Reset to Balanced',
                expand: true,
                height: 42,
                fontSize: 14,
                onTap: () => set((_) => const MotionPrefs()),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _StyleRow extends StatelessWidget {
  const _StyleRow({required this.style, required this.selected, required this.accent, required this.onTap});
  final MotionStyle style;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        selected: selected,
        button: true,
        label: '${style.label}. ${style.about}',
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AuraRadius.medium),
          child: AnimatedContainer(
            duration: Motion.fast,
            margin: const EdgeInsets.only(bottom: AuraSpace.xs),
            padding: const EdgeInsets.symmetric(horizontal: AuraSpace.md, vertical: AuraSpace.sm),
            decoration: BoxDecoration(
              color: selected ? Colors.white.withValues(alpha: 0.1) : Colors.transparent,
              borderRadius: BorderRadius.circular(AuraRadius.medium),
              border: Border.all(color: selected ? accent : Aura.of(context).hairline),
            ),
            child: ExcludeSemantics(
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(style.label, style: T.body(15, weight: FontWeight.w600)),
                    Text(style.about, style: T.body(12, color: Aura.of(context).text2)),
                  ]),
                ),
                if (selected) Icon(LI.check, color: accent, size: 20),
              ]),
            ),
          ),
        ),
      );
}

/// A tiny live demo: a card slides and fades in with the chosen style,
/// next to a spinning record. Rebuilt (and replayed) when a setting changes.
class _Preview extends StatefulWidget {
  const _Preview({super.key, required this.accent, required this.glow});
  final Color accent;
  final Color glow;

  @override
  State<_Preview> createState() => _PreviewState();
}

class _PreviewState extends State<_Preview> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: Motion.expressive);

  @override
  void initState() {
    super.initState();
    if (Motion.reduced) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = CurvedAnimation(parent: _c, curve: Motion.curve);
    return SizedBox(
      height: 96,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Spinning(
          spinning: true,
          child: Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF0E0F13),
              border: Border.all(color: Colors.white24),
            ),
            alignment: Alignment.center,
            child: Container(width: 30, height: 30, decoration: BoxDecoration(shape: BoxShape.circle, color: widget.glow)),
          ),
        ),
        const SizedBox(width: AuraSpace.md),
        AnimatedBuilder(
          animation: a,
          builder: (_, child) => Opacity(
            opacity: _c.value,
            child: Transform.translate(offset: Offset(0, 24 * (1 - a.value)), child: child),
          ),
          child: Container(
            width: 150,
            height: 70,
            padding: const EdgeInsets.all(AuraSpace.sm),
            decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(AuraRadius.medium), border: Border.all(color: widget.accent)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
              Text('Preview', style: T.body(14, weight: FontWeight.w600)),
              Text(Motion.reduced ? 'Motion reduced' : '${Motion.expressive.inMilliseconds} ms', style: T.body(12, color: Aura.of(context).text2)),
            ]),
          ),
        ),
      ]),
    );
  }
}
