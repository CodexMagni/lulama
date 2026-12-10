import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/atmosphere/color_drift.dart';
import '../../core/theme/aura.dart';
import '../../audio/player_controller.dart';
import '../../core/atmosphere/atmosphere_controller.dart';
import '../../core/theme/icons.dart';
import '../../core/theme/motion.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/like_button.dart';
import '../../core/widgets/artwork.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/glass_progress_bar.dart';
import '../../core/widgets/pressable.dart';
import '../../data/models/track.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../common/track_tile.dart';
import 'now_playing_screen.dart' show showPlayerMenu;
import 'hotspots.dart';
import 'player_controls.dart';
import 'visualiser.dart';

/// The Orb: LULAMA's signature player. The artwork becomes a glowing sphere
/// floating in black, lit from behind by the song's own colours. The halo
/// breathes while music plays and rests when paused. Everything that
/// changes often (time, progress) rebuilds on its own; the orb does not.
class OrbPlayer extends ConsumerWidget {
  const OrbPlayer({super.key, required this.track, required this.size});
  final Track track;
  final Size size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final glow = ref.watch(playerGlowProvider);
    final tone = ref.watch(skinProvider.select((s) => s.tone));
    final w = size.width;
    final d = math.min(w * 0.70, size.height * 0.36);
    final top = MediaQuery.paddingOf(context).top;
    final orbCenterY = top + 64 + d * 0.78;

    // The light slowly drifts in hue while music plays (a small step every
    // few seconds, smoothed by the tween below), and rests when paused.
    final playing = ref.watch(playingProvider).value ?? false;
    return ColorDrift(
      color: glow,
      active: playing,
      builder: (context, drifted) => TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: drifted),
      duration: Motion.background,
      curve: Motion.smooth,
      builder: (context, c, child) {
        final g = c ?? glow;
        return Stack(fit: StackFit.expand, children: [
          ColoredBox(color: tone),
          // Light behind the orb.
          Positioned(
            left: w / 2 - w,
            top: orbCenterY - w,
            width: w * 2,
            height: w * 2,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  colors: [g.withValues(alpha: 0.55), g.withValues(alpha: 0.16), g.withValues(alpha: 0)],
                  stops: const [0, 0.32, 0.72],
                ),
              ),
            ),
          ),
          // Warm floor glow, like light spilling from below.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: size.height * 0.35,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [g.withValues(alpha: 0.32), g.withValues(alpha: 0)],
                ),
              ),
            ),
          ),
          child!,
        ]);
      },
      child: SafeArea(
        child: Column(children: [
          _Header(onClose: () => context.pop()),
          // The orb takes what's left after the title and controls, so short
          // phones shrink the orb instead of overflowing.
          Expanded(
            child: LayoutBuilder(builder: (context, k) {
              final od = math.max(96.0, math.min(d, k.maxHeight - 160));
              return Column(children: [
          SizedBox(height: math.max(8, od * 0.12)),
          // Equaliser, sleep timer, Lock Mode and lyrics float around the orb.
          HotspotRing(diameter: od, child: _Orb(track: track, diameter: od, glow: glow)),
          const SizedBox(height: AuraSpace.md),
          Text(
            'PLAYING FROM ${track.album.toUpperCase()}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: T.label(),
          ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AuraSpace.xl),
            child: Column(children: [
              Text(track.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: T.display(28, weight: FontWeight.w700, height: 1.1)),
              const SizedBox(height: AuraSpace.xs),
              Pressable(
                onTap: () => context.push('/artist/${Uri.encodeComponent(track.artist)}'),
                semanticLabel: 'Artist ${track.artist}',
                child: Text(track.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: T.body(17, color: Aura.of(context).text2)),
              ),
            ]),
          ),
          const Spacer(),
              ]);
            }),
          ),
          _OrbVisualiser(track: track),
          Padding(padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg), child: _Progress(track: track)),
          const SizedBox(height: AuraSpace.xs),
          const Padding(padding: EdgeInsets.symmetric(horizontal: AuraSpace.lg), child: TransportRow(playSize: 68)),
          const SizedBox(height: AuraSpace.xxs),
          const HoldBubble(),
          _ActionRow(track: track),
          const SizedBox(height: AuraSpace.xs),
        ]),
      ),
    ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onClose});
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(AuraSpace.sm, AuraSpace.xs, AuraSpace.xs, 0),
        child: Row(children: [
          const SizedBox(width: AuraSpace.xxl),
          const Spacer(),
          // A soft glass chip, like a tab you can pull down.
          Pressable(
            onTap: onClose,
            semanticLabel: 'Close player',
            child: Glass(
              radius: 999,
              blur: false,
              highlight: false,
              fill: const Color(0x1FFFFFFF),
              padding: const EdgeInsets.symmetric(horizontal: AuraSpace.md, vertical: AuraSpace.xs),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(LI.down, size: 16, color: Colors.white),
                const SizedBox(width: AuraSpace.xs),
                Text('Now playing', style: T.body(13, weight: FontWeight.w500)),
              ]),
            ),
          ),
          const Spacer(),
          IconButton(
            tooltip: 'Player menu',
            onPressed: () => showPlayerMenu(context),
            icon: const Icon(LI.menu, color: Colors.white, size: 22),
          ),
        ]),
      );
}

/// Album art as a lit sphere with a breathing halo. Tap to see the song's
/// details on its face; long-press for the song menu.
class _Orb extends ConsumerStatefulWidget {
  const _Orb({required this.track, required this.diameter, required this.glow});
  final Track track;
  final double diameter;
  final Color glow;

  @override
  ConsumerState<_Orb> createState() => _OrbState();
}

class _OrbState extends ConsumerState<_Orb> with SingleTickerProviderStateMixin {
  late final AnimationController _breath = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200));
  bool _info = false;

  @override
  void initState() {
    super.initState();
    ref.listenManual(playingProvider, (_, next) => _sync(next.value ?? false), fireImmediately: true);
  }

  void _sync(bool playing) {
    if (playing && Motion.artwork) {
      if (!_breath.isAnimating) _breath.repeat(reverse: true);
    } else {
      _breath.animateTo(0, duration: Motion.expressive, curve: Curves.easeOut);
    }
  }

  @override
  void dispose() {
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final playing = ref.watch(playingProvider).value ?? false;
    final d = widget.diameter;
    final t = widget.track;
    return SizedBox.square(
      dimension: d * 1.24,
      child: Stack(alignment: Alignment.center, children: [
        // Halo: grows and brightens slightly with each "breath".
        AnimatedBuilder(
          animation: _breath,
          builder: (_, _) {
            final b = Curves.easeInOut.transform(_breath.value);
            return Container(
              width: d * (1.16 + 0.08 * b),
              height: d * (1.16 + 0.08 * b),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [
                  widget.glow.withValues(alpha: 0.55 + 0.2 * b),
                  widget.glow.withValues(alpha: 0),
                ], stops: const [0.62, 1]),
              ),
            );
          },
        ),
        AnimatedScale(
          // Settles in when music starts; rests a touch smaller when paused.
          scale: playing ? 1 : 0.93,
          duration: Motion.expressive,
          curve: Motion.curve,
          child: GestureDetector(
            onTap: () {
              Motion.tick();
              setState(() => _info = !_info);
            },
            onLongPress: () {
              Motion.thud();
              showTrackMenu(context, ref, t);
            },
            child: Semantics(
              button: true,
              label: _info ? 'Hide song details' : 'Show song details',
              child: SizedBox.square(
                dimension: d,
                child: Stack(fit: StackFit.expand, children: [
                  ClipOval(
                    child: AnimatedSwitcher(
                      duration: Motion.artwork ? Motion.expressive : Duration.zero,
                      child: Artwork(key: ValueKey(t.albumId), track: t, radius: 0, size: d, cacheSize: (d * 2.5).round()),
                    ),
                  ),
                  // Sphere shading: a soft highlight top-left, shade bottom-right.
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        center: Alignment(-0.38, -0.42),
                        radius: 1.05,
                        colors: [Color(0x33FFFFFF), Color(0x00FFFFFF), Color(0x73000000)],
                        stops: [0, 0.45, 1],
                      ),
                    ),
                  ),
                  AnimatedOpacity(
                    opacity: _info ? 1 : 0,
                    duration: Motion.standard,
                    child: _Details(track: t),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

class _Details extends ConsumerWidget {
  const _Details({required this.track});
  final Track track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plays = ref.watch(libraryProvider.select((l) => l.byId[track.id]?.playCount ?? 0));
    final lines = [
      track.album,
      [if (track.year > 0) '${track.year}', if (track.number > 0) 'Track ${track.number}', track.format].join(' · '),
      plays == 0 ? 'First listen' : '$plays play${plays == 1 ? '' : 's'}',
    ];
    return DecoratedBox(
      decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xCC080808)),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(AuraSpace.xl),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final (i, l) in lines.indexed)
              Text(l,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: i == 0 ? T.body(15, weight: FontWeight.w600) : T.body(13, color: Aura.of(context).text2)),
          ]),
        ),
      ),
    );
  }
}

/// Progress with times; the only part that rebuilds with the position.
class _Progress extends ConsumerWidget {
  const _Progress({required this.track});
  final Track track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pos = ref.watch(positionProvider).value ?? Duration.zero;
    final dur = ref.watch(durationProvider).value ?? track.duration;
    final accent = ref.watch(skinProvider.select((s) => s.accent));
    return SeekBar(position: pos, duration: dur, accent: accent, onSeek: (d) => ref.read(playerProvider).seek(d));
  }
}

class _ActionRow extends ConsumerWidget {
  const _ActionRow({required this.track});
  final Track track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final liked = ref.watch(libraryProvider.select((l) => l.byId[track.id]?.liked ?? false));
    final upNext = ref.watch(upNextProvider).length;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AuraSpace.xl),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        AuraLikeButton(liked: liked, what: track.title, color: Colors.white, onToggle: () => ref.read(playerProvider).likeCurrent()),
        IconButton(
          tooltip: 'Lyrics',
          onPressed: () => context.push('/lyrics'),
          icon: const Icon(LI.lyrics, color: Colors.white, size: 22),
        ),
        Pressable(
          onTap: () => context.push('/queue'),
          semanticLabel: 'Queue, $upNext up next',
          child: Padding(
            padding: const EdgeInsets.all(AuraSpace.sm),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(LI.queue, color: Colors.white, size: 22),
              if (upNext > 0) ...[
                const SizedBox(width: AuraSpace.xs),
                Text('$upNext', style: T.body(13, color: Aura.of(context).text2).copyWith(fontFeatures: T.tabular)),
              ],
            ]),
          ),
        ),
      ]),
    );
  }
}

/// The visualiser strip above the progress bar (Settings > Playback).
class _OrbVisualiser extends ConsumerWidget {
  const _OrbVisualiser({required this.track});
  final Track track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final style = VisualiserStyle.fromName(ref.watch(settingsProvider.select((s) => s.visualiser)));
    if (style == VisualiserStyle.off) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(AuraSpace.xl, 0, AuraSpace.xl, AuraSpace.sm),
      child: Visualiser(style: style, playing: ref.watch(playingProvider).value ?? false, seed: track.id),
    );
  }
}
