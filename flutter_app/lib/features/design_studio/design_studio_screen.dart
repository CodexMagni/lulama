import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/aura.dart';
import '../../audio/player_controller.dart';
import '../../core/skins/skin_config.dart';
import '../../core/theme/icons.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/artwork.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass.dart';
import '../../data/repositories/settings_repository.dart';

/// Design Studio: how LULAMA is laid out (player style, buttons, navigation,
/// home cards), with a live preview. Colours come from Aura: the playing
/// song's artwork, so there is nothing to pick.
class DesignStudioScreen extends ConsumerStatefulWidget {
  const DesignStudioScreen({super.key});
  @override
  ConsumerState<DesignStudioScreen> createState() => _DesignStudioScreenState();
}

class _DesignStudioScreenState extends ConsumerState<DesignStudioScreen> {
  late SkinConfig _draft;

  @override
  void initState() {
    super.initState();
    _draft = ref.read(skinProvider);
  }

  void _set(SkinConfig s) => setState(() => _draft = s);

  @override
  Widget build(BuildContext context) {
    final aura = ref.watch(skinProvider);
    // Layout from the draft, colours always from Aura.
    final d = _draft.copyWith(tone: aura.tone, glow: aura.glow, accent: aura.accent);

    Widget chips<V>(List<(V, String)> options, V value, ValueChanged<V> onTap) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
          child: Wrap(spacing: 10, runSpacing: 10, children: [
            for (final (v, label) in options) GlassPill(label: label, height: 42, fontSize: 15, selected: v == value, onTap: () => onTap(v)),
          ]),
        );

    return Scaffold(
      backgroundColor: d.tone,
      body: AnimatedContainer(
        duration: LulamaTokens.ui,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0, 0.45],
            colors: [d.glow.withValues(alpha: 0.4), d.tone],
          ),
        ),
        child: SafeArea(
          child: Column(children: [
            const ScreenHeader(title: 'Design Studio'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: AuraSpace.md),
                children: [
                  Center(child: _Preview(skin: d)),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.md, AuraSpace.lg, 0),
                    child: Text(
                      'Colours follow the song that is playing: each cover sets the accent, adjusted so text stays easy to read.',
                      style: T.body(14, color: Aura.of(context).text2, height: 1.4),
                    ),
                  ),
                  const SectionLabel('Now playing style'),
                  chips([for (final l in NowPlayingLayout.values) (l, l.label)], d.player, (v) => _set(_draft.copyWith(player: v))),
                  const SectionLabel('Buttons'),
                  chips(const [(ButtonStyleKind.glass, 'Glass'), (ButtonStyleKind.solid, 'Solid')], d.buttons, (v) => _set(_draft.copyWith(buttons: v))),
                  const SectionLabel('Bottom nav'),
                  chips(const [(NavStyle.liquidDock, 'Liquid Dock'), (NavStyle.orbit, 'Orbit'), (NavStyle.glassPill, 'Glass pill'), (NavStyle.iconsOnly, 'Icons only')], d.nav,
                      (v) => _set(_draft.copyWith(nav: v))),
                  const SectionLabel('Home cards'),
                  chips(const [(HomeCardStyle.artFilledFrame, 'Art frame'), (HomeCardStyle.glassCard, 'Glass card')], d.homeCard,
                      (v) => _set(_draft.copyWith(homeCard: v))),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.xs, AuraSpace.lg, AuraSpace.md),
              child: LimePill(
                label: 'Use this design',
                expand: true,
                height: 56,
                fontSize: 15,
                onTap: () {
                  ref.read(settingsProvider.notifier).update((s) => s.copyWith(skin: _draft));
                  showToast(context, 'Design applied');
                },
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// 200×250 preview card reflecting the draft skin.
class _Preview extends ConsumerWidget {
  const _Preview({required this.skin});
  final SkinConfig skin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(currentTrackProvider);
    const r = 34.0;
    final solid = skin.buttons == ButtonStyleKind.solid;
    Widget btn(double s, {bool main = false}) => Container(
          width: s,
          height: s,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: main ? Aura.of(context).hero : (solid ? skin.surface : Colors.white.withValues(alpha: 0.18)),
            border: solid || main ? null : Border.all(color: LulamaTokens.glassStroke),
          ),
          child: main ? Icon(LI.play, color: Aura.of(context).onHero, size: s * 0.4) : null,
        );
    return AnimatedContainer(
      duration: LulamaTokens.ui,
      width: 220,
      height: 290,
      margin: const EdgeInsets.only(top: AuraSpace.xs),
      decoration: BoxDecoration(
        color: skin.tone,
        borderRadius: BorderRadius.circular(r),
        border: Border.all(color: Colors.white24),
        boxShadow: [BoxShadow(color: skin.glow.withValues(alpha: 0.45), blurRadius: 40)],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(fit: StackFit.expand, children: [
        switch (skin.player) {
          // Full-bleed art melting into its own colour (the default).
          NowPlayingLayout.ambientGlass => Stack(fit: StackFit.expand, children: [
              Artwork(track: t, radius: 0),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.25, 0.62],
                    colors: [Colors.transparent, skin.tone.withValues(alpha: 0.92)],
                  ),
                ),
              ),
            ]),
          NowPlayingLayout.orb => Align(
              alignment: const Alignment(0, -0.5),
              child: Container(
                width: 130,
                height: 130,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: skin.glow.withValues(alpha: 0.7), blurRadius: 36, spreadRadius: 6)],
                ),
                child: Artwork(track: t, circle: true),
              ),
            ),
          NowPlayingLayout.coverFlow => Align(
              alignment: const Alignment(0, -0.55),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Transform(
                  alignment: Alignment.centerRight,
                  transform: Matrix4.identity()..setEntry(3, 2, 0.002)..rotateY(0.5),
                  child: Opacity(opacity: 0.7, child: Artwork(track: t, size: 52, radius: 10)),
                ),
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [BoxShadow(color: skin.glow.withValues(alpha: 0.6), blurRadius: 24)],
                  ),
                  child: Artwork(track: t, size: 100, radius: 14),
                ),
                Transform(
                  alignment: Alignment.centerLeft,
                  transform: Matrix4.identity()..setEntry(3, 2, 0.002)..rotateY(-0.5),
                  child: Opacity(opacity: 0.7, child: Artwork(track: t, size: 52, radius: 10)),
                ),
              ]),
            ),
          NowPlayingLayout.cinematic => Artwork(track: t, radius: 0),
          NowPlayingLayout.capsule => Align(
              alignment: const Alignment(0, -0.6),
              child: Artwork(track: t, size: 120, radius: 60),
            ),
          NowPlayingLayout.vinylArc => Align(
              alignment: const Alignment(0, -0.5),
              child: Container(
                width: 130,
                height: 130,
                padding: const EdgeInsets.all(AuraSpace.xs),
                decoration: BoxDecoration(shape: BoxShape.circle, color: LulamaTokens.midnight, border: Border.all(color: skin.accent, width: 3)),
                child: Artwork(track: t, circle: true),
              ),
            ),
        },
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const [0.3, 1],
              colors: [Colors.transparent, skin.tone],
            ),
          ),
        ),
        Positioned(
          left: 18,
          right: 18,
          bottom: 70,
          child: Text(t?.title ?? 'Midnight Reverie', maxLines: 2, style: T.display(22, weight: FontWeight.w700, color: Colors.white)),
        ),
        Positioned(
          left: 18,
          right: 18,
          bottom: 16,
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [btn(36), btn(46, main: true), btn(36)]),
        ),
      ]),
    );
  }
}
