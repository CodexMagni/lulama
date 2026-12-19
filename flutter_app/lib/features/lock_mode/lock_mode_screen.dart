import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../core/theme/aura.dart';
import '../../audio/player_controller.dart';
import '../../audio/sleep_timer.dart';
import '../../core/atmosphere/atmosphere_controller.dart';
import '../../core/theme/icons.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/artwork.dart';
import '../../core/widgets/atmosphere_background.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/glass_progress_bar.dart';
import '../../core/widgets/lulama_logo.dart';
import '../../core/widgets/pressable.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../landscape/landscape_player.dart';
import '../../core/theme/motion.dart';

/// In-app Lock Mode (7.18): giant clock + widget tile. Every touch is
/// ignored except the swipe-up unlock and (unless locked too) the tile's
/// buttons — pocket mode.
class LockModeScreen extends ConsumerStatefulWidget {
  const LockModeScreen({super.key});
  @override
  ConsumerState<LockModeScreen> createState() => _LockModeScreenState();
}

class _LockModeScreenState extends ConsumerState<LockModeScreen> {
  double _drag = 0;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    if (ref.read(settingsProvider).lockKeepAwake) {
      WakelockPlus.enable().catchError((Object _) {});
    }
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    WakelockPlus.disable().catchError((Object _) {});
    super.dispose();
  }

  void _unlock() {
    Motion.thud();
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false, // back button does nothing; swipe up to unlock
      child: OrientationBuilder(builder: (context, o) {
        if (o == Orientation.landscape) {
          return GestureDetector(
            onVerticalDragEnd: (d) {
              if ((d.primaryVelocity ?? 0) < -500) _unlock();
            },
            child: AbsorbPointer(
              absorbing: ref.watch(settingsProvider).lockTileButtonsLocked,
              child: const LandscapePlayer(lockMode: true),
            ),
          );
        }
        return _portrait(context);
      }),
    );
  }

  Widget _portrait(BuildContext context) {
    final t = ref.watch(currentTrackProvider);
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    final settings = ref.watch(settingsProvider);
    final sleep = ref.watch(sleepTimerProvider);
    final use24 = MediaQuery.alwaysUse24HourFormatOf(context);
    final h = MediaQuery.sizeOf(context).height;

    return Scaffold(
      backgroundColor: ref.watch(skinProvider).tone,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onVerticalDragUpdate: (d) => setState(() => _drag = (_drag - d.delta.dy).clamp(0, h * 0.4)),
        onVerticalDragEnd: (d) {
          if (_drag > h * 0.18 || (d.primaryVelocity ?? 0) < -800) {
            _unlock();
          } else {
            setState(() => _drag = 0);
          }
        },
        child: AtmosphereBackground(
          track: t,
          glow: Color.lerp(ref.watch(playerGlowProvider), Colors.black, 0.4),
          imageOpacity: 0.6,
          fadeStop: 0.9,
          child: Transform.translate(
            offset: Offset(0, -_drag * 0.5),
            child: Opacity(
              opacity: (1 - _drag / (h * 0.4)).clamp(0.3, 1),
              child: SafeArea(
                child: Column(
                  children: [
                    const SizedBox(height: AuraSpace.lg),
                    const Icon(LI.lock, color: Colors.white, size: 26),
                    const SizedBox(height: AuraSpace.sm),
                    Text(DateFormat('EEEE, d MMMM').format(now), style: T.body(22, weight: FontWeight.w500, color: Aura.of(context).text2)),
                    // Short phones: the clock gives way to the controls.
                    Flexible(
                      flex: 4,
                      child: FittedBox(
                        child: Text(DateFormat(use24 ? 'HH:mm' : 'h:mm').format(now),
                            style: T.clock(128, weight: FontWeight.w300).copyWith(fontFeatures: T.tabular)),
                      ),
                    ),
                    const Spacer(),
                    if (t != null) _Tile(locked: settings.lockTileButtonsLocked),
                    const SizedBox(height: AuraSpace.lg),
                    Wrap(
                      spacing: 10,
                      children: [
                        if (sleep.active) _Chip(sleep.label),
                        const _Chip('Touch locked'),
                      ],
                    ),
                    const Spacer(),
                    const Icon(LI.up, color: Colors.white70, size: 28),
                    const SizedBox(height: AuraSpace.xs),
                    Text('SWIPE UP TO UNLOCK', style: T.body(15, weight: FontWeight.w500, tracking: 0.2, color: Aura.of(context).text2)),
                    const SizedBox(height: AuraSpace.lg),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AuraSpace.md, vertical: AuraSpace.sm),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(AuraRadius.full)),
        child: Text(text, style: T.body(16)),
      );
}

/// Widget tile (360 px, radius 36): art full-bleed, logo + title + like,
/// progress with times, glass prev / lime play / glass next.
class _Tile extends ConsumerWidget {
  const _Tile({required this.locked});
  final bool locked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(currentTrackProvider)!;
    final pos = ref.watch(positionProvider).value ?? Duration.zero;
    final dur = ref.watch(durationProvider).value ?? t.duration;
    final playing = ref.watch(playingProvider).value ?? false;
    final skin = ref.watch(skinProvider);
    final liked = ref.watch(libraryProvider.select((l) => l.byId[t.id]?.liked ?? false));
    final player = ref.read(playerProvider);
    final w = MediaQuery.sizeOf(context).width - 44;
    final size = w.clamp(260.0, 420.0);

    Widget round(IconData icon, VoidCallback onTap, String label, {bool lime = false, double d = 76}) => Pressable(
          onTap: locked ? null : onTap,
          semanticLabel: label,
          child: lime
              ? Container(
                  width: d,
                  height: d,
                  decoration: BoxDecoration(color: skin.accent, shape: BoxShape.circle),
                  child: Icon(icon, size: d * 0.36, color: skin.onAccent),
                )
              : SizedBox.square(
                  dimension: d,
                  child: Glass(shape: BoxShape.circle, child: Center(child: Icon(icon, color: Colors.white, size: d * 0.34))),
                ),
        );

    return SizedBox(
      width: size,
      height: size * 0.92,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AuraRadius.large),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Artwork(track: t, radius: 0, cacheSize: (size * 2.5).round()),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0, 0.3, 0.6, 1],
                  colors: [Color(0x99030407), Color(0x00030407), Color(0x00030407), Color(0xB3030407)],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AuraSpace.lg),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(color: LulamaTokens.midnight, borderRadius: BorderRadius.circular(AuraRadius.medium)),
                        alignment: Alignment.center,
                        child: LulamaLogo(height: 20, accent: skin.accent),
                      ),
                      const SizedBox(width: AuraSpace.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(20, weight: FontWeight.w600)),
                            Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(16, color: Aura.of(context).text2)),
                          ],
                        ),
                      ),
                      round(liked ? LI.heartFill : LI.heart, player.likeCurrent, liked ? 'Unlike' : 'Like', d: 56),
                    ],
                  ),
                  const Spacer(),
                  SeekBar(
                    position: pos,
                    duration: dur,
                    accent: skin.accent,
                    remainingTime: true,
                    enabled: !locked,
                    onSeek: (d) => ref.read(playerProvider).seek(d),
                  ),
                  const SizedBox(height: AuraSpace.xxs),
                  LayoutBuilder(builder: (context, k) {
                    final row = Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        round(LI.rewind, player.previous, 'Previous'),
                        round(playing ? LI.pause : LI.play, player.toggle, playing ? 'Pause' : 'Play', lime: true, d: 92),
                        round(LI.ffwd, player.next, 'Next'),
                      ],
                    );
                    const need = 248.0;
                    return k.maxWidth >= need ? row : FittedBox(fit: BoxFit.scaleDown, child: SizedBox(width: need, child: row));
                  }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
