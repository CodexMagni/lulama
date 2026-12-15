import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/aura.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/glass.dart';
import '../../data/repositories/settings_repository.dart';

/// LULAMA's colour sets as swatch pills. Picking one also turns off
/// "Colour from artwork".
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
      ]),
    );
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
