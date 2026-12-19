import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/aura.dart';
import '../../audio/player_controller.dart';
import '../../audio/radio_controller.dart';
import '../../core/atmosphere/atmosphere_controller.dart';
import '../../core/logic/radio.dart';
import '../../core/skins/skin_config.dart';
import '../../core/theme/icons.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/duration_format.dart';
import '../../core/widgets/like_button.dart';
import '../../core/widgets/arc_seek_bar.dart';
import '../../core/widgets/artwork.dart';
import '../../core/widgets/atmosphere_background.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/glass_progress_bar.dart';
import '../../core/widgets/pressable.dart';
import '../../data/models/track.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../common/track_tile.dart';
import '../landscape/landscape_player.dart';
import 'player_controls.dart';
import '../../core/theme/motion.dart';
import '../../core/widgets/spinning.dart';
import 'ambient_glass_player.dart';
import 'cover_flow_player.dart';
import 'orb_player.dart';
import 'song_moments_sheet.dart';

class NowPlayingScreen extends ConsumerStatefulWidget {
  const NowPlayingScreen({super.key});
  @override
  ConsumerState<NowPlayingScreen> createState() => _NowPlayingScreenState();
}

class _NowPlayingScreenState extends ConsumerState<NowPlayingScreen> {
  String? _tapBubble;

  void _doubleTap(TapDownDetails d, double width) {
    final fwd = d.localPosition.dx > width / 2;
    ref.read(playerProvider).seekBy(fwd ? 10 : -10);
    Motion.tap();
    _bubble(fwd ? '10 s »' : '« 10 s');
  }

  void _bubble(String text) {
    setState(() => _tapBubble = text);
    Future.delayed(const Duration(milliseconds: 700), () {
      if (mounted && _tapBubble == text) setState(() => _tapBubble = null);
    });
  }

  void _swipeSkip(bool forward) {
    Motion.tick();
    forward ? ref.read(playerProvider).next() : ref.read(playerProvider).previous();
    _bubble(forward ? 'Next »' : '« Previous');
  }

  Widget _gestures(Widget child, double width) {
    TapDownDetails? last;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onDoubleTapDown: (d) => last = d,
      onDoubleTap: () {
        if (last != null) _doubleTap(last!, width);
      },
      onLongPress: () {
        final t = ref.read(currentTrackProvider);
        if (t == null) return;
        Motion.thud();
        showNowPlayingActions(context, ref, t);
      },
      onHorizontalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v < -250) _swipeSkip(true);
        if (v > 250) _swipeSkip(false);
      },
      onVerticalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v > 400) context.pop();
        if (v < -400) context.push('/queue');
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(currentTrackProvider);
    if (t == null) {
      return Scaffold(
        backgroundColor: ref.watch(skinProvider).tone,
        body: SafeArea(
          child: Column(children: [
            ScreenHeader(leadingIcon: LI.down, leadingLabel: 'Close player', onLeading: () => context.pop()),
            const Expanded(child: EmptyState(title: 'Nothing playing', message: 'Pick a song from your library to start.')),
          ]),
        ),
      );
    }
    final layout = ref.watch(skinProvider.select((s) => s.player));
    return OrientationBuilder(builder: (context, o) {
      if (o == Orientation.landscape) return const LandscapePlayer();
      return Scaffold(
        backgroundColor: ref.watch(skinProvider).tone,
        body: LayoutBuilder(builder: (context, c) {
          final body = switch (layout) {
            NowPlayingLayout.ambientGlass => AmbientGlassPlayer(track: t, size: c.biggest),
            NowPlayingLayout.coverFlow => CoverFlowPlayer(track: t, size: c.biggest),
            NowPlayingLayout.orb => OrbPlayer(track: t, size: c.biggest),
            NowPlayingLayout.vinylArc => _VinylArc(track: t, size: c.biggest),
            NowPlayingLayout.cinematic => _Cinematic(track: t, size: c.biggest),
            NowPlayingLayout.capsule => _CapsuleDrop(track: t, size: c.biggest),
          };
          return Stack(
            children: [
              // Fill the screen: a layout whose only non-positioned child is
              // the top bar would otherwise shrink to that bar's height and
              // clip the rest away (the "blank player" bug).
              _gestures(SizedBox.fromSize(size: c.biggest, child: body), c.maxWidth),
              if (_tapBubble != null)
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: AuraSpace.md, vertical: AuraSpace.sm),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(AuraRadius.full)),
                    child: Text(_tapBubble!, style: T.body(15, weight: FontWeight.w700, color: LulamaTokens.midnight)),
                  ),
                ),
            ],
          );
        }),
      );
    });
  }
}

/// Top bar shared by the layouts.
class _TopBar extends StatelessWidget {
  const _TopBar({this.center});
  final Widget? center;

  @override
  Widget build(BuildContext context) => SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AuraSpace.xs, AuraSpace.xxs, AuraSpace.xs, 0),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Close player',
                iconSize: 26,
                onPressed: () => context.pop(),
                icon: const Icon(LI.down, color: Colors.white),
              ),
              Expanded(child: center ?? const SizedBox()),
              IconButton(
                tooltip: 'Player menu',
                iconSize: 24,
                onPressed: () => showPlayerMenu(context),
                icon: const Icon(LI.menu, color: Colors.white),
              ),
            ],
          ),
        ),
      );
}

/// The "slowed" sound: a little under normal speed.
const slowedSpeed = 0.85;

/// 1 → "1×", 0.5 → "0.5×", 1.25 → "1.25×".
String _speedLabel(double s) => '${s.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '')}×';

/// Playback speed, 0.5× to 2×. The pitch stays the same.
void showSpeedSheet(BuildContext context) => showLulamaSheet(
      context,
      builder: (ctx) => Consumer(builder: (ctx, ref, _) {
        final now = ref.watch(speedProvider).value ?? 1;
        const steps = [0.5, 0.75, slowedSpeed, 1.0, 1.25, 1.5, 1.75, 2.0];
        return Padding(
          padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.md, AuraSpace.lg, AuraSpace.lg),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Playback speed', style: T.display(22)),
            const SizedBox(height: AuraSpace.xxs),
            Text('Changes tempo, not pitch. Resets when you close LULAMA.', style: T.body(13, color: Aura.of(context).text2)),
            const SizedBox(height: AuraSpace.md),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final s in steps)
                GlassPill(
                  label: s == slowedSpeed ? 'Slowed · ${_speedLabel(s)}' : _speedLabel(s),
                  selected: (now - s).abs() < 0.01,
                  height: 38,
                  fontSize: 14,
                  onTap: () => ref.read(audioHandlerProvider).setSpeed(s),
                ),
            ]),
          ]),
        );
      }),
    );

void showPlayerMenu(BuildContext context) => showLulamaSheet(
      context,
      builder: (ctx) => Consumer(builder: (ctx, ref, _) {
        final t = ref.read(currentTrackProvider);
        void go(String p) {
          Navigator.of(ctx).pop();
          context.push(p);
        }

        return SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: AuraSpace.sm),
              if (t != null)
                SheetAction(
                  icon: LI.radio,
                  label: 'Start radio',
                  onTap: () async {
                    Navigator.of(ctx).pop();
                    final msg = await startRadio(ref, RadioSeed.song(t));
                    if (context.mounted) showToast(context, msg);
                  },
                ),
              SheetAction(
                icon: LI.ffwd,
                label: 'Playback speed · ${_speedLabel(ref.read(speedProvider).value ?? 1)}',
                onTap: () {
                  Navigator.of(ctx).pop();
                  showSpeedSheet(context);
                },
              ),
              if (t != null)
                SheetAction(
                  icon: LI.pin,
                  label: 'Song moments & A–B loop',
                  onTap: () {
                    Navigator.of(ctx).pop();
                    showSongMomentsSheet(context);
                  },
                ),
              SheetAction(icon: LI.queue, label: 'Queue', onTap: () => go('/queue')),
              SheetAction(icon: LI.lyrics, label: 'Lyrics', onTap: () => go('/lyrics')),
              SheetAction(icon: LI.eq, label: 'Equaliser & bass', onTap: () => go('/sound')),
              SheetAction(icon: LI.moon, label: 'Sleep timer', onTap: () => go('/sleep')),
              SheetAction(icon: LI.mic, label: 'Voice control', onTap: () => go('/voice')),
              SheetAction(icon: LI.lock, label: 'Lock Mode', onTap: () => go('/lock')),
              if (t != null)
                SheetAction(
                  icon: LI.more,
                  label: 'More for this song',
                  onTap: () {
                    Navigator.of(ctx).pop();
                    showTrackMenu(context, ref, t);
                  },
                ),
              const SizedBox(height: AuraSpace.xs),
            ],
          ),
        );
      }),
    );

/// Time readout "1:24 / 3:52" with the current time in the accent.
class _TimeReadout extends ConsumerWidget {
  const _TimeReadout();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pos = ref.watch(positionProvider).value ?? Duration.zero;
    final dur = ref.watch(durationProvider).value ?? ref.watch(currentTrackProvider)?.duration ?? Duration.zero;
    final accent = ref.watch(skinProvider.select((s) => s.accent));
    return Text.rich(
      TextSpan(children: [
        TextSpan(text: fmtDuration(pos), style: T.body(19, weight: FontWeight.w700, color: accent)),
        TextSpan(text: '  /  ${fmtDuration(dur)}', style: T.body(19, color: Aura.of(context).text2)),
      ]),
      style: const TextStyle(fontFeatures: T.tabular),
    );
  }
}

class _ArcForTrack extends ConsumerWidget {
  const _ArcForTrack({required this.radius});
  final double radius;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(progressProvider);
    final dur = ref.watch(durationProvider).value ?? ref.watch(currentTrackProvider)?.duration ?? Duration.zero;
    final accent = ref.watch(skinProvider.select((s) => s.accent));
    return ArcSeekBar(
      radius: radius,
      progress: progress,
      duration: dur,
      accent: accent,
      onSeek: (d) => ref.read(playerProvider).seek(d),
    );
  }
}

class _TitleRow extends ConsumerWidget {
  const _TitleRow({required this.track, this.big = 36});
  final Track track;
  final double big;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final liked = ref.watch(libraryProvider.select((l) => l.byId[track.id]?.liked ?? false));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AuraSpace.md),
      child: Row(
        children: [
          AuraLikeButton(liked: liked, what: track.title, size: 26, color: Colors.white, onToggle: () => ref.read(playerProvider).likeCurrent()),
          Expanded(
            child: Column(
              children: [
                Text(track.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: T.display(big, weight: FontWeight.w700)),
                const SizedBox(height: AuraSpace.xxs),
                Pressable(
                  onTap: () => context.push('/artist/${Uri.encodeComponent(track.artist)}'),
                  semanticLabel: 'Artist ${track.artist}',
                  child: Text(track.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: T.body(20, weight: FontWeight.w300, color: Aura.of(context).text2)),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Lyrics',
            iconSize: 24,
            onPressed: () => context.push('/lyrics'),
            icon: const Icon(LI.lyrics, color: Colors.white),
          ),
        ],
      ),
    );
  }
}

/// Frosted bottom sheet: glass "Lyrics" + lime "Up next · N".
class _BottomSheetBar extends ConsumerWidget {
  const _BottomSheetBar();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final upNext = ref.watch(upNextProvider).length;
    final glow = ref.watch(playerGlowProvider);
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(AuraRadius.large)),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(glow, Colors.black, 0.72)!, Color.lerp(glow, Colors.black, 0.55)!],
          ),
          border: const Border(top: BorderSide(color: LulamaTokens.glassStroke)),
        ),
        padding: EdgeInsets.fromLTRB(20, 16, 20, 14 + MediaQuery.paddingOf(context).bottom),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(child: GlassPill(label: 'Lyrics', height: 40, fontSize: 15, onTap: () => context.push('/lyrics'))),
            const SizedBox(width: AuraSpace.sm),
            Flexible(child: LimePill(label: 'Up next · $upNext', height: 40, fontSize: 15, onTap: () => context.push('/queue'))),
          ],
        ),
      ),
    );
  }
}

const _hint = 'Hold back or next to rewind or fast-forward';

// ── Vinyl Arc (default) ────────────────────────────────────────────────────

class _VinylArc extends ConsumerWidget {
  const _VinylArc({required this.track, required this.size});
  final Track track;
  final Size size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final glow = ref.watch(playerGlowProvider);
    final skin = ref.watch(skinProvider);
    final w = size.width;
    final h = size.height;
    final arcR = math.min(150.0, math.min(w * 0.37, h * 0.165));
    final disc = arcR * 1.3;
    final capsuleW = math.min(w * 0.66, disc * 1.5);
    final capsuleH = h * 0.37;
    final discCenterY = capsuleH;
    final arcBox = arcR * 2 + 13 * 2 + 8;

    return Stack(
      children: [
        Positioned.fill(child: ColoredBox(color: skin.tone)),
        // Capsule artwork dropping from the notch.
        Positioned(
          top: 0,
          left: (w - capsuleW) / 2,
          width: capsuleW,
          height: capsuleH,
          child: ClipRRect(
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(capsuleW / 2)),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Soft-focus artwork from a tiny decode stretched up, not a
                // blur filter: ImageFiltered(decal) inside a clip blanked the
                // whole screen on a MediaTek / Impeller-Vulkan phone.
                Artwork(track: track, radius: 0, cacheSize: 24),
                TweenAnimationBuilder<Color?>(
                  tween: ColorTween(end: glow),
                  duration: LulamaTokens.atmosphere,
                  builder: (_, c, _) => DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [(c ?? glow).withValues(alpha: 0.55), (c ?? glow).withValues(alpha: 0.85)],
                      ),
                    ),
                  ),
                ),
                Align(
                  alignment: const Alignment(0, -0.35),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AuraSpace.md),
                    child: Text(
                      track.album.toUpperCase(),
                      textAlign: TextAlign.center,
                      maxLines: 3,
                      overflow: TextOverflow.clip,
                      style: T.display(capsuleW * 0.17, weight: FontWeight.w800, color: Colors.white.withValues(alpha: 0.3), height: 0.95),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Positioned(
          top: discCenterY - disc * 1.0,
          left: w / 2 - disc,
          child: GlowOrb(color: glow, size: disc * 2, opacity: 0.6),
        ),
        // Arc + disc.
        Positioned(
          top: discCenterY - arcBox / 2,
          left: (w - arcBox) / 2,
          width: arcBox,
          height: arcBox,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: disc,
                height: disc,
                padding: EdgeInsets.all(disc * 0.06),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: LulamaTokens.midnight,
                  border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
                ),
                child: Consumer(
                  builder: (_, ref, _) => Spinning(
                    spinning: ref.watch(playingProvider).value ?? false,
                    child: _ArtSwap(track: track, child: Artwork(track: track, circle: true, size: disc * 0.88)),
                  ),
                ),
              ),
              _ArcForTrack(radius: arcR),
            ],
          ),
        ),
        const Positioned(left: 0, right: 0, top: 0, child: _TopBar()),
        Positioned(
          left: 0,
          right: 0,
          top: discCenterY + arcR + 22,
          bottom: 0,
          child: Column(
            children: [
              const _TimeReadout(),
              const Spacer(flex: 2),
              _TitleRow(track: track),
              const Spacer(flex: 3),
              const Padding(padding: EdgeInsets.symmetric(horizontal: AuraSpace.lg), child: TransportRow()),
              const SizedBox(height: AuraSpace.sm),
              Stack(
                alignment: Alignment.center,
                children: [
                  Text(_hint, style: T.body(15, color: Aura.of(context).text3)),
                  const HoldBubble(),
                ],
              ),
              const Spacer(flex: 2),
              const _BottomSheetBar(),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Cinematic ──────────────────────────────────────────────────────────────

class _Cinematic extends ConsumerWidget {
  const _Cinematic({required this.track, required this.size});
  final Track track;
  final Size size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queue = ref.watch(queueProvider).value ?? const [];
    final i = ref.watch(queueIndexProvider).value ?? 0;
    final prev = i > 0 ? queue[i - 1] : null;
    final next = i + 1 < queue.length ? queue[i + 1] : null;
    final skin = ref.watch(skinProvider);
    return Stack(
      fit: StackFit.expand,
      children: [
        _ArtSwap(track: track, child: Artwork(track: track, radius: 0, cacheSize: (size.width * 2).round())),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0, 0.4, 1],
              colors: [Color(0x66030407), Color(0x33030407), Color(0xF2030407)],
            ),
          ),
        ),
        Column(
          children: [
            _TopBar(
              center: Text('FROM · ${track.album.toUpperCase()}',
                  textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.label(color: Colors.white)),
            ),
            const SizedBox(height: AuraSpace.xs),
            // prev · current · next strip
            SizedBox(
              height: 52,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final (tr, label) in [(prev, 'Previous song'), (track, 'Current song'), (next, 'Next song')])
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AuraSpace.xs),
                      child: Opacity(
                        opacity: tr == track ? 1 : 0.55,
                        child: tr == null
                            ? const SizedBox(width: AuraSpace.xxl)
                            : Semantics(label: label, child: Artwork(track: tr, size: tr == track ? 64 : 52, radius: 14)),
                      ),
                    ),
                ],
              ),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(track.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.display(54, weight: FontWeight.w700, height: 0.98)),
                  const SizedBox(height: AuraSpace.xs),
                  Text(track.artist, style: T.body(20, weight: FontWeight.w300, color: Aura.of(context).text2)),
                  const SizedBox(height: AuraSpace.lg),
                  _LiveSeekBar(track: track, accent: skin.accent, style: ProgressBarStyle.glass),
                  const SizedBox(height: AuraSpace.lg),
                  const Center(child: GlassControls(size: 88)),
                  const SizedBox(height: AuraSpace.sm),
                  const Center(child: HoldBubble()),
                ],
              ),
            ),
            const SizedBox(height: AuraSpace.md),
            const _BottomSheetBar(),
          ],
        ),
      ],
    );
  }
}

// ── Capsule Drop ───────────────────────────────────────────────────────────

class _CapsuleDrop extends ConsumerWidget {
  const _CapsuleDrop({required this.track, required this.size});
  final Track track;
  final Size size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final skin = ref.watch(skinProvider);
    final capW = size.width * 0.62;
    final capH = size.height * 0.46;
    return AtmosphereBackground(
      track: track,
      glow: ref.watch(playerGlowProvider),
      child: Column(
        children: [
          const _TopBar(),
          Center(
            child: Container(
              width: capW,
              height: capH,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(capW / 2),
                boxShadow: [BoxShadow(color: ref.watch(playerGlowProvider).withValues(alpha: 0.5), blurRadius: 60)],
              ),
              child: _ArtSwap(track: track, child: Artwork(track: track, radius: capW / 2, cacheSize: (capW * 2.5).round())),
            ),
          ),
          const Spacer(),
          _TitleRow(track: track, big: 32),
          Padding(
            padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.md, AuraSpace.lg, 0),
            child: _LiveSeekBar(track: track, accent: skin.accent),
          ),
          const SizedBox(height: AuraSpace.sm),
          const Padding(padding: EdgeInsets.symmetric(horizontal: AuraSpace.lg), child: TransportRow(playSize: 70)),
          const SizedBox(height: AuraSpace.xs),
          const HoldBubble(),
          const Spacer(),
          const _BottomSheetBar(),
        ],
      ),
    );
  }
}


/// Crossfades the artwork when the album changes (songs on the same album
/// keep the same picture, so nothing flickers). Instant with motion reduced.
class _ArtSwap extends StatelessWidget {
  const _ArtSwap({required this.track, required this.child});
  final Track track;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: Motion.artwork ? Motion.expressive : Duration.zero,
        switchInCurve: Motion.smooth,
        layoutBuilder: (current, previous) => Stack(fit: StackFit.passthrough, alignment: Alignment.center, children: [...previous, ?current]),
        child: KeyedSubtree(key: ValueKey(track.albumId), child: child),
      );
}

/// Seek bar that listens to the playback position itself, so the rest of
/// the player (full-screen artwork, titles, controls) doesn't rebuild five
/// times a second.
class _LiveSeekBar extends ConsumerWidget {
  const _LiveSeekBar({required this.track, required this.accent, this.style = ProgressBarStyle.line});
  final Track track;
  final Color accent;
  final ProgressBarStyle style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pos = ref.watch(positionProvider).value ?? Duration.zero;
    final dur = ref.watch(durationProvider).value ?? track.duration;
    return MarkedSeekBar(position: pos, duration: dur, accent: accent, style: style);
  }
}

/// Long-press anywhere on Now Playing: the things you reach for while a
/// song plays.
Future<void> showNowPlayingActions(BuildContext context, WidgetRef ref, Track t) {
  void go(BuildContext ctx, String route) {
    Navigator.pop(ctx);
    context.push(route);
  }

  return showLulamaSheet<void>(
    context,
    builder: (ctx) => SingleChildScrollView(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AuraSpace.page, AuraSpace.md, AuraSpace.page, AuraSpace.xs),
          child: Row(children: [
            Artwork(track: t, size: 48, radius: AuraRadius.small),
            const SizedBox(width: AuraSpace.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AuraType.heading.copyWith(color: Aura.of(ctx).text)),
                Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: AuraType.caption.copyWith(color: Aura.of(ctx).text2)),
              ]),
            ),
          ]),
        ),
        SheetAction(icon: LI.pin, label: 'Song moments & A–B loop', onTap: () {
          Navigator.pop(ctx);
          showSongMomentsSheet(context);
        }),
        SheetAction(icon: LI.lyrics, label: 'Lyrics', onTap: () => go(ctx, '/lyrics')),
        SheetAction(icon: LI.moon, label: 'Sleep timer', onTap: () => go(ctx, '/sleep')),
        SheetAction(icon: LI.eq, label: 'Equaliser', onTap: () => go(ctx, '/sound')),
        SheetAction(icon: LI.playlists, label: 'Add to playlist', onTap: () {
          Navigator.pop(ctx);
          pickPlaylistFor(context, ref, [t.id]);
        }),
        SheetAction(icon: LI.disc, label: 'Go to album', onTap: () => go(ctx, '/album/${t.albumId}')),
        SheetAction(icon: LI.user, label: 'Go to artist', onTap: () => go(ctx, '/artist/${Uri.encodeComponent(t.artist)}')),
        SheetAction(icon: LI.share, label: 'Share', onTap: () {
          Navigator.pop(ctx);
          shareTrack(t);
        }),
        const SizedBox(height: AuraSpace.md),
      ]),
    ),
  );
}
