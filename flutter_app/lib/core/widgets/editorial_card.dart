import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/aura.dart';
import '../../data/models/track.dart';
import '../../data/repositories/settings_repository.dart';
import '../theme/icons.dart';
import '../theme/motion.dart';
import '../theme/tokens.dart';
import '../theme/typography.dart';
import 'artwork.dart';
import 'pressable.dart';

/// Magazine-style feature card: a warm paper panel with a heavy uppercase
/// headline on the left and the artwork bleeding off the right edge, cut on
/// a diagonal, with a big figure in its corner. Used for LULAMA's "pick"
/// moments (Home, Smart Mix) so they stand apart from ordinary lists.
class EditorialCard extends ConsumerWidget {
  const EditorialCard({
    super.key,
    required this.tag,
    required this.title,
    required this.art,
    this.highlight,
    this.meta,
    this.figure,
    this.primaryLabel = 'PLAY',
    this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
    this.onTap,
    this.semanticLabel,
  });

  /// Small chip text, e.g. "NEVER PLAYED".
  final String tag;

  /// Headline (shown upper-case).
  final String title;

  /// Artwork source.
  final Track art;

  /// Accent line with a ▸, e.g. the artist.
  final String? highlight;

  /// Quiet detail line, e.g. "Album · 2019".
  final String? meta;

  /// Big corner figure on the artwork, e.g. "3:42".
  final String? figure;

  final String primaryLabel;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Colours follow the current skin: headline and dark pill in the skin's
    // background tone, the ▸ line in its glow colour.
    final skin = ref.watch(skinProvider);
    final ink = skin.tone.computeLuminance() < 0.05 ? skin.tone : LulamaTokens.midnight;
    final mark = skin.glow;
    return Semantics(
      container: true,
      label: semanticLabel,
      child: Pressable(
        onTap: onTap,
        scale: 0.985,
        child: LayoutBuilder(builder: (context, c) {
          final w = c.maxWidth;
          const h = 204.0;
          final artW = w * 0.5;
          return Container(
            height: h,
            decoration: BoxDecoration(
              color: LulamaTokens.paper,
              borderRadius: BorderRadius.circular(AuraRadius.large),
              boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 30, offset: Offset(0, 14))],
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(children: [
              // Artwork, cut on a diagonal so the text side reads first.
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                width: artW,
                child: ClipPath(
                  clipper: const _Diagonal(),
                  child: Stack(fit: StackFit.expand, children: [
                    AnimatedSwitcher(
                      duration: Motion.artwork ? Motion.expressive : Duration.zero,
                      child: Artwork(key: ValueKey(art.albumId), track: art, radius: 0, cacheSize: (artW * 2.5).round()),
                    ),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: [0.45, 1],
                          colors: [Color(0x00000000), Color(0x99000000)],
                        ),
                      ),
                    ),
                    if (figure != null)
                      Positioned(
                        right: 14,
                        bottom: 10,
                        child: Text(figure!, style: T.editorial(30, color: Colors.white).copyWith(fontFeatures: T.tabular)),
                      ),
                  ]),
                ),
              ),
              // Text column.
              Positioned(
                left: 18,
                top: 18,
                // 11 + the 5 dp of transparent touch area under the 38 dp
                // pills (48 dp targets) = the pills drawn 16 dp from the edge.
                bottom: 11,
                width: w * 0.56,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: AuraSpace.xs, vertical: AuraSpace.xxs),
                    color: const Color(0xFFE2DDD8),
                    child: Text(tag.toUpperCase(), style: T.tag(color: ink)),
                  ),
                  const SizedBox(height: AuraSpace.sm),
                  Text(title.toUpperCase(), maxLines: 2, overflow: TextOverflow.ellipsis, style: T.editorial(25, color: ink)),
                  if (highlight != null) ...[
                    const SizedBox(height: AuraSpace.xs),
                    Row(children: [
                      Icon(Icons.play_arrow_rounded, size: 14, color: mark),
                      const SizedBox(width: AuraSpace.xxs),
                      Flexible(
                        child: Text(highlight!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: T.body(13, weight: FontWeight.w700, color: ink)),
                      ),
                    ]),
                  ],
                  if (meta != null) ...[
                    const SizedBox(height: AuraSpace.xxs),
                    Text(meta!, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(12, color: LulamaTokens.slate)),
                  ],
                  const Spacer(),
                  // Narrow cards: the pills share the width and only their
                  // words shrink, so each keeps a full 48 dp touch target.
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Flexible(child: _Pill(label: primaryLabel, dark: true, ink: ink, onTap: onPrimary)),
                    if (secondaryLabel != null) ...[
                      const SizedBox(width: AuraSpace.xs),
                      Flexible(child: _Pill(label: secondaryLabel!, dark: false, ink: ink, onTap: onSecondary)),
                    ],
                  ]),
                ]),
              ),
            ]),
          );
        }),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.dark, required this.ink, this.onTap});
  final String label;
  final bool dark;
  final Color ink;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        semanticLabel: label,
        child: Container(
          height: 38,
          padding: EdgeInsets.symmetric(horizontal: dark ? 14 : AuraSpace.md),
          decoration: BoxDecoration(
            color: dark ? ink : const Color(0xFFE2DDD8),
            borderRadius: BorderRadius.circular(AuraRadius.small),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(label.toUpperCase(), style: T.editorial(15, color: dark ? Colors.white : ink)),
              if (dark) ...[
                const SizedBox(width: AuraSpace.xs),
                const Icon(LI.play, size: 14, color: Colors.white),
              ],
            ]),
          ),
        ),
      );
}

/// Left edge runs from 30 % in at the top to the corner at the bottom.
class _Diagonal extends CustomClipper<Path> {
  const _Diagonal();

  @override
  Path getClip(Size s) => Path()
    ..moveTo(s.width * 0.3, 0)
    ..lineTo(s.width, 0)
    ..lineTo(s.width, s.height)
    ..lineTo(0, s.height)
    ..close();

  @override
  bool shouldReclip(_Diagonal old) => false;
}
