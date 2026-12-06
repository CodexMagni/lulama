import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../audio/player_controller.dart';
import '../../core/logic/listening_insights.dart';
import '../../core/theme/aura.dart';
import '../../core/theme/icons.dart';
import '../../core/widgets/artwork.dart';
import '../../core/widgets/aura_components.dart';
import '../../core/widgets/pressable.dart';
import '../../data/models/track.dart';
import 'insights_controller.dart';

IconData moodIcon(Mood m) => switch (m) {
      Mood.morning => LI.sun,
      Mood.focus => LI.clock,
      Mood.workout => LI.zap,
      Mood.lateNight => LI.moon,
      Mood.forgotten => LI.history,
    };

/// Home: mixes made from when and how you listen. Only mixes with enough
/// songs appear; the one for this time of day comes first.
class MoodShelf extends ConsumerWidget {
  const MoodShelf({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mixes = ref.watch(moodMixesProvider).value ?? const [];
    if (mixes.isEmpty) return const SizedBox.shrink();
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const AuraSectionHeader('Mixes for you', subtitle: 'Made from when and how you listen'),
      SizedBox(
        height: 120 + 20 * textScale,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AuraSpace.page),
          itemCount: mixes.length,
          separatorBuilder: (_, _) => const SizedBox(width: AuraSpace.sm),
          itemBuilder: (_, i) => MoodCard(mood: mixes[i].$1, tracks: mixes[i].$2, suggested: i == 0),
        ),
      ),
    ]);
  }
}

class MoodCard extends ConsumerWidget {
  const MoodCard({super.key, required this.mood, required this.tracks, this.suggested = false});
  final Mood mood;
  final List<Track> tracks;
  final bool suggested;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = Aura.of(context);
    return Pressable(
      onTap: () => ref.read(playerProvider).playList(tracks, from: mood.title),
      onLongPress: () => showAuraToast(context, mood.how),
      semanticLabel: 'Play ${mood.title} mix, ${tracks.length} songs. ${mood.how}',
      child: Container(
        width: 156,
        padding: const EdgeInsets.all(AuraSpace.sm),
        decoration: BoxDecoration(
          color: suggested ? a.tint : a.card,
          borderRadius: BorderRadius.circular(AuraRadius.medium),
          border: Border.all(color: a.hairline),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(moodIcon(mood), size: AuraIcon.small, color: a.accent),
            const Spacer(),
            // Up to three covers, overlapping.
            SizedBox(
              width: 28 + 16.0 * (tracks.take(3).length - 1),
              height: 28,
              child: Stack(children: [
                for (final (i, t) in tracks.take(3).indexed)
                  Positioned(left: 16.0 * i, child: Artwork(track: t, size: 28, radius: AuraRadius.small)),
              ]),
            ),
          ]),
          const Spacer(),
          Text(mood.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AuraType.heading.copyWith(color: a.text)),
          Text('${tracks.length} songs', style: AuraType.caption.copyWith(color: a.text2)),
        ]),
      ),
    );
  }
}

/// Home: what you played on this date in earlier years.
class OnThisDaySection extends ConsumerWidget {
  const OnThisDaySection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final days = ref.watch(onThisDayProvider).value ?? const [];
    if (days.isEmpty) return const SizedBox.shrink();
    final d = days.first;
    final a = Aura.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      AuraSectionHeader(
        'On this day',
        subtitle: d.title,
        trailing: AuraIconButton(
          icon: LI.play,
          label: 'Play what you played ${d.title.toLowerCase()}',
          filled: true,
          onTap: () => ref.read(playerProvider).playList(d.tracks, from: d.title.toLowerCase()),
        ),
      ),
      for (final (i, t) in d.tracks.take(3).indexed)
        AuraSongRow(track: t, onTap: () => ref.read(playerProvider).playList(d.tracks, index: i, from: d.title.toLowerCase())),
      if (d.tracks.length > 3)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AuraSpace.page),
          child: Text('and ${d.tracks.length - 3} more', style: AuraType.caption.copyWith(color: a.text2)),
        ),
    ]);
  }
}
