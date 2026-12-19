import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/logic/validators.dart';
import '../../core/theme/aura.dart';
import '../../core/theme/icons.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/pressable.dart';
import '../../data/repositories/settings_repository.dart';

/// LULAMA's looks: the two signature ones (Ambient Glass and Crisp Light)
/// as side-by-side preview cards, the other colour sets as swatch pills,
/// then the user's own accent colour as a HEX code. Picking a fixed colour
/// set turns off "Colour from artwork"; the ambient looks keep it (the
/// artwork only tints their canvas).
class PalettePicker extends ConsumerWidget {
  const PalettePicker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final now = AuraPalette.byName(s.palette);
    return Padding(
      padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.md, AuraSpace.lg, AuraSpace.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Look', style: T.body(15, weight: FontWeight.w600, color: Aura.of(context).text)),
        const SizedBox(height: AuraSpace.xs),
        Row(children: [
          for (final p in [AuraPalette.ambientGlass, AuraPalette.crispLight]) ...[
            if (p == AuraPalette.crispLight) const SizedBox(width: AuraSpace.sm),
            Expanded(
              child: _LookCard(
                key: ValueKey('palette-${p.name}'),
                palette: p,
                selected: p == now,
                onTap: () => ref.read(settingsProvider.notifier).update((x) => x.copyWith(palette: p.name, colourFromArtwork: true)),
              ),
            ),
          ],
        ]),
        const SizedBox(height: AuraSpace.md),
        Text('Colours', style: T.body(15, weight: FontWeight.w600, color: Aura.of(context).text)),
        const SizedBox(height: AuraSpace.xs),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final p in AuraPalette.values)
            if (!p.ambient)
              GlassPill(
                key: ValueKey('palette-${p.name}'),
                label: p.label,
                height: 38,
                fontSize: 13,
                selected: !s.colourFromArtwork && p == now,
                leading: _Swatch(AuraColors.palette(p)),
                onTap: () => ref.read(settingsProvider.notifier).update((x) => x.copyWith(palette: p.name, colourFromArtwork: false)),
              ),
        ]),
        const SizedBox(height: AuraSpace.md),
        const AccentHexField(),
      ]),
    );
  }
}

/// "Your accent": type a colour like #FF5A5F. Applied when it is a valid
/// HEX code (on Done); Reset goes back to the palette's own accent.
class AccentHexField extends ConsumerStatefulWidget {
  const AccentHexField({super.key});

  @override
  ConsumerState<AccentHexField> createState() => _AccentHexFieldState();
}

class _AccentHexFieldState extends ConsumerState<AccentHexField> {
  late final _c = TextEditingController(text: ref.read(settingsProvider).accentHex);
  bool _bad = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _apply(String raw) {
    final colour = parseHex(raw);
    if (raw.trim().isEmpty) return _reset();
    setState(() => _bad = colour == null);
    if (colour == null) return;
    final hex = toHex(colour);
    _c.text = hex;
    ref.read(settingsProvider.notifier)
        .update((x) => x.copyWith(accentHex: hex, colourFromArtwork: AuraPalette.byName(x.palette).ambient && x.colourFromArtwork));
  }

  void _reset() {
    _c.clear();
    setState(() => _bad = false);
    ref.read(settingsProvider.notifier).update((x) => x.copyWith(accentHex: ''));
  }

  @override
  Widget build(BuildContext context) {
    final a = Aura.of(context);
    final saved = ref.watch(settingsProvider.select((s) => s.accentHex));
    final shown = parseHex(saved);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Your accent colour', style: T.body(15, weight: FontWeight.w600, color: a.text)),
      const SizedBox(height: AuraSpace.xxs),
      Text(
        _bad ? 'Use 6 hex digits, like #FF5A5F.' : 'A HEX code such as #FF5A5F. Made readable automatically.',
        style: T.body(12, color: _bad ? a.danger : a.text2),
      ),
      const SizedBox(height: AuraSpace.xs),
      Row(children: [
        Expanded(
          child: GlassField(
            key: const ValueKey('accent-hex'),
            controller: _c,
            hint: '#RRGGBB',
            maxLength: 7,
            errorColor: _bad,
            textInputAction: TextInputAction.done,
            onSubmitted: _apply,
            prefix: Padding(
              padding: const EdgeInsets.only(left: AuraSpace.sm, right: AuraSpace.xs),
              child: AnimatedContainer(
                duration: AuraMotion.normal,
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: shown ?? a.accent,
                  border: Border.all(color: a.hairline),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: AuraSpace.xs),
        GlassPill(key: const ValueKey('accent-apply'), label: 'Apply', height: 44, fontSize: 13, onTap: () => _apply(_c.text)),
        if (saved.isNotEmpty) ...[
          const SizedBox(width: AuraSpace.xs),
          GlassPill(key: const ValueKey('accent-reset'), label: 'Reset', height: 44, fontSize: 13, onTap: _reset),
        ],
      ]),
    ]);
  }
}

/// Background, glow and accent of a palette in one small disc.
class _Swatch extends StatelessWidget {
  const _Swatch(this.c);
  final AuraColors c;

  @override
  Widget build(BuildContext context) => Container(
        width: 16,
        height: 16,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withValues(alpha: 0.4)),
          gradient: SweepGradient(colors: [c.background, c.tint, c.accent, c.warm ?? c.accent, c.background]),
        ),
      );
}

/// A small picture of a signature look: art melting into its wash (or onto
/// white), two text lines, a hero play button and a floating dock.
class _LookCard extends StatelessWidget {
  const _LookCard({super.key, required this.palette, required this.selected, required this.onTap});
  final AuraPalette palette;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = AuraColors.palette(palette);
    final a = Aura.of(context);
    final light = !c.isDark;
    const art = [Color(0xFF8FA98A), Color(0xFFC9B68E), Color(0xFF6E8B9E)];
    final ink = c.text;
    Widget line(double w, double o) => Container(
          width: w,
          height: 6,
          decoration: BoxDecoration(color: ink.withValues(alpha: o), borderRadius: BorderRadius.circular(3)),
        );
    return Pressable(
      onTap: onTap,
      semanticLabel: '${palette.label}${selected ? ', selected' : ''}',
      child: AnimatedContainer(
        duration: AuraMotion.of(context, AuraMotion.normal),
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: selected ? a.text : a.hairline, width: selected ? 2 : 1),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: SizedBox(
              height: 150,
              child: Stack(fit: StackFit.expand, children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0, 0.42, 0.62],
                      colors: light ? [art[0], art[1], Colors.white] : [art[0], art[1], const Color(0xFF4F5A4C)],
                    ),
                  ),
                ),
                Positioned(
                  left: 10,
                  right: 10,
                  bottom: 34,
                  child: Row(children: [
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [line(52, 0.95), const SizedBox(height: 4), line(34, 0.6)])),
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: c.hero),
                      child: Icon(LI.play, size: 10, color: c.onHero),
                    ),
                  ]),
                ),
                Positioned(
                  left: 8,
                  right: 8,
                  bottom: 8,
                  child: Row(children: [
                    Expanded(
                      child: Container(
                        height: 16,
                        decoration: BoxDecoration(
                          color: light ? Colors.white.withValues(alpha: 0.9) : Colors.white.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: light ? Colors.black12 : Colors.white24, width: 0.5),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: light ? Colors.white : AuraColors.signatureRed,
                        border: Border.all(color: light ? Colors.black12 : Colors.transparent, width: 0.5),
                      ),
                      child: Icon(LI.search, size: 8, color: light ? AuraColors.signatureRed : Colors.white),
                    ),
                  ]),
                ),
              ]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AuraSpace.xs, AuraSpace.xs, AuraSpace.xs, AuraSpace.xxs),
            child: Row(children: [
              Expanded(child: Text(palette.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(13, weight: FontWeight.w600, color: a.text))),
              if (selected) Icon(LI.check, size: 16, color: a.text),
            ]),
          ),
        ]),
      ),
    );
  }
}
