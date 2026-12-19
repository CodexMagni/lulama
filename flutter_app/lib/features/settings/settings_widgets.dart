import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/aura.dart';
import '../../core/theme/icons.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/glass.dart';
import '../../data/repositories/settings_repository.dart';

// Settings building blocks. They match Home's cards (raised surface, thin
// outline, accent icons) and take every colour from the current skin.

/// A rounded card of settings, with a hairline between items.
class SettingsCard extends ConsumerWidget {
  const SettingsCard({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surface = ref.watch(skinProvider.select((s) => s.surface));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: LulamaTokens.pagePad),
      child: Material(
        color: surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AuraRadius.large),
          side: BorderSide(color: Aura.of(context).hairline),
        ),
        child: Column(
          children: [
            for (final (i, child) in children.indexed) ...[
              if (i > 0) Divider(height: 1, thickness: 1, indent: 16, endIndent: 16, color: Aura.of(context).hairline),
              child,
            ],
          ],
        ),
      ),
    );
  }
}

/// One line: optional accent icon, title, optional second line, then a
/// control or (when it opens something) an arrow.
class SettingsRow extends ConsumerWidget {
  const SettingsRow({super.key, required this.title, this.subtitle, this.icon, this.trailing, this.onTap});
  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = ref.watch(skinProvider.select((s) => s.accent));
    // Read as one item: title, detail, then its control.
    return MergeSemantics(
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AuraSpace.md, vertical: AuraSpace.sm),
            child: Row(
              children: [
                if (icon != null) ...[
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: accent.withValues(alpha: 0.14)),
                    child: Icon(icon, size: 18, color: accent),
                  ),
                  const SizedBox(width: AuraSpace.sm),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: T.body(15, weight: FontWeight.w500)),
                      if (subtitle != null) ...[
                        const SizedBox(height: AuraSpace.xxs),
                        Text(
                          subtitle!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: T.body(12.5, color: Aura.of(context).text2, height: 1.3),
                        ),
                      ],
                    ],
                  ),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: AuraSpace.sm),
                  trailing!,
                ] else if (onTap != null) ...[
                  const SizedBox(width: AuraSpace.xs),
                  Icon(LI.forward, color: Aura.of(context).text2, size: 18),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A row with an on/off switch.
class SettingsToggle extends StatelessWidget {
  const SettingsToggle({super.key, required this.title, required this.value, required this.onChanged, this.subtitle});
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => SettingsRow(
    title: title,
    subtitle: subtitle,
    // The row already reads the title out; an empty label avoids a repeat.
    trailing: GlassSwitch(value: value, label: '', onChanged: onChanged),
  );
}

/// A title with choice chips under it; the chips wrap on narrow screens.
class SettingsChoices<V> extends StatelessWidget {
  const SettingsChoices({
    super.key,
    required this.title,
    required this.options,
    required this.selected,
    required this.onPick,
    this.subtitle,
  });
  final String title;
  final String? subtitle;
  final List<(String, V)> options;
  final V selected;
  final ValueChanged<V> onPick;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(AuraSpace.md, AuraSpace.md, AuraSpace.md, AuraSpace.md),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: T.body(15, weight: FontWeight.w500)),
        if (subtitle != null) ...[const SizedBox(height: AuraSpace.xxs), Text(subtitle!, style: T.body(12.5, color: Aura.of(context).text2, height: 1.35))],
        const SizedBox(height: AuraSpace.sm),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (label, v) in options)
              GlassPill(label: label, height: 36, fontSize: 13.5, selected: v == selected, onTap: () => onPick(v)),
          ],
        ),
      ],
    ),
  );
}

/// A title and percentage with a slider under it (0–100 %).
class SettingsSlider extends ConsumerWidget {
  const SettingsSlider({super.key, required this.title, required this.value, required this.onChanged, this.divisions = 10});
  final String title;
  final double value;
  final int divisions;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = ref.watch(skinProvider.select((s) => s.accent));
    final percent = '${(value * 100).round()} %';
    return Padding(
      padding: const EdgeInsets.fromLTRB(AuraSpace.md, AuraSpace.md, AuraSpace.md, AuraSpace.xxs),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title, style: T.body(15, weight: FontWeight.w500)),
              ),
              Text(
                percent,
                style: T.body(13, color: Aura.of(context).text2).copyWith(fontFeatures: T.tabular),
              ),
            ],
          ),
          Slider(
            value: value.clamp(0.0, 1.0),
            padding: const EdgeInsets.symmetric(vertical: AuraSpace.sm),
            activeColor: accent,
            inactiveColor: Aura.of(context).text.withValues(alpha: 0.24),
            divisions: divisions,
            label: percent,
            semanticFormatterCallback: (v) => '$title ${(v * 100).round()} %',
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

/// Small explanation under a card.
class SettingsNote extends StatelessWidget {
  const SettingsNote(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(LulamaTokens.pagePad + 16, AuraSpace.sm, LulamaTokens.pagePad + 16, 0),
    child: Text(text, style: T.body(12.5, color: Aura.of(context).text2, height: 1.45)),
  );
}
