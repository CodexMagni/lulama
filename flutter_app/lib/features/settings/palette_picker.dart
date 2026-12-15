import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/logic/validators.dart';
import '../../core/theme/aura.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass.dart';
import '../../data/repositories/settings_repository.dart';

/// LULAMA's colour sets as swatch pills, then the user's own accent colour
/// as a HEX code. Picking either also turns off "Colour from artwork".
class PalettePicker extends ConsumerWidget {
  const PalettePicker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final now = AuraPalette.byName(s.palette);
    return Padding(
      padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.md, AuraSpace.lg, AuraSpace.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Colours', style: T.body(15, weight: FontWeight.w600, color: Aura.of(context).text)),
        const SizedBox(height: AuraSpace.xs),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final p in AuraPalette.values)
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
    ref.read(settingsProvider.notifier).update((x) => x.copyWith(accentHex: hex, colourFromArtwork: false));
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
        _bad ? 'Use 6 hex digits, like #FF5A5F.' : 'A HEX code such as #FF5A5F. Made readable on dark automatically.',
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
