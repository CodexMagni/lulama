import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';

import '../../audio/player_controller.dart';
import '../../audio/sleep_timer.dart';
import '../../core/theme/aura.dart';
import '../../core/theme/icons.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/ambient_backdrop.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/glass_progress_bar.dart';
import '../../core/widgets/like_button.dart';
import '../../core/widgets/pressable.dart';
import '../../data/models/track.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/repositories/settings_repository.dart';
import 'now_playing_screen.dart';
import 'player_controls.dart';
import 'song_moments_sheet.dart';

/// Ambient Glass (the default player): the cover fills the screen edge to
/// edge and melts into a calm wash of its own colour. Over it, in white:
/// title and artist with round glass Star and More buttons, a thin capsule
/// seek bar with the file's real format between the times, solid transport
/// glyphs, a volume line and the Lyrics · Sound · Queue trio.
///
/// Everything sits over artwork, so type and icons are always white here,
/// whichever look is chosen.
class AmbientGlassPlayer extends ConsumerWidget {
  const AmbientGlassPlayer({super.key, required this.track, required this.size});
  final Track track;
  final Size size;

  static const _ink = Colors.white;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final h = size.height;
    final short = h < 640;
    final speed = ref.watch(speedProvider).value ?? 1;
    final heroFraction = math.min(0.66, (size.width * 1.18) / math.max(h, 1));
    return AmbientArtBackdrop(
      track: track,
      heroFraction: heroFraction,
      child: SafeArea(
        child: Column(
          children: [
            // Grabber: swipe (or tap) down to close.
            Row(children: [
              const SizedBox(width: 64),
              Expanded(
                child: Center(
                  child: Pressable(
                    onTap: () => context.pop(),
                    semanticLabel: 'Close player',
                    child: SizedBox(
                      width: 88,
                      height: 32,
                      child: Center(
                        child: Container(
                          width: 38,
                          height: 5,
                          decoration: BoxDecoration(color: _ink.withValues(alpha: 0.45), borderRadius: BorderRadius.circular(AuraRadius.full)),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: 64,
                child: (speed - 1).abs() < 0.01
                    ? null
                    : Center(
                        child: Pressable(
                          onTap: () => showSpeedSheet(context),
                          semanticLabel: 'Playback speed ${speed.toStringAsFixed(2)}',
                          child: Glass(
                            radius: AuraRadius.full,
                            fill: Aura.of(context).chromeFill,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            child: Text('${speed.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '')}×',
                                style: T.body(12, weight: FontWeight.w600, color: _ink)),
                          ),
                        ),
                      ),
              ),
            ]),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
              child: Column(
                children: [
                  _Meta(track: track),
                  SizedBox(height: short ? AuraSpace.xs : AuraSpace.md),
                  _Scrub(track: track),
                  SizedBox(height: short ? AuraSpace.xxs : AuraSpace.sm),
                  Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.center,
                    children: [
                      const _Transport(),
                      const Positioned(top: -40, child: HoldBubble()),
                    ],
                  ),
                  SizedBox(height: short ? AuraSpace.xxs : AuraSpace.sm),
                  const _Volume(),
                  SizedBox(height: short ? AuraSpace.xxs : AuraSpace.sm),
                  const _UtilityTrio(),
                ],
              ),
            ),
            SizedBox(height: short ? AuraSpace.xxs : AuraSpace.sm),
          ],
        ),
      ),
    );
  }
}

/// Title and artist on the left; round glass Star and More on the right.
class _Meta extends ConsumerWidget {
  const _Meta({required this.track});
  final Track track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final liked = ref.watch(libraryProvider.select((l) => l.byId[track.id]?.liked ?? false));
    const ink = AmbientGlassPlayer._ink;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.display(22, weight: FontWeight.w700, color: ink, tracking: -0.02)),
              const SizedBox(height: 2),
              Pressable(
                onTap: () => context.push('/artist/${Uri.encodeComponent(track.artist)}'),
                semanticLabel: 'Artist ${track.artist}',
                child: Text(track.artist,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(17, color: ink.withValues(alpha: 0.78))),
              ),
            ],
          ),
        ),
        const SizedBox(width: AuraSpace.xs),
        SizedBox.square(
          dimension: AuraIcon.target,
          child: Stack(alignment: Alignment.center, children: [
            IgnorePointer(
              child: SizedBox.square(
                dimension: 34,
                child: Glass(shape: BoxShape.circle, fill: Colors.white.withValues(alpha: 0.18), child: const SizedBox.expand()),
              ),
            ),
            AuraLikeButton(
              liked: liked,
              star: true,
              what: track.title,
              size: 16,
              color: ink,
              likedColor: ink,
              onToggle: () => ref.read(playerProvider).likeCurrent(),
            ),
          ]),
        ),
        const SizedBox(width: AuraSpace.xxs),
        IconButton(
          tooltip: 'Player menu',
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(width: AuraIcon.target, height: AuraIcon.target),
          onPressed: () => showPlayerMenu(context),
          icon: SizedBox.square(
            dimension: 34,
            child: Glass(
              shape: BoxShape.circle,
              fill: Colors.white.withValues(alpha: 0.18),
              child: const Center(child: Icon(LI.more, size: 17, color: ink)),
            ),
          ),
        ),
      ],
    );
  }
}

/// Thin capsule seek bar; the real format (FLAC · Lossless, MP3…) between
/// the times. Listens to the position itself so the rest doesn't rebuild.
class _Scrub extends ConsumerWidget {
  const _Scrub({required this.track});
  final Track track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pos = ref.watch(positionProvider).value ?? Duration.zero;
    final dur = ref.watch(durationProvider).value ?? track.duration;
    final format = track.format;
    // Only what the file really is; nothing when the format is unknown.
    final label = format.isEmpty || format == 'AUDIO' ? null : (track.isLossless ? '$format · Lossless' : format);
    return MarkedSeekBar(
      position: pos,
      duration: dur,
      accent: Colors.white,
      color: AmbientGlassPlayer._ink,
      style: ProgressBarStyle.capsule,
      center: label == null
          ? null
          : Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(5)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(LI.waveform, size: 11, color: Colors.white.withValues(alpha: 0.8)),
                const SizedBox(width: 4),
                Text(label, style: T.body(11, weight: FontWeight.w600, color: Colors.white.withValues(alpha: 0.85))),
              ]),
            ),
    );
  }
}

/// shuffle · rewind · play/pause · fast-forward · repeat. The middle three
/// are big solid white glyphs; shuffle and repeat stay one tap away, small.
class _Transport extends ConsumerWidget {
  const _Transport();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playing = ref.watch(playingProvider).value ?? false;
    final shuffle = ref.watch(shuffleProvider).value ?? false;
    final loop = ref.watch(loopModeProvider).value ?? LoopMode.off;
    final player = ref.read(playerProvider);
    const ink = AmbientGlassPlayer._ink;
    Widget toggle(IconData icon, bool on, String label, VoidCallback onTap) => Pressable(
          onTap: onTap,
          semanticLabel: label,
          child: SizedBox.square(
            dimension: AuraIcon.target,
            child: Center(
              child: AnimatedContainer(
                duration: AuraMotion.of(context, AuraMotion.fast),
                width: 36,
                height: 36,
                decoration: BoxDecoration(shape: BoxShape.circle, color: on ? Colors.white.withValues(alpha: 0.22) : Colors.transparent),
                child: Icon(icon, size: 19, color: on ? ink : ink.withValues(alpha: 0.6)),
              ),
            ),
          ),
        );
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        toggle(LI.shuffle, shuffle, shuffle ? 'Shuffle on' : 'Shuffle off', player.toggleShuffle),
        const HoldSeekButton(forward: false, size: 64, child: Icon(LI.rewind, size: 34, color: ink)),
        Pressable(
          onTap: player.toggle,
          onLongPress: () async {
            final h = ref.read(audioHandlerProvider);
            await h.pause();
            await h.seek(Duration.zero);
          },
          semanticLabel: playing ? 'Pause' : 'Play',
          child: SizedBox.square(
            dimension: 76,
            child: Center(
              child: AnimatedSwitcher(
                duration: AuraMotion.of(context, AuraMotion.fast),
                transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                child: Icon(playing ? LI.pause : LI.play, key: ValueKey(playing), size: 48, color: ink),
              ),
            ),
          ),
        ),
        const HoldSeekButton(forward: true, size: 64, child: Icon(LI.ffwd, size: 34, color: ink)),
        toggle(
          loop == LoopMode.one ? LI.repeat1 : LI.repeat,
          loop != LoopMode.off,
          switch (loop) {
            LoopMode.off => 'Repeat off',
            LoopMode.all => 'Repeat all',
            LoopMode.one => 'Repeat one',
          },
          player.cycleRepeat,
        ),
      ],
    );
  }
}

/// Live volume: small speakers either side of a thin line that thickens
/// while dragged. Applied as you drag; saved when you let go.
class _Volume extends ConsumerStatefulWidget {
  const _Volume();
  @override
  ConsumerState<_Volume> createState() => _VolumeState();
}

class _VolumeState extends ConsumerState<_Volume> {
  double? _drag;

  void _set(double dx, double w) {
    final v = (dx / w).clamp(0.0, 1.0);
    setState(() => _drag = v);
    ref.read(audioHandlerProvider).setUserVolume(v);
  }

  void _commit() {
    if (_drag != null) ref.read(playerProvider).setVolume(_drag!);
    setState(() => _drag = null);
  }

  @override
  Widget build(BuildContext context) {
    final v = _drag ?? ref.watch(settingsProvider.select((s) => s.volume)).clamp(0.0, 1.0);
    const ink = AmbientGlassPlayer._ink;
    final h = _drag == null ? 4.0 : 8.0;
    void step(double by) => ref.read(playerProvider).setVolume((v + by).clamp(0.0, 1.0));
    return Semantics(
      slider: true,
      label: 'Volume',
      value: '${(v * 100).round()} %',
      increasedValue: '${((v + 0.1).clamp(0.0, 1.0) * 100).round()} %',
      decreasedValue: '${((v - 0.1).clamp(0.0, 1.0) * 100).round()} %',
      onIncrease: () => step(0.1),
      onDecrease: () => step(-0.1),
      child: Row(children: [
        Icon(LI.volumeLow, size: 13, color: ink.withValues(alpha: 0.7)),
        const SizedBox(width: AuraSpace.sm),
        Expanded(
          child: LayoutBuilder(builder: (context, c) {
            final w = c.maxWidth;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: (d) => _set(d.localPosition.dx, w),
              onHorizontalDragUpdate: (d) => _set(d.localPosition.dx, w),
              onHorizontalDragEnd: (_) => _commit(),
              onTapUp: (d) {
                _set(d.localPosition.dx, w);
                _commit();
              },
              child: SizedBox(
                height: AuraIcon.target,
                child: Stack(alignment: Alignment.centerLeft, children: [
                  AnimatedContainer(
                    duration: AuraMotion.of(context, AuraMotion.fast),
                    height: h,
                    decoration: BoxDecoration(color: ink.withValues(alpha: 0.24), borderRadius: BorderRadius.circular(AuraRadius.full)),
                  ),
                  AnimatedContainer(
                    duration: AuraMotion.of(context, AuraMotion.fast),
                    width: w * v,
                    height: h,
                    decoration: BoxDecoration(color: ink.withValues(alpha: 0.9), borderRadius: BorderRadius.circular(AuraRadius.full)),
                  ),
                ]),
              ),
            );
          }),
        ),
        const SizedBox(width: AuraSpace.sm),
        Icon(LI.volume, size: 15, color: ink.withValues(alpha: 0.7)),
      ]),
    );
  }
}

/// Lyrics · Sound (EQ & effects) · Queue, spread across the width. A soft
/// glow sits behind Sound while the EQ or a sleep timer is on.
class _UtilityTrio extends ConsumerWidget {
  const _UtilityTrio();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eqOn = ref.watch(settingsProvider.select((s) => s.eqEnabled));
    final sleeping = ref.watch(sleepTimerProvider.select((s) => s.active));
    const ink = AmbientGlassPlayer._ink;
    Widget item(IconData icon, String label, String route, {bool lit = false}) => Pressable(
          onTap: () => context.push(route),
          semanticLabel: label,
          child: SizedBox(
            width: 64,
            height: AuraIcon.target,
            child: Center(
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: lit ? Colors.white.withValues(alpha: 0.18) : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 21, color: ink.withValues(alpha: lit ? 1 : 0.82)),
              ),
            ),
          ),
        );
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        item(LI.lyrics, 'Lyrics', '/lyrics'),
        item(LI.audioOutput, sleeping ? 'Sound and effects, sleep timer on' : 'Sound and effects', '/sound', lit: eqOn || sleeping),
        item(LI.queue, 'Queue', '/queue'),
      ],
    );
  }
}
