import 'package:flex_color_picker/flex_color_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../audio/player_controller.dart';
import '../../core/logic/validators.dart';
import '../../core/skins/skin_config.dart';
import '../../core/theme/icons.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/artwork.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/pressable.dart';
import '../../data/repositories/settings_repository.dart';

/// Design Studio (7.17): skins + mix-and-match slots + colours, with a live
/// preview. "Use this design" applies instantly (cross-faded by the theme).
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

  Future<void> _pickColor(String label, Color current, ValueChanged<Color> onPick) async {
    var picked = current;
    final ok = await ColorPicker(
      color: current,
      onColorChanged: (c) => picked = c,
      pickersEnabled: const {ColorPickerType.wheel: true, ColorPickerType.primary: false, ColorPickerType.accent: false},
      showColorCode: true,
      colorCodeHasColor: true,
      enableShadesSelection: false,
      heading: Text(label, style: T.display(22)),
    ).showPickerDialog(context, backgroundColor: ref.read(skinProvider).surface);
    if (ok) onPick(picked);
  }

  Future<void> _import() async {
    final code = await promptText(context, title: 'Import design code', hint: 'LULAMA1:…', action: 'Import', maxLines: 3);
    if (code == null) return;
    final s = decodeSkinCode(code);
    if (s == null) {
      if (mounted) showToast(context, 'That code doesn\'t look right');
      return;
    }
    _set(s);
  }

  Future<void> _saveAs() async {
    final name = await promptText(context, title: 'Save design as', initial: _draft.name, maxLength: 24);
    if (name == null || name.trim().isEmpty) return;
    final skin = _draft.copyWith(name: name.trim());
    ref.read(settingsProvider.notifier).update((s) => s.copyWith(
          savedSkins: [...s.savedSkins.where((x) => x.name != skin.name), skin],
          skin: skin,
        ));
    _set(skin);
    if (mounted) showToast(context, 'Saved "${skin.name}"');
  }

  @override
  Widget build(BuildContext context) {
    final saved = ref.watch(settingsProvider.select((s) => s.savedSkins));
    final d = _draft;
    final contrast = contrastRatio(Colors.white, d.tone);
    final accentContrast = contrastRatio(d.accent, d.onAccent);

    Widget chips<V>(List<(V, String)> options, V value, ValueChanged<V> onTap) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22),
          child: Wrap(spacing: 10, runSpacing: 10, children: [
            for (final (v, label) in options) GlassPill(label: label, height: 42, fontSize: 15, selected: v == value, onTap: () => onTap(v)),
          ]),
        );

    Widget skinChip(SkinConfig s, {bool deletable = false}) => Padding(
          padding: const EdgeInsets.only(right: 10),
          child: GestureDetector(
            onLongPress: deletable
                ? () => ref.read(settingsProvider.notifier).update((x) => x.copyWith(savedSkins: x.savedSkins.where((k) => k.name != s.name).toList()))
                : null,
            child: GlassPill(
              label: s.name,
              height: 52,
              fontSize: 15,
              selected: d.name == s.name,
              leading: Container(width: 20, height: 20, decoration: BoxDecoration(color: s.glow, shape: BoxShape.circle, border: Border.all(color: Colors.white38))),
              onTap: () => _set(s),
            ),
          ),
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
            ScreenHeader(
              title: 'Design Studio',
              trailing: GlassButton(icon: LI.download, label: 'Import design code', onTap: _import),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 16),
                children: [
                  Center(child: _Preview(skin: d)),
                  const SectionLabel('Skins · tap one, then change any part'),
                  SizedBox(
                    height: 46,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 22),
                      children: [
                        for (final s in skinPresets) skinChip(s),
                        for (final s in saved) skinChip(s, deletable: true),
                      ],
                    ),
                  ),
                  const SectionLabel('Now playing style'),
                  chips([for (final l in NowPlayingLayout.values) (l, l.label)], d.player, (v) => _set(d.copyWith(player: v))),
                  const SectionLabel('Buttons'),
                  chips(const [(ButtonStyleKind.glass, 'Glass'), (ButtonStyleKind.solid, 'Solid')], d.buttons, (v) => _set(d.copyWith(buttons: v))),
                  const SectionLabel('Bottom nav'),
                  chips(const [(NavStyle.orbit, 'Orbit'), (NavStyle.glassPill, 'Glass pill'), (NavStyle.iconsOnly, 'Icons only')], d.nav, (v) => _set(d.copyWith(nav: v))),
                  const SectionLabel('Home cards'),
                  chips(const [(HomeCardStyle.artFilledFrame, 'Art frame'), (HomeCardStyle.glassCard, 'Glass card')], d.homeCard,
                      (v) => _set(d.copyWith(homeCard: v))),
                  const SectionLabel('Background tone'),
                  SizedBox(
                    height: 66,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 22),
                      children: [
                        for (final c in toneSwatches)
                          Padding(
                            padding: const EdgeInsets.only(right: 12),
                            child: Pressable(
                              onTap: () => _set(d.copyWith(tone: c)),
                              semanticLabel: 'Tone ${toHex(c)}',
                              child: Container(
                                width: 60,
                                height: 60,
                                decoration: BoxDecoration(
                                  color: c,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: d.tone == c ? Colors.white : Colors.white24, width: d.tone == c ? 3 : 1),
                                ),
                              ),
                            ),
                          ),
                        GlassPill(
                          label: toHex(d.tone),
                          height: 60,
                          onTap: () => _pickColor('Background tone', d.tone, (c) => _set(d.copyWith(tone: c))),
                        ),
                      ],
                    ),
                  ),
                  const SectionLabel('Colours'),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 22),
                    child: Glass(
                      blur: false,
                      radius: 28,
                      fill: const Color(0x14FFFFFF),
                      child: Column(children: [
                        _ColorRow(label: 'Glow', color: d.glow, onTap: () => _pickColor('Glow', d.glow, (c) => _set(d.copyWith(glow: c)))),
                        _ColorRow(label: 'Accent', color: d.accent, onTap: () => _pickColor('Accent', d.accent, (c) => _set(d.copyWith(accent: c)))),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
                          child: Row(children: [
                            Text('Corners', style: T.body(17)),
                            Expanded(
                              child: Slider(
                                value: d.cornerScale,
                                min: 0.6,
                                max: 1.4,
                                activeColor: d.accent,
                                inactiveColor: Colors.white24,
                                onChanged: (v) => _set(d.copyWith(cornerScale: v)),
                              ),
                            ),
                          ]),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
                          child: Row(children: [
                            Text('Atmosphere', style: T.body(17)),
                            Expanded(
                              child: Slider(
                                value: d.atmosphereIntensity,
                                activeColor: d.accent,
                                inactiveColor: Colors.white24,
                                onChanged: (v) => _set(d.copyWith(atmosphereIntensity: v)),
                              ),
                            ),
                          ]),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                          child: Row(children: [
                            Icon(contrast >= 4.5 && accentContrast >= 4.5 ? LI.check : LI.close,
                                size: 18, color: contrast >= 4.5 && accentContrast >= 4.5 ? d.accent : LulamaTokens.salmon),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                contrast >= 4.5 && accentContrast >= 4.5
                                    ? 'Text contrast ${contrast.toStringAsFixed(1)} : 1'
                                    : 'Low contrast (${contrast.toStringAsFixed(1)} : 1 text, ${accentContrast.toStringAsFixed(1)} : 1 on accent). Some text may be hard to read.',
                                style: T.body(14, color: contrast >= 4.5 && accentContrast >= 4.5 ? LulamaTokens.text2 : LulamaTokens.salmon),
                              ),
                            ),
                          ]),
                        ),
                      ]),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 14, 22, 0),
                    child: Row(children: [
                      TextButton(onPressed: () => _set(skinPresets.first), child: Text('Reset to Midnight Cobalt', style: T.body(15, color: LulamaTokens.text2))),
                      const Spacer(),
                      TextButton(onPressed: _saveAs, child: Text('Save as…', style: T.body(15, weight: FontWeight.w600))),
                    ]),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 16),
              child: Row(children: [
                Expanded(
                  child: GlassPill(
                    label: 'Share design code',
                    expand: true,
                    height: 60,
                    fontSize: 15,
                    onTap: () {
                      final code = encodeSkinCode(d);
                      Clipboard.setData(ClipboardData(text: code));
                      SharePlus.instance.share(ShareParams(text: code, subject: 'My LULAMA design'));
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: LimePill(
                    label: 'Use this design',
                    expand: true,
                    height: 60,
                    fontSize: 15,
                    onTap: () {
                      ref.read(settingsProvider.notifier).update((s) => s.copyWith(skin: d));
                      showToast(context, 'Design applied');
                    },
                  ),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _ColorRow extends StatelessWidget {
  const _ColorRow({required this.label, required this.color, required this.onTap});
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Row(children: [
            Expanded(child: Text(label, style: T.body(17))),
            Text(toHex(color), style: T.body(15, color: LulamaTokens.text2)),
            const SizedBox(width: 12),
            Container(width: 28, height: 28, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.white38))),
          ]),
        ),
      );
}

/// 200×250 preview card reflecting the draft skin.
class _Preview extends ConsumerWidget {
  const _Preview({required this.skin});
  final SkinConfig skin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(currentTrackProvider);
    final r = 34 * skin.cornerScale;
    final solid = skin.buttons == ButtonStyleKind.solid;
    Widget btn(double s, {bool main = false}) => Container(
          width: s,
          height: s,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: main ? skin.accent : (solid ? skin.surface : Colors.white.withValues(alpha: 0.18)),
            border: solid || main ? null : Border.all(color: LulamaTokens.glassStroke),
          ),
          child: main ? Icon(LI.play, color: skin.onAccent, size: s * 0.4) : null,
        );
    return AnimatedContainer(
      duration: LulamaTokens.ui,
      width: 220,
      height: 290,
      margin: const EdgeInsets.only(top: 8),
      decoration: BoxDecoration(
        color: skin.tone,
        borderRadius: BorderRadius.circular(r),
        border: Border.all(color: Colors.white24),
        boxShadow: [BoxShadow(color: skin.glow.withValues(alpha: 0.45), blurRadius: 40)],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(fit: StackFit.expand, children: [
        switch (skin.player) {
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
                padding: const EdgeInsets.all(8),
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
          child: Text(t?.title ?? 'Midnight Reverie', maxLines: 2, style: T.display(22, weight: FontWeight.w700)),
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
