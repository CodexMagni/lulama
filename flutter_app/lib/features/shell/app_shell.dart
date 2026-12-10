import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/aura.dart';
import '../../audio/player_controller.dart';
import '../../core/skins/skin_config.dart';
import '../../core/theme/icons.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/artwork.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/pressable.dart';
import '../../data/repositories/settings_repository.dart';
import '../../core/theme/motion.dart';

/// Space the floating nav + mini player take at the bottom of tab pages.
double shellBottomInset(BuildContext context, {required bool hasMini}) =>
    MediaQuery.paddingOf(context).bottom + 16 + 54 + (hasMini ? 56 : 0) + 8;

class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tone = ref.watch(skinProvider.select((s) => s.tone));
    final hasTrack = ref.watch(currentTrackProvider.select((t) => t != null));
    return Scaffold(
      backgroundColor: tone,
      extendBody: true,
      body: Stack(
        children: [
          Positioned.fill(child: shell),
          Positioned(
            left: 16,
            right: 16,
            bottom: MediaQuery.paddingOf(context).bottom + 12,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedSwitcher(
                  duration: LulamaTokens.ui,
                  transitionBuilder: (c, a) => SizeTransition(sizeFactor: a, child: FadeTransition(opacity: a, child: c)),
                  child: hasTrack
                      ? const Padding(padding: EdgeInsets.only(bottom: AuraSpace.xs), child: MiniPlayer())
                      : const SizedBox(width: double.infinity),
                ),
                GlassNav(index: shell.currentIndex, onTap: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItem {
  const _NavItem(this.icon, this.label);
  final IconData icon;
  final String label;
}

const _items = [
  _NavItem(LI.home, 'Home'),
  _NavItem(LI.library, 'Library'),
  _NavItem(LI.playlists, 'Playlists'),
  _NavItem(LI.search, 'Search'),
  _NavItem(LI.settings, 'Settings'),
];

/// Floating glass nav (7.3): the active item expands into a lime pill. The
/// pill glides to the new tab with a spring, the old tab shrinks as the new
/// one grows, and the selected icon pops (overshoot + small tilt).
class GlassNav extends ConsumerWidget {
  const GlassNav({super.key, required this.index, required this.onTap});
  final int index;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final skin = ref.watch(skinProvider);
    if (skin.nav == NavStyle.orbit) return _OrbitNav(index: index, onTap: onTap, skin: skin);
    final iconsOnly = skin.nav == NavStyle.iconsOnly;
    // Tab indicator follows Motion Studio (navigation motion, speed, reduce).
    final reduce = MediaQuery.of(context).disableAnimations || !Motion.prefs.navigation || Motion.reduced;
    final slide = reduce ? Duration.zero : Motion.expressive;
    const spring = Cubic(0.34, 1.36, 0.64, 1); // gentle overshoot
    final n = _items.length;
    return Glass(
      radius: 999,
      fill: Color.alphaBlend(const Color(0x14FFFFFF), skin.tone.withValues(alpha: 0.82)),
      sigma: 20,
      child: SizedBox(
        height: 54,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AuraSpace.xs),
          child: LayoutBuilder(builder: (context, c) {
            // Same split as before (selected = 2 shares) but as animatable widths.
            final unit = c.maxWidth / (n + (iconsOnly ? 0 : 1));
            double widthOf(int i) => i == index && !iconsOnly ? unit * 2 : unit;
            double leftOf(int i) => [for (var j = 0; j < i; j++) widthOf(j)].fold(0.0, (a, b) => a + b);
            final pillW = iconsOnly ? 46.0 : widthOf(index) - 8;
            final pillLeft = leftOf(index) + (widthOf(index) - pillW) / 2;
            return Stack(alignment: Alignment.centerLeft, children: [
              AnimatedPositioned(
                duration: slide,
                curve: spring,
                left: pillLeft,
                width: pillW,
                top: 6,
                bottom: 6,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Aura.of(context).primary,
                    borderRadius: BorderRadius.circular(AuraRadius.full),
                    boxShadow: [BoxShadow(color: (Aura.of(context).warm ?? skin.accent).withValues(alpha: 0.35), blurRadius: 18)],
                  ),
                ),
              ),
              Row(children: [
                for (var i = 0; i < n; i++)
                  AnimatedContainer(
                    // No overshoot here: the widths must always sum to the bar.
                    duration: slide,
                    curve: Curves.easeOutCubic,
                    width: widthOf(i),
                    child: Pressable(
                      onTap: () => onTap(i),
                      semanticLabel: '${_items[i].label} tab${i == index ? ', selected' : ''}',
                      child: SizedBox(
                        height: 54,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _PopIcon(
                              icon: _items[i].icon,
                              selected: i == index,
                              color: i == index ? Aura.of(context).onPrimary : Colors.white,
                              reduce: reduce,
                            ),
                            if (!iconsOnly)
                              // Label unfolds from the icon on the selected tab.
                              ClipRect(
                                child: AnimatedAlign(
                                  duration: slide,
                                  curve: Curves.easeOutCubic,
                                  alignment: Alignment.centerLeft,
                                  widthFactor: i == index ? 1 : 0,
                                  child: AnimatedOpacity(
                                    duration: reduce ? Duration.zero : LulamaTokens.ui,
                                    opacity: i == index ? 1 : 0,
                                    child: Padding(
                                      padding: const EdgeInsets.only(left: AuraSpace.xs),
                                      child: ConstrainedBox(
                                        constraints: BoxConstraints(maxWidth: math.max(0, unit * 2 - 8 - 23 - 8 - 28)),
                                        child: Text(_items[i].label,
                                            maxLines: 1,
                                            overflow: TextOverflow.fade,
                                            softWrap: false,
                                            style: T.body(16, weight: FontWeight.w600, color: Aura.of(context).onPrimary)),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ]),
            ]);
          }),
        ),
      ),
    );
  }
}

/// Nav icon that springs (scale overshoot + a little tilt) when it becomes
/// selected, and eases its colour.
class _PopIcon extends StatelessWidget {
  const _PopIcon({required this.icon, required this.selected, required this.color, required this.reduce});
  final IconData icon;
  final bool selected;
  final Color color;
  final bool reduce;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        // A new key per selection replays the pop from 0 each time.
        key: ValueKey(selected),
        tween: Tween(begin: selected && !reduce ? 0 : 1, end: 1),
        duration: reduce ? Duration.zero : Motion.expressive * 1.33,
        curve: Curves.linear,
        builder: (_, t, child) {
          final s = selected ? 0.7 + 0.3 * Curves.elasticOut.transform(t) : 1.0;
          final tilt = selected ? math.sin(t * math.pi) * 0.22 * (1 - t) : 0.0;
          return Transform.rotate(angle: tilt, child: Transform.scale(scale: s, child: child));
        },
        child: TweenAnimationBuilder<Color?>(
          tween: ColorTween(end: color),
          duration: reduce ? Duration.zero : LulamaTokens.ui,
          builder: (_, c, _) => Icon(icon, size: 21, color: c),
        ),
      );
}

/// Glass mini player (60 px): round art, title/artist, lime play.
class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key, this.progressRing = false});
  final bool progressRing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(currentTrackProvider);
    if (t == null) return const SizedBox.shrink();
    final playing = ref.watch(playingProvider).value ?? false;
    final skin = ref.watch(skinProvider);
    final player = ref.read(playerProvider);
    return Pressable(
      onTap: () => context.push('/now-playing'),
      scale: 0.98,
      semanticLabel: 'Now playing: ${t.title} by ${t.artist}. Open player',
      child: GestureDetector(
        onHorizontalDragEnd: (d) {
          final v = d.primaryVelocity ?? 0;
          if (v < -300) player.next();
          if (v > 300) player.previous();
        },
        onVerticalDragEnd: (d) {
          if ((d.primaryVelocity ?? 0) < -300) context.push('/now-playing');
        },
        child: Glass(
          radius: 999,
          fill: Color.alphaBlend(const Color(0x1AFFFFFF), skin.tone.withValues(alpha: 0.78)),
          child: SizedBox(
            height: 56,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(AuraSpace.xs, AuraSpace.xs, AuraSpace.xs, AuraSpace.xs),
              child: Row(
                children: [
                  Artwork(track: t, size: 42, circle: true),
                  const SizedBox(width: AuraSpace.sm),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(17, weight: FontWeight.w600)),
                        Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(14, color: Aura.of(context).text2)),
                      ],
                    ),
                  ),
                  _PlayCircle(playing: playing, onTap: player.toggle, accent: Aura.of(context).primary, onAccent: Aura.of(context).onPrimary),
                  Pressable(
                    onTap: player.next,
                    semanticLabel: 'Next song',
                    child: const SizedBox(width: 44, height: 42, child: Icon(LI.next, color: Colors.white, size: 20)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PlayCircle extends ConsumerWidget {
  const _PlayCircle({required this.playing, required this.onTap, required this.accent, required this.onAccent});
  final bool playing;
  final VoidCallback onTap;
  final Color accent;
  final Color onAccent;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Pressable(
        onTap: onTap,
        semanticLabel: playing ? 'Pause' : 'Play',
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
          child: Icon(playing ? LI.pause : LI.play, color: onAccent, size: 19),
        ),
      );
}


/// Orbit navigation: a floating glass capsule with a softly glowing edge.
/// The active tab sits inside a solid light circle that glides between
/// icons with a spring; the others rest as quiet outlines. Icons only, with
/// full labels for screen readers.
class _OrbitNav extends StatelessWidget {
  const _OrbitNav({required this.index, required this.onTap, required this.skin});
  final int index;
  final ValueChanged<int> onTap;
  final SkinConfig skin;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.of(context).disableAnimations || !Motion.prefs.navigation || Motion.reduced;
    final glide = reduce ? Duration.zero : Motion.expressive;
    const spring = Cubic(0.34, 1.3, 0.64, 1);
    const orb = 46.0;
    final n = _items.length;
    return DecoratedBox(
      // Glowing rim: a light-to-clear gradient stroke around the glass.
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AuraRadius.full),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0x80FFFFFF), Color(0x14FFFFFF), Color(0x40FFFFFF)],
        ),
        boxShadow: [BoxShadow(color: skin.glow.withValues(alpha: 0.35), blurRadius: 28, offset: const Offset(0, 10))],
      ),
      child: Padding(
        padding: const EdgeInsets.all(AuraSpace.xxs),
        child: Glass(
          radius: 999,
          sigma: 20,
          highlight: false,
          stroke: null,
          fill: Color.alphaBlend(const Color(0x10FFFFFF), skin.tone.withValues(alpha: 0.84)),
          child: SizedBox(
            height: 60,
            child: LayoutBuilder(builder: (context, c) {
              final slot = c.maxWidth / n;
              return Stack(children: [
                AnimatedPositioned(
                  duration: glide,
                  curve: spring,
                  left: slot * index + (slot - orb) / 2,
                  top: (60 - orb) / 2,
                  width: orb,
                  height: orb,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: LulamaTokens.paper,
                      boxShadow: [
                        BoxShadow(color: Colors.white.withValues(alpha: 0.28), blurRadius: 16),
                        BoxShadow(color: (Aura.of(context).warm ?? skin.accent).withValues(alpha: 0.3), blurRadius: 24, spreadRadius: -4),
                      ],
                    ),
                  ),
                ),
                Row(children: [
                  for (var i = 0; i < n; i++)
                    SizedBox(
                      width: slot,
                      child: Pressable(
                        onTap: () => onTap(i),
                        semanticLabel: '${_items[i].label} tab${i == index ? ', selected' : ''}',
                        child: SizedBox(
                          height: 60,
                          child: Center(
                            child: _PopIcon(
                              icon: _items[i].icon,
                              selected: i == index,
                              color: i == index ? LulamaTokens.ink : Colors.white.withValues(alpha: 0.72),
                              reduce: reduce,
                            ),
                          ),
                        ),
                      ),
                    ),
                ]),
              ]);
            }),
          ),
        ),
      ),
    );
  }
}
