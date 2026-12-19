import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../audio/player_controller.dart';
import '../../core/logic/ab_loop.dart';
import '../../core/theme/aura.dart';
import '../../core/theme/icons.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/duration_format.dart';
import '../../core/widgets/aura_components.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/glass_progress_bar.dart';
import '../../data/repositories/song_moments.dart';

/// The A–B loop of the current song.
final abLoopProvider = StreamProvider<AbLoop>((ref) => ref.watch(audioHandlerProvider).abLoopStream);

/// Moments pinned in the current song, in time order.
final currentMomentsProvider = Provider<List<SongMoment>>((ref) {
  final id = ref.watch(currentTrackProvider.select((t) => t?.id));
  if (id == null) return const [];
  return ref.watch(songMomentsProvider.select((m) => m[id] ?? const <SongMoment>[]));
});

/// A seek bar for the current song with its moments and A–B loop drawn on.
class MarkedSeekBar extends ConsumerWidget {
  const MarkedSeekBar({
    super.key,
    required this.position,
    required this.duration,
    required this.accent,
    this.style = ProgressBarStyle.line,
    this.center,
    this.color,
  });

  final Duration position;
  final Duration duration;
  final Color accent;
  final ProgressBarStyle style;
  final Widget? center;
  final Color? color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final moments = ref.watch(currentMomentsProvider);
    final loop = ref.watch(abLoopProvider).value ?? AbLoop.none;
    return SeekBar(
      position: position,
      duration: duration,
      accent: accent,
      style: style,
      center: center,
      color: color,
      marks: [for (final m in moments) m.at],
      loopFrom: loop.a,
      loopTo: loop.b,
      onSeek: (d) => ref.read(playerProvider).seek(d),
    );
  }
}

/// "Song moments": pin the part you're hearing, jump back to pins, and the
/// A–B loop. Everything stays on the phone.
Future<void> showSongMomentsSheet(BuildContext context) => showLulamaSheet<void>(
      context,
      builder: (ctx) => const _MomentsSheet(),
    );

class _MomentsSheet extends ConsumerWidget {
  const _MomentsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = Aura.of(context);
    final track = ref.watch(currentTrackProvider);
    final moments = ref.watch(currentMomentsProvider);
    final loop = ref.watch(abLoopProvider).value ?? AbLoop.none;
    final pos = ref.watch(positionProvider).value ?? Duration.zero;
    final handler = ref.read(audioHandlerProvider);

    if (track == null) {
      return Padding(
        padding: const EdgeInsets.all(AuraSpace.lg),
        child: Text('Play a song to pin moments in it.', style: T.body(14, color: a.text2)),
      );
    }

    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.md, AuraSpace.lg, AuraSpace.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Song moments', style: T.display(22)),
            const SizedBox(height: AuraSpace.xxs),
            Text('Pin the parts you love and jump straight back. Kept on this phone.',
                style: T.body(13, color: a.text2)),
            const SizedBox(height: AuraSpace.md),
            AuraButton.primary(
              label: 'Pin this moment · ${fmtDuration(pos)}',
              icon: LI.pin,
              expand: true,
              onTap: () {
                ref.read(songMomentsProvider.notifier).pin(track.id, pos);
                showToast(context, 'Pinned ${fmtDuration(pos)}');
              },
            ),
            const SizedBox(height: AuraSpace.sm),
            GlassPill(
              key: const ValueKey('ab-loop'),
              label: loop.label,
              icon: LI.repeat,
              selected: loop.a != null,
              expand: true,
              onTap: handler.tapAbLoop,
            ),
            const SizedBox(height: AuraSpace.md),
            if (moments.isEmpty)
              Text('No moments in this song yet.', style: T.body(13, color: a.text2))
            else
              for (final m in moments)
                ListTile(
                  key: ValueKey('moment-${m.ms}'),
                  contentPadding: EdgeInsets.zero,
                  minTileHeight: 52,
                  leading: Text(fmtDuration(m.at),
                      style: T.body(15, weight: FontWeight.w700, color: a.warm ?? a.accent).copyWith(fontFeatures: T.tabular)),
                  title: Text(m.label.isEmpty ? 'Moment' : m.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AuraType.body.copyWith(color: a.text)),
                  onTap: () => ref.read(playerProvider).seek(m.at),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(
                      tooltip: 'Name moment ${fmtDuration(m.at)}',
                      icon: Icon(LI.edit, size: AuraIcon.small, color: a.text2),
                      onPressed: () async {
                        final name = await promptText(context, title: 'Name this moment', initial: m.label, hint: 'The bridge, the drop…', maxLength: SongMomentsStore.maxLabel);
                        if (name != null) ref.read(songMomentsProvider.notifier).rename(track.id, m, name);
                      },
                    ),
                    IconButton(
                      tooltip: 'Remove moment ${fmtDuration(m.at)}',
                      icon: Icon(LI.trash, size: AuraIcon.small, color: a.text2),
                      onPressed: () => ref.read(songMomentsProvider.notifier).remove(track.id, m),
                    ),
                  ]),
                ),
          ],
        ),
      ),
    );
  }
}
