import 'package:material_ui/material_ui.dart';

import '../../data/models/track.dart';
import '../theme/aura.dart';
import '../theme/icons.dart';
import '../theme/motion.dart';
import '../utils/duration_format.dart';
import 'artwork.dart';
import 'pressable.dart';

/// AURA components: the only building blocks screens use. Colours, type,
/// spacing, radius and motion all come from aura.dart.

// ── Song row ───────────────────────────────────────────────────────────────

/// The one song row, used on every list. 64 dp tall (well over the 48 dp
/// touch target), artwork 48, title and artist, then time and a menu.
class AuraSongRow extends StatelessWidget {
  const AuraSongRow({
    super.key,
    required this.track,
    required this.onTap,
    this.onMore,
    this.subtitle,
    this.trailing,
    this.leading,
    this.playing = false,
    this.dimmed = false,
    this.showArt = true,
    this.divider = true,
  });

  static const height = 64.0;

  /// A hairline under the text column (inset: it starts at the text, not
  /// under the artwork).
  final bool divider;

  final Track track;
  final VoidCallback onTap;
  final VoidCallback? onMore;
  final String? subtitle;

  /// Replaces the duration (e.g. a drag handle).
  final Widget? trailing;

  /// Before the artwork (e.g. a track number).
  final Widget? leading;

  /// The song that is playing: title in the accent colour.
  final bool playing;

  /// Already played (Up Next history).
  final bool dimmed;
  final bool showArt;

  @override
  Widget build(BuildContext context) {
    final a = Aura.of(context);
    final row = Semantics(
      container: true,
      button: true,
      label: '${track.title} by ${track.artist}${playing ? ', playing' : ''}${dimmed ? ', played' : ''}',
      onTap: onTap,
      onLongPress: onMore,
      // The ⋯ and drag buttons stay reachable as their own nodes.
      explicitChildNodes: true,
      child: InkWell(
        // The Semantics above already offers tap and long press with the
        // song's name; without this TalkBack also stops on an empty button.
        excludeFromSemantics: true,
        onTap: onTap,
        onLongPress: onMore,
        child: SizedBox(
          height: height,
          child: Padding(
            padding: const EdgeInsets.only(left: AuraSpace.page, right: AuraSpace.xs),
            child: Row(children: [
              if (leading != null) ...[leading!, const SizedBox(width: AuraSpace.sm)],
              if (showArt) ...[
                Artwork(track: track, size: 48, radius: 9),
                const SizedBox(width: AuraSpace.sm),
              ],
              Expanded(
                child: DecoratedBox(
                  decoration: BoxDecoration(border: divider ? Border(bottom: BorderSide(color: a.hairline, width: 0.8)) : null),
                  child: Row(children: [
                    Expanded(
                      child: ExcludeSemantics(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              track.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AuraType.body.copyWith(color: playing ? a.accent : a.text, fontWeight: FontWeight.w600, fontVariations: const [FontVariation('wght', 600)]),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              subtitle ?? track.artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AuraType.caption.copyWith(color: a.text2),
                            ),
                          ],
                        ),
                      ),
                    ),
                    trailing ??
                        Padding(
                          padding: const EdgeInsets.only(left: AuraSpace.xs),
                          child: ExcludeSemantics(
                            child: Text(fmtMs(track.durationMs), style: AuraType.caption.copyWith(color: a.text2, fontFeatures: AuraType.tabular)),
                          ),
                        ),
                    if (onMore != null) AuraIconButton(icon: LI.more, label: 'More for ${track.title}', onTap: onMore, small: true),
                  ]),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
    return dimmed ? Opacity(opacity: 0.6, child: row) : row;
  }
}

// ── Album card and artist circle ───────────────────────────────────────────

/// Square cover with title and a quiet line under it. One tap target with a
/// single screen-reader label.
class AuraAlbumCard extends StatelessWidget {
  const AuraAlbumCard({super.key, required this.cover, required this.title, required this.subtitle, required this.onTap, this.width = 156});

  final Track? cover;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final double width;

  /// Card height for a given width: cover + gap + two text lines.
  static double heightFor(double width, [double textScale = 1]) => width + AuraSpace.xs + 44 * textScale;

  @override
  Widget build(BuildContext context) {
    final a = Aura.of(context);
    return Pressable(
      onTap: onTap,
      semanticLabel: 'Album $title, $subtitle',
      child: SizedBox(
        width: width,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AuraRadius.medium),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: a.isDark ? 0.28 : 0.14), blurRadius: 18, offset: const Offset(0, 8))],
            ),
            child: Artwork(track: cover, size: width, radius: AuraRadius.medium, cacheSize: (width * 2.5).round()),
          ),
          const SizedBox(height: AuraSpace.xs),
          Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AuraType.body.copyWith(color: a.text, fontWeight: FontWeight.w600)),
          Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: AuraType.caption.copyWith(color: a.text2)),
        ]),
      ),
    );
  }
}

/// Round portrait with the name centred below.
class AuraArtistCircle extends StatelessWidget {
  const AuraArtistCircle({super.key, required this.cover, required this.name, required this.onTap, this.size = 92});

  final Track? cover;
  final String name;
  final VoidCallback onTap;
  final double size;

  static double heightFor(double size, [double textScale = 1]) => size + AuraSpace.xs + 22 * textScale;

  @override
  Widget build(BuildContext context) {
    final a = Aura.of(context);
    return Pressable(
      onTap: onTap,
      semanticLabel: 'Artist $name',
      child: SizedBox(
        width: size,
        child: Column(children: [
          Artwork(track: cover, size: size, circle: true, cacheSize: (size * 2.5).round()),
          const SizedBox(height: AuraSpace.xs),
          Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: AuraType.caption.copyWith(color: a.text, fontWeight: FontWeight.w500)),
        ]),
      ),
    );
  }
}

// ── Section header ─────────────────────────────────────────────────────────

class AuraSectionHeader extends StatelessWidget {
  const AuraSectionHeader(this.title, {super.key, this.subtitle, this.trailing});
  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final a = Aura.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(AuraSpace.page, AuraSpace.lg, AuraSpace.xs, AuraSpace.xs),
      child: Row(children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: AuraType.heading.copyWith(color: a.text)),
              if (subtitle != null) Text(subtitle!, style: AuraType.caption.copyWith(color: a.text2)),
            ]),
          ),
        ),
        ?trailing,
      ]),
    );
  }
}

// ── Editorial headline ────────────────────────────────────────────────────

/// A headline with one word (or two) in the serif italic accent:
/// `EditorialText(lead: 'Up ', accent: 'next')`. Read out as plain text.
class EditorialText extends StatelessWidget {
  const EditorialText({super.key, this.lead = '', required this.accent, this.trail = '', required this.style, this.header = false, this.maxLines});
  final String lead;
  final String accent;
  final String trail;

  /// Style of the plain words; the accent takes its size.
  final TextStyle style;
  final bool header;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final a = Aura.of(context);
    final size = style.fontSize ?? 16;
    final text = Text.rich(
      TextSpan(children: [
        if (lead.isNotEmpty) TextSpan(text: lead),
        TextSpan(
          text: accent,
          // Serif italics look smaller than Inter at the same size. The
          // Ambient looks keep the same clean type, in bold.
          style: a.editorial
              ? AuraType.editorial(size * 1.08).copyWith(color: a.warm ?? a.accent, height: style.height)
              : TextStyle(color: a.accent, fontWeight: FontWeight.w700),
        ),
        if (trail.isNotEmpty) TextSpan(text: trail),
      ]),
      style: style.copyWith(color: style.color ?? a.text),
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
    );
    return header ? Semantics(header: true, child: text) : text;
  }
}

// ── Buttons ────────────────────────────────────────────────────────────────

/// Icon button with a 48 dp target and a spoken label.
class AuraIconButton extends StatelessWidget {
  const AuraIconButton({super.key, required this.icon, required this.label, required this.onTap, this.small = false, this.filled = false, this.selected = false});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool small;

  /// Accent circle (the main action of a screen).
  final bool filled;

  /// On/off state (shuffle, repeat): accent colour when on.
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final a = Aura.of(context);
    final size = small ? AuraIcon.small : AuraIcon.large;
    final color = filled ? a.onPrimary : (selected ? a.accent : (onTap == null ? a.text3 : a.text2));
    return Semantics(
      container: true,
      button: true,
      enabled: onTap != null,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        child: Pressable(
          onTap: onTap,
          child: SizedBox.square(
            dimension: AuraIcon.target,
            child: Center(
              child: filled
                  ? Container(
                      width: AuraIcon.target,
                      height: AuraIcon.target,
                      decoration: BoxDecoration(color: a.primary, shape: BoxShape.circle),
                      child: Icon(icon, size: size, color: color),
                    )
                  : Icon(icon, size: size, color: color),
            ),
          ),
        ),
      ),
    );
  }
}

/// Pill button. Primary: solid fill (cream in Violet + Peach). Secondary:
/// card fill and outline.
class AuraButton extends StatelessWidget {
  const AuraButton.primary({super.key, required this.label, required this.onTap, this.icon, this.expand = false}) : primary = true;
  const AuraButton.secondary({super.key, required this.label, required this.onTap, this.icon, this.expand = false}) : primary = false;

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool primary;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final a = Aura.of(context);
    final fg = primary ? a.onPrimary : a.text;
    return Semantics(
      container: true,
      button: true,
      enabled: onTap != null,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: Opacity(
          opacity: onTap == null ? 0.5 : 1,
          child: Container(
            height: AuraIcon.target,
            padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
            decoration: BoxDecoration(
              color: primary ? a.primary : a.card,
              boxShadow: primary ? [BoxShadow(color: (a.warm ?? a.accent).withValues(alpha: 0.22), blurRadius: 18)] : null,
              borderRadius: BorderRadius.circular(AuraRadius.full),
              border: primary ? null : Border.all(color: a.hairline),
            ),
            child: Row(
              mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[Icon(icon, size: AuraIcon.small, color: fg), const SizedBox(width: AuraSpace.xs)],
                Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AuraType.body.copyWith(color: fg, fontWeight: FontWeight.w600))),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Filter or option chip. 36 dp to look at, 48 dp to touch.
class AuraChip extends StatelessWidget {
  const AuraChip({super.key, required this.label, required this.selected, required this.onTap, this.icon});
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final a = Aura.of(context);
    final fg = selected ? a.onPrimary : a.text;
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: SizedBox(
          height: AuraIcon.target,
          child: Center(
            child: AnimatedContainer(
              duration: AuraMotion.of(context, AuraMotion.fast),
              curve: AuraMotion.standard,
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: AuraSpace.md),
              decoration: BoxDecoration(
                color: selected ? a.primary : a.card,
                borderRadius: BorderRadius.circular(AuraRadius.full),
                border: Border.all(color: selected ? a.primary : a.hairline),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (icon != null) ...[Icon(icon, size: AuraIcon.small - 4, color: fg), const SizedBox(width: AuraSpace.xxs)],
                Text(label, style: AuraType.caption.copyWith(color: fg, fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Surfaces ───────────────────────────────────────────────────────────────

/// Level-2 surface: a calm card with a faint artwork tint.
class AuraCard extends StatelessWidget {
  const AuraCard({super.key, required this.child, this.padding = const EdgeInsets.all(AuraSpace.md), this.radius = AuraRadius.medium});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final a = Aura.of(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: a.card,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: a.hairline),
      ),
      child: child,
    );
  }
}

/// Level-3 surface: a bottom sheet (menus, options).
Future<R?> showAuraSheet<R>(BuildContext context, {required WidgetBuilder builder}) => showModalBottomSheet<R>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black54,
      builder: (ctx) {
        final a = Aura.of(ctx);
        return Container(
          decoration: BoxDecoration(
            color: a.raised,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AuraRadius.large)),
            border: Border(top: BorderSide(color: a.hairline)),
          ),
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
          child: SafeArea(
            top: false,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const SizedBox(height: AuraSpace.xs),
              Container(width: 40, height: 4, decoration: BoxDecoration(color: a.text3, borderRadius: BorderRadius.circular(AuraRadius.full))),
              Flexible(child: Material(type: MaterialType.transparency, child: builder(ctx))),
            ]),
          ),
        );
      },
    );

/// Toast at the bottom, above the mini player. With [actionLabel] (e.g.
/// "Undo") it stays a little longer.
void showAuraToast(BuildContext context, String message, {String? actionLabel, VoidCallback? onAction}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  final a = Aura.of(context);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message, style: AuraType.body.copyWith(color: a.isDark ? const Color(0xFF16141A) : Colors.white, fontWeight: FontWeight.w500)),
      backgroundColor: a.isDark ? const Color(0xFFF4F2F5) : const Color(0xFF16141A),
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.fromLTRB(AuraSpace.page, 0, AuraSpace.page, 120),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AuraRadius.medium)),
      duration: Duration(milliseconds: actionLabel == null ? 1800 : 4000),
      action: actionLabel == null
          ? null
          : SnackBarAction(
              label: actionLabel,
              textColor: readableOn(a.accent, a.isDark ? const Color(0xFFF4F2F5) : const Color(0xFF16141A)),
              onPressed: () {
                Motion.tap();
                onAction?.call();
              },
            ),
    ));
}

// ── States ─────────────────────────────────────────────────────────────────

class AuraEmptyState extends StatelessWidget {
  const AuraEmptyState({super.key, required this.icon, required this.title, required this.message, this.action});
  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final a = Aura.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AuraSpace.xl, vertical: AuraSpace.xxl),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(color: a.card, shape: BoxShape.circle, border: Border.all(color: a.hairline)),
          child: Icon(icon, size: AuraIcon.large, color: a.accent),
        ),
        const SizedBox(height: AuraSpace.md),
        Text(title, textAlign: TextAlign.center, style: AuraType.title.copyWith(color: a.text)),
        const SizedBox(height: AuraSpace.xs),
        Text(message, textAlign: TextAlign.center, style: AuraType.body.copyWith(color: a.text2)),
        if (action != null) ...[const SizedBox(height: AuraSpace.lg), action!],
      ]),
    );
  }
}

class AuraErrorState extends StatelessWidget {
  const AuraErrorState({super.key, required this.message, this.onRetry});
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => AuraEmptyState(
        icon: LI.close,
        title: 'Something went wrong',
        message: message,
        action: onRetry == null ? null : AuraButton.secondary(label: 'Try again', onTap: onRetry),
      );
}

/// Grey placeholder rows while something loads. A slow pulse; still when
/// motion is reduced.
class AuraSkeleton extends StatefulWidget {
  const AuraSkeleton({super.key, this.rows = 6});
  final int rows;
  @override
  State<AuraSkeleton> createState() => _AuraSkeletonState();
}

class _AuraSkeletonState extends State<AuraSkeleton> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AuraMotion.reduced(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = Aura.of(context);
    Widget bar(double w, double h) => Container(
          width: w,
          height: h,
          decoration: BoxDecoration(color: a.card, borderRadius: BorderRadius.circular(AuraRadius.small)),
        );
    return Semantics(
      label: 'Loading',
      child: FadeTransition(
        opacity: Tween(begin: 0.55, end: 1.0).animate(_c),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < widget.rows; i++)
            SizedBox(
              height: AuraSongRow.height,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AuraSpace.page),
                child: Row(children: [
                  bar(48, 48),
                  const SizedBox(width: AuraSpace.md),
                  Expanded(
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      bar(160, 12),
                      const SizedBox(height: AuraSpace.xs),
                      bar(100, 10),
                    ]),
                  ),
                ]),
              ),
            ),
        ]),
      ),
    );
  }
}
