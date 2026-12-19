import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../audio/player_controller.dart';
import '../../core/atmosphere/atmosphere_controller.dart';
import '../../core/logic/lrc.dart';
import '../../core/theme/aura.dart';
import '../../core/theme/icons.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/artwork.dart';
import '../../core/widgets/atmosphere_background.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/like_button.dart';
import '../../core/widgets/pressable.dart';
import '../../data/models/track.dart';
import '../../data/repositories/library_repository.dart';
import '../lyrics/lyrics_screen.dart' show lyricsProvider;
import 'now_playing_screen.dart' show showPlayerMenu, showNowPlayingActions;
import 'player_controls.dart';
import 'song_moments_sheet.dart';

/// How a cover [offset] places away from the centre is drawn: turned up to
/// 18° away from the middle, 90 % size, and fading beyond the neighbours.
const tiltDegrees = 18.0;

({double angle, double scale, double opacity}) coverFlowPose(double offset) {
  final d = offset.clamp(-2.0, 2.0);
  final near = d.abs().clamp(0.0, 1.0);
  return (
    angle: -d.sign * near * tiltDegrees * math.pi / 180,
    scale: 1 - 0.10 * near,
    opacity: (1 - math.max(0, d.abs() - 1) * 0.8).clamp(0.0, 1.0),
  );
}

/// Cover-Flow: the queue as a row of covers in 3D. The playing song sits in
/// the middle and the songs before and after peek in from the sides, turned
/// and overlapping.
/// Swipe or tap a side cover to change song; the background follows the
/// art. Below: the live lyric line, progress, controls and a strip of
/// glass pills.
class CoverFlowPlayer extends ConsumerWidget {
  const CoverFlowPlayer({super.key, required this.track, required this.size});
  final Track track;
  final Size size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = Aura.of(context);
    return AtmosphereBackground(
      track: track,
      imageOpacity: 0.5,
      child: SafeArea(
        child: Column(children: [
          const _Header(),
          Expanded(
            child: LayoutBuilder(builder: (context, k) {
              final cover = math.max(120.0, math.min(size.width * 0.66, k.maxHeight - 150));
              return Column(children: [
                const Spacer(),
                SizedBox(height: cover + 36, child: CoverFlowCarousel(cover: cover)),
                const SizedBox(height: AuraSpace.sm),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.display(24, weight: FontWeight.w700, height: 1.15)),
                        Pressable(
                          onTap: () => context.push('/artist/${Uri.encodeComponent(track.artist)}'),
                          semanticLabel: 'Artist ${track.artist}',
                          child: Text(track.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(16, color: a.text2)),
                        ),
                      ]),
                    ),
                    _Like(track: track),
                  ]),
                ),
                const SizedBox(height: AuraSpace.sm),
                _LinePill(track: track),
                const Spacer(),
              ]);
            }),
          ),
          Padding(padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg), child: _Progress(track: track)),
          const Padding(padding: EdgeInsets.symmetric(horizontal: AuraSpace.lg), child: TransportRow(playSize: 68)),
          const HoldBubble(),
          const _Utilities(),
          const SizedBox(height: AuraSpace.xs),
        ]),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(AuraSpace.xs, AuraSpace.xs, AuraSpace.xs, 0),
        child: Row(children: [
          IconButton(
            tooltip: 'Close player',
            onPressed: () => context.pop(),
            icon: const Icon(LI.down, color: Colors.white, size: 24),
          ),
          Expanded(child: Center(child: Text('NOW PLAYING', style: T.label(color: Aura.of(context).text2)))),
          IconButton(
            tooltip: 'Player menu',
            onPressed: () => showPlayerMenu(context),
            icon: const Icon(LI.menu, color: Colors.white, size: 22),
          ),
        ]),
      );
}

/// The row of covers, overlapping, the playing one on top. Follows the
/// player when the song changes; a drag or fling that settles on another
/// cover plays that song.
class CoverFlowCarousel extends ConsumerStatefulWidget {
  const CoverFlowCarousel({super.key, required this.cover});
  final double cover;

  /// Distance between neighbouring covers, as a share of the cover size.
  static const spacing = 0.62;

  @override
  ConsumerState<CoverFlowCarousel> createState() => _CoverFlowCarouselState();
}

class _CoverFlowCarouselState extends ConsumerState<CoverFlowCarousel> with SingleTickerProviderStateMixin {
  late final AnimationController _page = AnimationController.unbounded(vsync: this, value: (ref.read(queueIndexProvider).value ?? 0).toDouble());
  bool _dragging = false;

  double get _step => widget.cover * CoverFlowCarousel.spacing;

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  Future<void> _settle(int i) => _page.animateTo(
        i.toDouble(),
        duration: AuraMotion.of(context, const Duration(milliseconds: 420)),
        curve: AuraMotion.standard,
      );

  void _play(int i) {
    _settle(i);
    if (i != ref.read(queueIndexProvider).value) ref.read(audioHandlerProvider).skipToQueueItem(i);
  }

  void _dragEnd(DragEndDetails d, int count) {
    _dragging = false;
    final fling = -(d.primaryVelocity ?? 0) / _step * 0.18;
    final target = (_page.value + fling).round().clamp(0, count - 1);
    _play(target);
  }

  @override
  Widget build(BuildContext context) {
    final queue = ref.watch(queueProvider).value ?? const <Track>[];
    final index = ref.watch(queueIndexProvider).value ?? 0;
    final glow = ref.watch(playerGlowProvider);
    ref.listen(queueIndexProvider, (_, next) {
      final i = next.value;
      if (i != null && !_dragging) _settle(i);
    });
    if (queue.isEmpty) return const SizedBox.shrink();

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragStart: (_) {
        _dragging = true;
        _page.stop();
      },
      onHorizontalDragUpdate: (d) => _page.value = (_page.value - d.delta.dx / _step).clamp(-0.4, queue.length - 0.6),
      onHorizontalDragEnd: (d) => _dragEnd(d, queue.length),
      child: AnimatedBuilder(
        animation: _page,
        builder: (context, _) {
          final page = _page.value;
          final first = math.max(0, page.floor() - 2);
          final last = math.min(queue.length - 1, page.ceil() + 2);
          // Far covers first, so the one in the middle is drawn on top.
          final order = [for (var i = first; i <= last; i++) i]..sort((x, y) => (y - page).abs().compareTo((x - page).abs()));
          return Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              for (final i in order)
                Builder(
                  key: ValueKey('cover-$i'),
                  builder: (context) {
                    final pose = coverFlowPose(i - page);
                    return Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..translateByDouble((i - page) * _step, 0, 0, 1)
                        ..setEntry(3, 2, 0.0012)
                        ..rotateY(pose.angle)
                        ..scaleByDouble(pose.scale, pose.scale, 1, 1),
                      child: Opacity(
                        opacity: pose.opacity,
                        child: _Cover(
                          track: queue[i],
                          size: widget.cover,
                          glow: glow,
                          current: i == index,
                          dim: (i - page).abs().clamp(0.0, 1.0),
                          onTap: i == index ? null : () => _play(i),
                        ),
                      ),
                    );
                  },
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Cover extends ConsumerWidget {
  const _Cover({required this.track, required this.size, required this.glow, required this.current, this.dim = 0, this.onTap});
  final Track track;
  final double size;
  final Color glow;
  final bool current;

  /// 0 in the middle, 1 for a neighbour: side covers sit a little darker.
  final double dim;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final art = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        // Solid behind the art, so overlapping covers never show through
        // (songs without artwork get a see-through placeholder).
        color: Aura.of(context).raised,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [BoxShadow(color: glow.withValues(alpha: current ? 0.55 : 0.25), blurRadius: 40, offset: const Offset(0, 18))],
      ),
      child: Stack(children: [
        Artwork(track: track, size: size, radius: 22),
        if (dim > 0)
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), color: Colors.black.withValues(alpha: 0.35 * dim)),
              ),
            ),
          ),
        if (current && track.format != 'AUDIO')
          Positioned(
            right: 10,
            top: 10,
            child: Glass(
              radius: 999,
              blur: false,
              fill: const Color(0x33000000),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              child: Text(track.format.toUpperCase(), style: T.body(11, weight: FontWeight.w700)),
            ),
          ),
      ]),
    );
    return Center(
      child: current
          ? Semantics(
              image: true,
              label: 'Artwork, ${track.title}',
              child: GestureDetector(onLongPress: () => showNowPlayingActions(context, ref, track), child: art),
            )
          : Pressable(onTap: onTap, semanticLabel: 'Play ${track.title}', child: art),
    );
  }
}

class _Like extends ConsumerWidget {
  const _Like({required this.track});
  final Track track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final liked = ref.watch(libraryProvider.select((l) => l.byId[track.id]?.liked ?? false));
    return AuraLikeButton(liked: liked, what: track.title, color: Colors.white, onToggle: () => ref.read(playerProvider).likeCurrent());
  }
}

/// A glass pill under the title: the lyric line being sung (synced lyrics),
/// otherwise where the song comes from.
class _LinePill extends ConsumerWidget {
  const _LinePill({required this.track});
  final Track track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lyrics = ref.watch(lyricsProvider(track)).value;
    String text = track.album.isEmpty ? '' : 'From ${track.album}';
    if (lyrics != null && lyrics.synced) {
      final lines = lyrics.lines;
      final i = activeLyricIndex(lines, ref.watch(positionProvider).value ?? Duration.zero);
      if (i >= 0 && lines[i].text.trim().isNotEmpty) text = lines[i].text.trim();
    }
    if (text.isEmpty) return const SizedBox(height: 34);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
      child: Pressable(
        onTap: () => context.push('/lyrics'),
        semanticLabel: 'Lyrics: $text',
        child: Glass(
          radius: 999,
          blur: false,
          padding: const EdgeInsets.symmetric(horizontal: AuraSpace.md, vertical: AuraSpace.xs),
          child: AnimatedSwitcher(
            duration: AuraMotion.of(context, AuraMotion.normal),
            child: Text(text, key: ValueKey(text), maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: T.body(14, weight: FontWeight.w500)),
          ),
        ),
      ),
    );
  }
}

class _Progress extends ConsumerWidget {
  const _Progress({required this.track});
  final Track track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pos = ref.watch(positionProvider).value ?? Duration.zero;
    final dur = ref.watch(durationProvider).value ?? track.duration;
    return MarkedSeekBar(position: pos, duration: dur, accent: Aura.of(context).accent);
  }
}

/// Equaliser, lyrics, sleep timer and queue as glass pills.
class _Utilities extends StatelessWidget {
  const _Utilities();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: AuraSpace.md),
        // Four equal pills that share the width (never scaled down, so each
        // keeps a full 48 dp touch target).
        child: Row(children: [
          for (final (icon, label, route) in const [
            (LI.eq, 'EQ', '/sound'),
            (LI.lyrics, 'Lyrics', '/lyrics'),
            (LI.moon, 'Sleep', '/sleep'),
            (LI.queue, 'Queue', '/queue'),
          ])
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: GlassPill(label: label, icon: icon, height: 40, fontSize: 13, expand: true, onTap: () => context.push(route)),
              ),
            ),
        ]),
      );
}
