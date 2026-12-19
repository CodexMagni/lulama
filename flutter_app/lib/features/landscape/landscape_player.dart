import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/theme/aura.dart';
import '../../audio/player_controller.dart';
import '../../audio/sleep_timer.dart';
import '../../core/atmosphere/atmosphere_controller.dart';
import '../../core/theme/icons.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/artwork.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/glass_progress_bar.dart';
import '../../data/repositories/settings_repository.dart';
import '../now_playing/player_controls.dart';

/// Ticks once per second for clocks.
final clockProvider = StreamProvider<DateTime>(
  (ref) => Stream.periodic(const Duration(seconds: 1), (_) => DateTime.now()),
);

/// Landscape (7.19): player left, clock + date + next 3 right. Respects the
/// side cutout through SafeArea.
class LandscapePlayer extends ConsumerWidget {
  const LandscapePlayer({super.key, this.lockMode = false});
  final bool lockMode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(currentTrackProvider);
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    final pos = ref.watch(positionProvider).value ?? Duration.zero;
    final dur = ref.watch(durationProvider).value ?? t?.duration ?? Duration.zero;
    final upNext = ref.watch(upNextProvider).take(3).toList();
    final sleep = ref.watch(sleepTimerProvider);
    final glow = ref.watch(playerGlowProvider);
    final skin = ref.watch(skinProvider);
    final use24 = MediaQuery.alwaysUse24HourFormatOf(context);

    return Scaffold(
      backgroundColor: skin.tone,
      body: Row(
        children: [
          Expanded(
            flex: 3,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (t != null) Artwork(track: t, radius: 0, cacheSize: 1200),
                TweenAnimationBuilder<Color?>(
                  tween: ColorTween(end: glow),
                  duration: LulamaTokens.atmosphere,
                  builder: (_, c, _) => DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        stops: const [0, 0.7, 1],
                        colors: [(c ?? glow).withValues(alpha: 0.7), (c ?? glow).withValues(alpha: 0.55), skin.tone],
                      ),
                    ),
                  ),
                ),
                SafeArea(
                  right: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(AuraSpace.xxl, AuraSpace.lg, AuraSpace.lg, AuraSpace.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Glass(
                              radius: 999,
                              padding: const EdgeInsets.symmetric(horizontal: AuraSpace.md, vertical: AuraSpace.xs),
                              child: Text(lockMode ? 'Locked' : 'Playing', style: T.body(15, weight: FontWeight.w500)),
                            ),
                            const Spacer(),
                            if (!lockMode)
                              GlassButton(icon: LI.down, label: 'Close player', onTap: () => context.pop()),
                          ],
                        ),
                        const Spacer(),
                        if (t != null) ...[
                          Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.display(44, weight: FontWeight.w700)),
                          const SizedBox(height: AuraSpace.xxs),
                          Text(t.artist, style: T.body(19, weight: FontWeight.w300, color: Aura.of(context).text2)),
                          const SizedBox(height: AuraSpace.md),
                          SizedBox(
                            width: 420,
                            child: SeekBar(
                              position: pos,
                              duration: dur,
                              accent: skin.accent,
                              style: ProgressBarStyle.glass,
                              onSeek: (d) => ref.read(playerProvider).seek(d),
                            ),
                          ),
                          const SizedBox(height: AuraSpace.md),
                          const GlassControls(size: 64),
                        ],
                      ],
                    ),
                  ),
                ),
                const Align(alignment: Alignment(0, 0.2), child: HoldBubble()),
              ],
            ),
          ),
          Expanded(
            flex: 2,
            child: SafeArea(
              left: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AuraSpace.md, AuraSpace.lg, AuraSpace.xxl, AuraSpace.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    FittedBox(
                      child: Text(DateFormat(use24 ? 'HH:mm' : 'h:mm').format(now),
                          style: T.clock(112).copyWith(fontFeatures: T.tabular)),
                    ),
                    Text(DateFormat('EEEE · d MMMM').format(now), style: T.body(20, color: Aura.of(context).text2)),
                    const Spacer(),
                    if (upNext.isNotEmpty) ...[
                      Text('UP NEXT', style: T.label(color: Aura.of(context).text2)),
                      const SizedBox(height: AuraSpace.sm),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          for (final u in upNext)
                            Padding(padding: const EdgeInsets.only(left: AuraSpace.sm), child: Artwork(track: u, size: 76, radius: 18)),
                        ],
                      ),
                      const SizedBox(height: AuraSpace.sm),
                      Text(upNext.map((u) => u.title).join(' · '),
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(15, color: Aura.of(context).text2)),
                    ],
                    if (sleep.active) ...[
                      const SizedBox(height: AuraSpace.sm),
                      Text(sleep.label, style: T.body(15, color: skin.accent)),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
