import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../../core/theme/aura.dart';
import '../../audio/hold_seek_controller.dart';
import '../../audio/player_controller.dart';
import '../../core/skins/skin_config.dart';
import '../../core/theme/icons.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/duration_format.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/pressable.dart';
import '../../data/repositories/settings_repository.dart';
import '../../core/theme/motion.dart';

/// Shared hold-to-seek bubble text ("+25 s → 1:58"), null when hidden.
final holdBubbleProvider = NotifierProvider<_Bubble, String?>(_Bubble.new);

class _Bubble extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? v) => state = v;
}

/// Previous / Next with hold-to-seek (7.20). A short tap keeps its meaning.
class HoldSeekButton extends ConsumerStatefulWidget {
  const HoldSeekButton({super.key, required this.forward, required this.child, this.size = 56});
  final bool forward;
  final Widget child;
  final double size;

  @override
  ConsumerState<HoldSeekButton> createState() => _HoldSeekButtonState();
}

class _HoldSeekButtonState extends ConsumerState<HoldSeekButton> {
  final _ctl = HoldSeekController();
  int? _target;
  bool _down = false;

  @override
  void dispose() {
    _ctl.cancel();
    super.dispose();
  }

  void _start() {
    final h = ref.read(audioHandlerProvider);
    final dur = h.player.duration ?? h.current?.duration ?? Duration.zero;
    setState(() => _down = true);
    _target = null;
    _ctl.start(
      direction: widget.forward ? 1 : -1,
      baseStepSec: ref.read(settingsProvider).holdSeekStep,
      initialPositionSec: h.player.position.inSeconds,
      durationSec: dur.inSeconds,
      onHoldStart: Motion.thud,
      onStep: (target, total) {
        _target = target;
        Motion.tick();
        final sign = total >= 0 ? '+' : '−';
        ref.read(holdBubbleProvider.notifier).set('$sign${total.abs()} s → ${fmtDuration(Duration(seconds: target))}');
      },
    );
  }

  void _end({bool cancelled = false}) {
    final wasHold = _ctl.stop();
    setState(() => _down = false);
    ref.read(holdBubbleProvider.notifier).set(null);
    final player = ref.read(playerProvider);
    if (wasHold) {
      if (_target != null) player.seek(Duration(seconds: _target!));
    } else if (!cancelled) {
      Motion.tap();
      widget.forward ? player.next() : player.previous();
    }
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.forward ? 'Next. Hold to fast-forward' : 'Previous. Hold to rewind';
    return Semantics(
      button: true,
      label: label,
      onTap: () => widget.forward ? ref.read(playerProvider).next() : ref.read(playerProvider).previous(),
      child: ExcludeSemantics(
        child: Listener(
          onPointerDown: (_) => _start(),
          onPointerUp: (_) => _end(),
          onPointerCancel: (_) => _end(cancelled: true),
          child: AnimatedScale(
            scale: _down ? 0.92 : 1,
            duration: LulamaTokens.press,
            child: SizedBox.square(dimension: widget.size, child: Center(child: widget.child)),
          ),
        ),
      ),
    );
  }
}

/// Floating "+25 s → 1:58" bubble.
class HoldBubble extends ConsumerWidget {
  const HoldBubble({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = ref.watch(holdBubbleProvider);
    final skin = ref.watch(skinProvider);
    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: text == null ? 0 : 1,
        duration: LulamaTokens.press,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: AuraSpace.md, vertical: AuraSpace.sm),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(AuraRadius.full), boxShadow: [
            BoxShadow(color: skin.accent.withValues(alpha: 0.4), blurRadius: 24),
          ]),
          child: Text(text ?? '', style: T.body(15, weight: FontWeight.w700, color: LulamaTokens.midnight).copyWith(fontFeatures: T.tabular)),
        ),
      ),
    );
  }
}

/// The big lime play/pause with a lime glow. Long-press = stop.
class PlayPauseButton extends ConsumerWidget {
  const PlayPauseButton({super.key, this.size = 76, this.glow = true});
  final double size;
  final bool glow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playing = ref.watch(playingProvider).value ?? false;
    final skin = ref.watch(skinProvider);
    final player = ref.read(playerProvider);
    return Pressable(
      onTap: player.toggle,
      onLongPress: () async {
        final h = ref.read(audioHandlerProvider);
        await h.pause();
        await h.seek(Duration.zero);
      },
      semanticLabel: playing ? 'Pause' : 'Play',
      child: Container(
        width: size + (glow ? 18 : 0),
        height: size + (glow ? 18 : 0),
        decoration: glow
            ? BoxDecoration(shape: BoxShape.circle, color: skin.accent.withValues(alpha: 0.25), boxShadow: [
                BoxShadow(color: skin.accent.withValues(alpha: 0.45), blurRadius: 36, spreadRadius: 2),
              ])
            : null,
        alignment: Alignment.center,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: skin.accent, shape: BoxShape.circle),
          child: AnimatedSwitcher(
            duration: LulamaTokens.press,
            transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
            child: Icon(playing ? LI.pause : LI.play,
                key: ValueKey(playing), color: skin.onAccent, size: size * 0.38, fill: 1),
          ),
        ),
      ),
    );
  }
}

/// shuffle · previous · play · next · repeat (7.4).
class TransportRow extends ConsumerWidget {
  const TransportRow({super.key, this.playSize = 76, this.compact = false, this.trailing});
  final double playSize;
  final bool compact;

  /// Replaces the repeat button (e.g. share on the lyrics screen).
  final Widget? trailing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shuffle = ref.watch(shuffleProvider).value ?? false;
    final loop = ref.watch(loopModeProvider).value ?? LoopMode.off;
    final player = ref.read(playerProvider);
    final skin = ref.watch(skinProvider);
    final solid = skin.buttons == ButtonStyleKind.solid;
    Widget mode({required IconData icon, required bool on, required String label, required VoidCallback onTap, String? badge}) =>
        Pressable(
          onTap: onTap,
          semanticLabel: label,
          child: SizedBox.square(
            dimension: 52,
            child: Stack(
              alignment: Alignment.center,
              children: [
                AnimatedContainer(
                  duration: LulamaTokens.ui,
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: on ? skin.accent : Colors.transparent),
                  child: Icon(icon, size: 24, color: on ? skin.onAccent : Colors.white.withValues(alpha: 0.85)),
                ),
                if (badge != null)
                  Positioned(
                    right: 2,
                    top: 2,
                    child: Container(
                      width: 18,
                      height: 18,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: skin.tone, width: 2)),
                      child: Text(badge, style: T.body(10, weight: FontWeight.w700, color: LulamaTokens.midnight)),
                    ),
                  ),
              ],
            ),
          ),
        );
    Widget skip(bool fwd) => HoldSeekButton(
          forward: fwd,
          child: solid
              ? Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(color: skin.surface, shape: BoxShape.circle),
                  child: Icon(fwd ? LI.ffwd : LI.rewind, size: 26, color: Colors.white),
                )
              : Icon(fwd ? LI.ffwd : LI.rewind, size: 30, color: Colors.white),
        );
    // Small phones: shrink the play button first (not below 64), then scale
    // the row down slightly so it never overflows.
    return LayoutBuilder(builder: (context, k) {
      const others = 2 * 52.0 + 2 * 56.0 + 18; // shuffle, repeat, two skips, play glow
      final ps = k.maxWidth.isFinite ? math.min(playSize, math.max(64.0, k.maxWidth - others)) : playSize;
      final row = _row(mode, skip, ps, shuffle, loop, player);
      return k.maxWidth < others + ps ? FittedBox(fit: BoxFit.scaleDown, child: SizedBox(width: others + ps, child: row)) : row;
    });
  }

  Widget _row(
    Widget Function({required IconData icon, required bool on, required String label, required VoidCallback onTap, String? badge}) mode,
    Widget Function(bool) skip,
    double playSize,
    bool shuffle,
    LoopMode loop,
    Player player,
  ) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        mode(
          icon: LI.shuffle,
          on: shuffle,
          label: shuffle ? 'Shuffle on' : 'Shuffle off',
          onTap: player.toggleShuffle,
        ),
        skip(false),
        PlayPauseButton(size: playSize),
        skip(true),
        trailing ??
            mode(
              icon: loop == LoopMode.one ? LI.repeat1 : LI.repeat,
              on: loop != LoopMode.off,
              label: switch (loop) {
                LoopMode.off => 'Repeat off',
                LoopMode.all => 'Repeat all',
                LoopMode.one => 'Repeat one',
              },
              badge: loop == LoopMode.one ? '1' : null,
              onTap: player.cycleRepeat,
            ),
      ],
    );
  }
}

/// Three big frosted glass controls (Cinematic / landscape).
class GlassControls extends ConsumerWidget {
  const GlassControls({super.key, this.size = 92});
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playing = ref.watch(playingProvider).value ?? false;
    final player = ref.read(playerProvider);
    Widget glass(IconData icon) => SizedBox.square(
          dimension: size,
          child: Glass(shape: BoxShape.circle, child: Center(child: Icon(icon, color: Colors.white, size: size * 0.32))),
        );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        HoldSeekButton(forward: false, size: size, child: glass(LI.prev)),
        SizedBox(width: size * 0.25),
        Pressable(onTap: player.toggle, semanticLabel: playing ? 'Pause' : 'Play', child: glass(playing ? LI.pause : LI.play)),
        SizedBox(width: size * 0.25),
        HoldSeekButton(forward: true, size: size, child: glass(LI.next)),
      ],
    );
  }
}
