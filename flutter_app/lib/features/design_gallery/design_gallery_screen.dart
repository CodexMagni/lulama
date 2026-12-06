import 'package:material_ui/material_ui.dart';

import '../../core/theme/aura.dart';
import '../../core/theme/icons.dart';
import '../../core/widgets/aura_components.dart';
import '../../core/widgets/common.dart';
import '../../data/models/track.dart';

/// Hidden developer page (About → tap the version 7 times): every AURA token
/// and component on one screen, drawn with the colours of the song playing
/// now, with live contrast ratios. Nothing here changes any setting.
class DesignGalleryScreen extends StatefulWidget {
  const DesignGalleryScreen({super.key});

  @override
  State<DesignGalleryScreen> createState() => _DesignGalleryScreenState();
}

class _DesignGalleryScreenState extends State<DesignGalleryScreen> {
  var _chip = 0;
  var _moved = false;

  static const _sample = Track(id: -1, uri: '', title: 'Sample song', artist: 'Sample artist', album: 'Sample album', albumId: -1, durationMs: 214000);

  @override
  Widget build(BuildContext context) {
    final a = Aura.of(context);
    return Scaffold(
      backgroundColor: a.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: AuraSpace.xxl),
          children: [
            const ScreenHeader(title: 'Design gallery'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AuraSpace.page),
              child: Text('AURA tokens and components, in the colours of the song playing now.', style: AuraType.caption.copyWith(color: a.text2)),
            ),
            const AuraSectionHeader('Colour', subtitle: 'Contrast against the background'),
            for (final (name, c) in [
              ('background', a.background),
              ('card', a.card),
              ('raised', a.raised),
              ('text', a.text),
              ('text2', a.text2),
              ('text3', a.text3),
              ('accent', a.accent),
              ('tint', a.tint),
              ('danger', a.danger),
            ])
              _Swatch(name: name, color: c, ratio: contrast(Color.alphaBlend(c, a.background), a.background)),
            _Swatch(name: 'onAccent on accent', color: a.onAccent, ratio: contrast(a.onAccent, a.accent), on: a.accent),
            const AuraSectionHeader('Type'),
            for (final (name, s) in [
              ('display 28', AuraType.display),
              ('title 20', AuraType.title),
              ('heading 16', AuraType.heading),
              ('body 15', AuraType.body),
              ('caption 12.5', AuraType.caption),
            ])
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AuraSpace.page, vertical: AuraSpace.xxs),
                child: Text(name, style: s.copyWith(color: a.text)),
              ),
            const AuraSectionHeader('Spacing'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AuraSpace.page),
              child: Wrap(spacing: AuraSpace.sm, runSpacing: AuraSpace.sm, crossAxisAlignment: WrapCrossAlignment.end, children: [
                for (final v in AuraSpace.all)
                  Column(mainAxisSize: MainAxisSize.min, children: [
                    Container(width: v, height: v, color: a.accent),
                    const SizedBox(height: AuraSpace.xxs),
                    Text(v.toStringAsFixed(0), style: AuraType.caption.copyWith(color: a.text2)),
                  ]),
              ]),
            ),
            const AuraSectionHeader('Radius'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AuraSpace.page),
              child: Row(children: [
                for (final (name, r) in [('small', AuraRadius.small), ('medium', AuraRadius.medium), ('large', AuraRadius.large), ('full', AuraRadius.full)]) ...[
                  Expanded(
                    child: Column(children: [
                      Container(height: 56, decoration: BoxDecoration(color: a.card, borderRadius: BorderRadius.circular(r), border: Border.all(color: a.hairline))),
                      const SizedBox(height: AuraSpace.xxs),
                      Text(name, style: AuraType.caption.copyWith(color: a.text2)),
                    ]),
                  ),
                  if (name != 'full') const SizedBox(width: AuraSpace.sm),
                ],
              ]),
            ),
            AuraSectionHeader('Motion', subtitle: AuraMotion.reduced(context) ? 'Reduce motion is on: changes are instant' : 'Tap to move with each curve'),
            for (final (name, d, curve) in [
              ('fast 150 · standard', AuraMotion.fast, AuraMotion.standard),
              ('normal 250 · standard', AuraMotion.normal, AuraMotion.standard),
              ('slow 450 · spring', AuraMotion.slow, AuraMotion.spring),
            ])
              InkWell(
                onTap: () => setState(() => _moved = !_moved),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AuraSpace.page, vertical: AuraSpace.xs),
                  child: Row(children: [
                    SizedBox(width: 160, child: Text(name, style: AuraType.caption.copyWith(color: a.text2))),
                    Expanded(
                      child: AnimatedAlign(
                        alignment: _moved ? Alignment.centerRight : Alignment.centerLeft,
                        duration: AuraMotion.of(context, d),
                        curve: curve,
                        child: Container(width: 24, height: 24, decoration: BoxDecoration(color: a.accent, shape: BoxShape.circle)),
                      ),
                    ),
                  ]),
                ),
              ),
            const AuraSectionHeader('Icons', subtitle: '20 and 24, in a 48 dp target'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AuraSpace.xs),
              child: Wrap(children: [
                for (final i in [LI.play, LI.pause, LI.next, LI.prev, LI.shuffle, LI.repeat, LI.heart, LI.search, LI.more])
                  AuraIconButton(icon: i, label: 'Icon sample', onTap: () {}),
                AuraIconButton(icon: LI.heart, label: 'Selected sample', selected: true, onTap: () {}),
                AuraIconButton(icon: LI.play, label: 'Filled sample', filled: true, onTap: () {}),
              ]),
            ),
            const AuraSectionHeader('Buttons and chips'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AuraSpace.page),
              child: Wrap(spacing: AuraSpace.sm, runSpacing: AuraSpace.sm, children: [
                AuraButton.primary(label: 'Primary', onTap: () {}),
                AuraButton.secondary(label: 'Secondary', onTap: () {}),
                for (final (i, c) in ['Songs', 'Albums', 'Artists'].indexed) AuraChip(label: c, selected: _chip == i, onTap: () => setState(() => _chip = i)),
              ]),
            ),
            const AuraSectionHeader('Song row'),
            AuraSongRow(track: _sample, onTap: () {}, onMore: () {}),
            AuraSongRow(track: _sample, onTap: () {}, onMore: () {}, playing: true),
            AuraSongRow(track: _sample, onTap: () {}, dimmed: true),
            const AuraSectionHeader('Album card and artist circle'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AuraSpace.page),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                AuraAlbumCard(cover: null, title: 'Sample album', subtitle: 'Sample artist · 2026', onTap: () {}, width: 140),
                const SizedBox(width: AuraSpace.md),
                AuraArtistCircle(cover: null, name: 'Sample artist', onTap: () {}),
              ]),
            ),
            const AuraSectionHeader('Card, sheet and toast'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AuraSpace.page),
              child: AuraCard(child: Text('Card surface', style: AuraType.body.copyWith(color: a.text))),
            ),
            const SizedBox(height: AuraSpace.sm),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AuraSpace.page),
              child: Wrap(spacing: AuraSpace.sm, runSpacing: AuraSpace.sm, children: [
                AuraButton.secondary(
                  label: 'Open a sheet',
                  onTap: () => showAuraSheet<void>(context, builder: (ctx) => Padding(
                        padding: const EdgeInsets.all(AuraSpace.lg),
                        child: Text('Sheet on the raised surface', style: AuraType.body.copyWith(color: Aura.of(ctx).text)),
                      )),
                ),
                AuraButton.secondary(label: 'Show a toast', onTap: () => showAuraToast(context, 'Removed from Up Next', actionLabel: 'Undo', onAction: () {})),
              ]),
            ),
            const AuraSectionHeader('States'),
            const AuraEmptyState(icon: LI.music, title: 'Nothing here yet', message: 'Empty states explain what to do next.'),
            AuraErrorState(message: 'Errors say what happened in plain words.', onRetry: () {}),
            const AuraSkeleton(rows: 2),
          ],
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.name, required this.color, required this.ratio, this.on});
  final String name;
  final Color color;
  final double ratio;
  final Color? on;

  @override
  Widget build(BuildContext context) {
    final a = Aura.of(context);
    final hex = '#${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AuraSpace.page, vertical: AuraSpace.xxs),
      child: Row(children: [
        Container(
          width: 40,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: on ?? color, borderRadius: BorderRadius.circular(AuraRadius.small), border: Border.all(color: a.hairline)),
          child: on == null ? null : Text('Aa', style: AuraType.caption.copyWith(color: color, fontWeight: FontWeight.w700)),
        ),
        const SizedBox(width: AuraSpace.sm),
        Expanded(child: Text(name, style: AuraType.body.copyWith(color: a.text))),
        Text('$hex  ${ratio.toStringAsFixed(1)}:1', style: AuraType.caption.copyWith(color: a.text2, fontFeatures: AuraType.tabular)),
      ]),
    );
  }
}
