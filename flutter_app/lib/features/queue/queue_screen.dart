import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../audio/player_controller.dart';
import '../../core/atmosphere/atmosphere_controller.dart';
import '../../core/atmosphere/palette_extractor.dart';
import '../../core/theme/icons.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/duration_format.dart';
import '../../core/widgets/artwork.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/pressable.dart';
import '../../data/models/track.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../common/track_tile.dart';

/// Queue drawer (7.6): current song on its artwork, a frosted drawer with
/// peek / half / full snap points, a deck of the next 3, then "LATER".
class QueueScreen extends ConsumerWidget {
  const QueueScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(currentTrackProvider);
    final upNext = ref.watch(upNextProvider);
    final tone = ref.watch(skinProvider.select((s) => s.tone));
    final h = MediaQuery.sizeOf(context).height;
    return Scaffold(
      backgroundColor: tone,
      body: Stack(
        children: [
          if (t != null) Positioned.fill(child: Artwork(track: t, radius: 0, cacheSize: 900)),
          Positioned.fill(
            child: TweenAnimationBuilder<Color?>(
              tween: ColorTween(end: ref.watch(playerGlowProvider)),
              duration: LulamaTokens.atmosphere,
              builder: (_, c, _) => DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [(c ?? LulamaTokens.deepTeal).withValues(alpha: 0.55), tone.withValues(alpha: 0.9)],
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ScreenHeader(title: 'Queue', leadingIcon: LI.down, leadingLabel: 'Close queue', onLeading: () => context.pop()),
                if (t != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 18, 22, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Glass(
                          radius: 999,
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                          child: Text('Now playing', style: T.body(15, weight: FontWeight.w500, tracking: 0.04)),
                        ),
                        const SizedBox(height: 12),
                        Text(t.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.display(46, weight: FontWeight.w700)),
                        const SizedBox(height: 6),
                        Text(t.artist, style: T.body(19, weight: FontWeight.w300, color: LulamaTokens.text2)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          DraggableScrollableSheet(
            initialChildSize: 0.66,
            minChildSize: 0.42,
            maxChildSize: 0.94,
            snap: true,
            snapSizes: const [0.42, 0.66, 0.94],
            builder: (context, scroll) => ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(LulamaTokens.radiusSheet)),
              child: Container(
                decoration: BoxDecoration(
                  color: Color.alphaBlend(Colors.white.withValues(alpha: 0.08), tone.withValues(alpha: 0.92)),
                  border: const Border(top: BorderSide(color: LulamaTokens.glassStroke)),
                ),
                child: _QueueBody(scroll: scroll, upNext: upNext, maxHeight: h),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QueueBody extends ConsumerWidget {
  const _QueueBody({required this.scroll, required this.upNext, required this.maxHeight});
  final ScrollController scroll;
  final List<Track> upNext;
  final double maxHeight;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final h = ref.read(audioHandlerProvider);
    final later = upNext.length > 1 ? upNext.sublist(1) : const <Track>[];
    final baseIndex = h.index + 2; // queue index of later[0]
    return CustomScrollView(
      controller: scroll,
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(width: 52, height: 6, decoration: BoxDecoration(color: Colors.white38, borderRadius: BorderRadius.circular(9))),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 6),
                child: Row(
                  children: [
                    Expanded(child: Text('Up next', style: T.display(34, weight: FontWeight.w700))),
                    Text('${upNext.length} in queue', style: T.body(16, color: LulamaTokens.text2)),
                  ],
                ),
              ),
              if (upNext.isEmpty)
                const EmptyState(title: 'Queue is empty', message: 'Use "Play next" or "Add to queue" from any song.')
              else
                _Deck(cards: upNext.take(3).toList()),
              if (upNext.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text('Swipe the card away to play the next song', style: T.body(15, color: LulamaTokens.text3)),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 6),
                child: Row(
                  children: [
                    Expanded(child: Text('LATER', style: T.label())),
                    if (upNext.length > 1)
                      GlassPill(
                        label: 'Save as playlist',
                        height: 40,
                        fontSize: 14,
                        onTap: () async {
                          final name = await promptText(context, title: 'Save queue as playlist', hint: 'Name', action: 'Save', maxLength: 40);
                          if (name == null) return;
                          final ids = [?h.current?.id, ...upNext.map((t) => t.id)];
                          await ref.read(playlistsProvider.notifier).create(name, ids);
                          if (context.mounted) showToast(context, 'Saved as $name');
                        },
                      ),
                    const SizedBox(width: 8),
                    if (upNext.isNotEmpty)
                      GlassPill(
                        label: 'Clear queue',
                        height: 40,
                        fontSize: 14,
                        onTap: () {
                          h.clearUpNext();
                          showToast(context, 'Queue cleared');
                        },
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        SliverReorderableList(
          itemCount: later.length,
          onReorderItem: (from, to) {
            h.moveTrack(baseIndex + from, baseIndex + to);
          },
          itemBuilder: (context, i) {
            final t = later[i];
            final qIndex = baseIndex + i;
            return Dismissible(
              key: ValueKey('later-${t.id}-$qIndex'),
              direction: DismissDirection.endToStart,
              onDismissed: (_) => h.removeAt(qIndex),
              background: Container(
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 28),
                color: LulamaTokens.salmon.withValues(alpha: 0.25),
                child: const Icon(LI.trash, color: LulamaTokens.salmon),
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => h.skipToQueueItem(qIndex),
                  onLongPress: () => _laterMenu(context, ref, t, qIndex),
                  child: Container(
                    height: 76,
                    padding: const EdgeInsets.only(left: 22, right: 8),
                    decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: LulamaTokens.hairline))),
                    child: Row(
                      children: [
                        SizedBox(width: 38, child: Text(twoDigits(i + 2), style: T.body(17, color: LulamaTokens.text2))),
                        Artwork(track: t, size: 54, radius: 14),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(18)),
                              Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(15, color: LulamaTokens.text2)),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Remove ${t.title}',
                          onPressed: () => h.removeAt(qIndex),
                          icon: const Icon(LI.close, color: LulamaTokens.text2),
                        ),
                        ReorderableDragStartListener(
                          index: i,
                          child: const Padding(
                            padding: EdgeInsets.all(10),
                            child: Icon(LI.drag, color: LulamaTokens.text2, semanticLabel: 'Drag to reorder'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        SliverToBoxAdapter(child: SizedBox(height: 40 + MediaQuery.paddingOf(context).bottom)),
      ],
    );
  }

  void _laterMenu(BuildContext context, WidgetRef ref, Track t, int qIndex) {
    final h = ref.read(audioHandlerProvider);
    showLulamaSheet(
      context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 12),
          SheetAction(icon: LI.play, label: 'Play now', onTap: () {
            Navigator.pop(ctx);
            h.skipToQueueItem(qIndex);
          }),
          SheetAction(icon: LI.listPlus, label: 'Play next', onTap: () {
            Navigator.pop(ctx);
            h.moveTrack(qIndex, h.index + 1);
          }),
          SheetAction(icon: LI.arrowUp, label: 'Move up', onTap: () {
            Navigator.pop(ctx);
            if (qIndex - 1 > h.index) h.moveTrack(qIndex, qIndex - 1);
          }),
          SheetAction(icon: LI.arrowDown, label: 'Move down', onTap: () {
            Navigator.pop(ctx);
            if (qIndex + 1 < h.tracks.length) h.moveTrack(qIndex, qIndex + 1);
          }),
          SheetAction(icon: LI.more, label: 'More for this song', onTap: () {
            Navigator.pop(ctx);
            showTrackMenu(context, ref, t);
          }),
          SheetAction(icon: LI.trash, label: 'Remove from queue', destructive: true, onTap: () {
            Navigator.pop(ctx);
            h.removeAt(qIndex);
          }),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

/// Stacked deck of the next 3 (cards 2 and 3 behind at −15 px, inset 16 px,
/// tinted with their art colour, opacity 0.7 / 0.4). Swipe the front away.
class _Deck extends ConsumerWidget {
  const _Deck({required this.cards});
  final List<Track> cards;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final h = ref.read(audioHandlerProvider);
    final skin = ref.watch(skinProvider);
    final front = cards.first;
    Color tint(Track t) {
      final p = ref.watch(paletteProvider(t)).value ?? ArtPalette.fallback;
      return p.chromatic ? p.vibrant : skin.glow;
    }

    Widget back(Track t, int depth) => Positioned(
          top: 30.0 - depth * 15,
          left: 22.0 + depth * 16,
          right: 22.0 + depth * 16,
          height: 140,
          child: Opacity(
            opacity: depth == 1 ? 0.7 : 0.4,
            child: Container(
              decoration: BoxDecoration(
                color: Color.lerp(tint(t), Colors.white, 0.35)!.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: LulamaTokens.glassStroke),
              ),
            ),
          ),
        );

    return SizedBox(
      height: 200,
      child: Stack(
        children: [
          if (cards.length > 2) back(cards[2], 2),
          if (cards.length > 1) back(cards[1], 1),
          Positioned(
            top: 30,
            left: 22,
            right: 22,
            height: 160,
            child: Dismissible(
              key: ValueKey('deck-${front.id}'),
              direction: DismissDirection.horizontal,
              onDismissed: (_) => h.skipToNext(),
              child: Glass(
                radius: 34,
                fill: const Color(0x33FFFFFF),
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Artwork(track: front, size: 128, radius: 22),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('NEXT', style: T.label(color: Colors.white70)),
                          const SizedBox(height: 4),
                          Text(front.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.display(26, weight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text('${front.artist} · ${fmtMs(front.durationMs)}',
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(16, color: LulamaTokens.text2)),
                        ],
                      ),
                    ),
                    Pressable(
                      onTap: h.skipToNext,
                      semanticLabel: 'Play ${front.title} now',
                      child: Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(color: skin.accent, shape: BoxShape.circle),
                        child: Icon(LI.skipTo, color: skin.onAccent, size: 26),
                      ),
                    ),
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
