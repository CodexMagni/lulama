import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';

import '../../audio/player_controller.dart';
import '../../core/logic/queue_timeline.dart';
import '../../core/theme/aura.dart';
import '../../core/theme/icons.dart';
import '../../core/widgets/artwork.dart';
import '../../core/widgets/aura_components.dart';
import '../../core/widgets/common.dart';
import '../../data/repositories/library_repository.dart';
import '../common/track_tile.dart';

/// Up Next: one timeline. Played songs above (newest nearest), the playing
/// song in the middle, then "Playing next" (added by hand) and the rest of
/// the album or playlist. Opens scrolled to the playing song.
class QueueScreen extends ConsumerStatefulWidget {
  const QueueScreen({super.key});
  @override
  ConsumerState<QueueScreen> createState() => _QueueScreenState();
}

class _QueueScreenState extends ConsumerState<QueueScreen> {
  final _scroll = ScrollController();
  final _nowKey = GlobalKey();
  final _listKey = GlobalKey();
  bool _showAllHistory = false;
  bool _nowVisible = true;

  /// Which way the playing song went off screen (it may no longer be built).
  bool _nowAbove = false;

  @override
  void initState() {
    super.initState();
    // Measured after layout, so positions are the new ones.
    _scroll.addListener(() => WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _checkNowVisible();
        }));
    WidgetsBinding.instance.addPostFrameCallback((_) => _jumpToNow(animate: false));
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _jumpToNow({bool animate = true}) async {
    // Far away, the playing song's row isn't built: step towards it a
    // screen at a time until it is, then glide the rest of the way.
    for (var i = 0; i < 40 && _nowKey.currentContext == null && _scroll.hasClients; i++) {
      final p = _scroll.position;
      final target = (_nowAbove ? p.pixels - p.viewportDimension : p.pixels + p.viewportDimension).clamp(p.minScrollExtent, p.maxScrollExtent);
      if (target == p.pixels) break;
      p.jumpTo(target);
      await WidgetsBinding.instance.endOfFrame;
    }
    final ctx = _nowKey.currentContext;
    if (!mounted || ctx == null || !ctx.mounted) return;
    final duration = animate ? AuraMotion.of(context, AuraMotion.slow) : Duration.zero;
    await Scrollable.ensureVisible(
      ctx,
      alignment: 0.3,
      duration: duration,
      curve: AuraMotion.standard,
    );
  }

  void _checkNowVisible() {
    final box = _nowKey.currentContext?.findRenderObject() as RenderBox?;
    final view = _listKey.currentContext?.findRenderObject() as RenderBox?;
    var visible = false;
    if (box != null && box.attached && view != null) {
      final top = box.localToGlobal(Offset.zero, ancestor: view).dy;
      visible = top + box.size.height > 0 && top < view.size.height;
      if (!visible) _nowAbove = top < 0;
    }
    if (visible != _nowVisible) setState(() => _nowVisible = visible);
  }

  void _remove(TimelineEntry e) {
    final h = ref.read(audioHandlerProvider);
    final wasManual = h.manual[e.queueIndex];
    h.removeAt(e.queueIndex);
    showAuraToast(context, 'Removed ${e.track.title}', actionLabel: 'Undo', onAction: () => h.insertAt(e.queueIndex, e.track, manual: wasManual));
  }

  Future<void> _saveAsPlaylist(QueueTimeline tl) async {
    final name = await promptText(context, title: 'Save queue as playlist', hint: 'Name', action: 'Save', maxLength: 40);
    if (name == null || name.trim().isEmpty) return;
    final ids = [?tl.current?.track.id, for (final e in [...tl.playingNext, ...tl.fromSource]) e.track.id];
    await ref.read(playlistsProvider.notifier).create(name.trim(), ids);
    if (mounted) showAuraToast(context, 'Saved as ${name.trim()}');
  }

  @override
  Widget build(BuildContext context) {
    // Rows can appear or go above the playing song without a scroll (history
    // expanded, a song removed), so check again after every build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _checkNowVisible();
    });
    final a = Aura.of(context);
    final tl = ref.watch(queueTimelineProvider);
    final source = ref.watch(queueSourceProvider).value;
    final h = ref.read(audioHandlerProvider);
    final played = tl.shownPlayed(expanded: _showAllHistory);
    final hiddenPlayed = tl.played.length - played.length;

    Widget upcoming(List<TimelineEntry> group, String keyPrefix) => SliverReorderableList(
          itemCount: group.length,
          onReorderItem: (from, to) => h.moveTrack(group[from].queueIndex, group[to].queueIndex),
          itemBuilder: (context, i) {
            final e = group[i];
            return Dismissible(
              key: ValueKey('$keyPrefix-${e.track.id}-${e.queueIndex}'),
              direction: DismissDirection.endToStart,
              onDismissed: (_) => _remove(e),
              background: Container(
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: AuraSpace.lg),
                color: a.danger.withValues(alpha: 0.2),
                child: Icon(LI.trash, color: a.danger, size: AuraIcon.large, semanticLabel: 'Remove'),
              ),
              child: Material(
                type: MaterialType.transparency,
                child: AuraSongRow(
                  track: e.track,
                  onTap: () => h.skipToQueueItem(e.queueIndex),
                  onMore: () => _rowMenu(e),
                  trailing: ReorderableDragStartListener(
                    index: i,
                    child: SizedBox.square(
                      dimension: AuraIcon.target,
                      child: Icon(LI.drag, size: AuraIcon.small, color: a.text2, semanticLabel: 'Drag to reorder ${e.track.title}'),
                    ),
                  ),
                ),
              ),
            );
          },
        );

    return Scaffold(
      backgroundColor: a.background,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0, 0.5],
            colors: [a.tint.withValues(alpha: 0.35), a.background],
          ),
        ),
        child: SafeArea(
          child: Column(children: [
            _Header(timeline: tl),
            Expanded(
              child: Stack(children: [
                CustomScrollView(
                  key: _listKey,
                  controller: _scroll,
                  slivers: [
                    if (tl.current == null)
                      const SliverFillRemaining(
                        hasScrollBody: false,
                        child: AuraEmptyState(
                          icon: LI.playlists,
                          title: 'Nothing playing',
                          message: 'Play a song, album or playlist and it shows up here.',
                        ),
                      )
                    else ...[
                      if (tl.played.isNotEmpty) ...[
                        SliverToBoxAdapter(
                          child: AuraSectionHeader(
                            'Played',
                            subtitle: '${tl.played.length} song${tl.played.length == 1 ? '' : 's'} this session',
                            trailing: tl.played.length > QueueTimeline.collapsedPlayed
                                ? TextButton(
                                    onPressed: () => setState(() => _showAllHistory = !_showAllHistory),
                                    child: Text(_showAllHistory ? 'Show less' : 'Show all history',
                                        style: AuraType.caption.copyWith(color: a.accent, fontWeight: FontWeight.w600)),
                                  )
                                : null,
                          ),
                        ),
                        if (hiddenPlayed > 0)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(AuraSpace.page, 0, AuraSpace.page, AuraSpace.xs),
                              child: Text('$hiddenPlayed earlier', style: AuraType.caption.copyWith(color: a.text2)),
                            ),
                          ),
                        SliverList.builder(
                          itemCount: played.length,
                          itemBuilder: (context, i) {
                            final e = played[i];
                            return AuraSongRow(
                              track: e.track,
                              dimmed: true,
                              onTap: () => h.skipToQueueItem(e.queueIndex),
                              onMore: () => showTrackMenu(context, ref, e.track),
                            );
                          },
                        ),
                      ],
                      SliverToBoxAdapter(child: _NowCard(key: _nowKey, entry: tl.current!)),
                      if (tl.upcomingCount == 0)
                        const SliverToBoxAdapter(
                          child: AuraEmptyState(
                            icon: LI.listPlus,
                            title: 'Nothing up next',
                            message: 'Use "Play next" or "Add to queue" on any song.',
                          ),
                        ),
                      if (tl.playingNext.isNotEmpty) ...[
                        SliverToBoxAdapter(child: AuraSectionHeader('Playing next', subtitle: 'Added by you')),
                        upcoming(tl.playingNext, 'next'),
                      ],
                      if (tl.fromSource.isNotEmpty) ...[
                        SliverToBoxAdapter(child: AuraSectionHeader('From ${source ?? 'your music'}')),
                        upcoming(tl.fromSource, 'src'),
                      ],
                      const SliverToBoxAdapter(child: SizedBox(height: AuraSpace.xxl)),
                    ],
                  ],
                ),
                if (tl.current != null)
                  Positioned(
                    bottom: AuraSpace.md,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: AnimatedSwitcher(
                        duration: AuraMotion.of(context, AuraMotion.normal),
                        child: _nowVisible
                            ? const SizedBox.shrink()
                            : AuraButton.primary(label: 'Now playing', icon: LI.arrowUp, onTap: _jumpToNow),
                      ),
                    ),
                  ),
              ]),
            ),
            _Actions(timeline: tl, onSave: () => _saveAsPlaylist(tl)),
          ]),
        ),
      ),
    );
  }

  void _rowMenu(TimelineEntry e) {
    final h = ref.read(audioHandlerProvider);
    showAuraSheet<void>(
      context,
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [
        const SizedBox(height: AuraSpace.xs),
        SheetAction(icon: LI.play, label: 'Play now', onTap: () {
          Navigator.pop(ctx);
          h.skipToQueueItem(e.queueIndex);
        }),
        SheetAction(icon: LI.listPlus, label: 'Play next', onTap: () {
          Navigator.pop(ctx);
          h.playNextTrack(e.track);
        }),
        SheetAction(icon: LI.more, label: 'More for this song', onTap: () {
          Navigator.pop(ctx);
          showTrackMenu(context, ref, e.track);
        }),
        SheetAction(icon: LI.trash, label: 'Remove from queue', destructive: true, onTap: () {
          Navigator.pop(ctx);
          _remove(e);
        }),
        const SizedBox(height: AuraSpace.xs),
      ]),
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header({required this.timeline});
  final QueueTimeline timeline;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = Aura.of(context);
    final pos = ref.watch(positionProvider).value ?? Duration.zero;
    final left = timeline.remaining - pos;
    final n = timeline.upcomingCount;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AuraSpace.xs, AuraSpace.xs, AuraSpace.page, AuraSpace.xs),
      child: Row(children: [
        AuraIconButton(icon: LI.down, label: 'Close queue', onTap: () => context.pop()),
        const SizedBox(width: AuraSpace.xs),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            EditorialText(lead: 'Up ', accent: 'next', header: true, style: AuraType.display.copyWith(color: a.text)),
            if (timeline.current != null)
              Text(
                '$n song${n == 1 ? '' : 's'} · ${remainingLabel(left.isNegative ? Duration.zero : left)}',
                style: AuraType.caption.copyWith(color: a.text2),
              ),
          ]),
        ),
      ]),
    );
  }
}

/// The playing song: bigger, with a thin progress line.
class _NowCard extends ConsumerWidget {
  const _NowCard({super.key, required this.entry});
  final TimelineEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = Aura.of(context);
    final t = ref.watch(currentTrackProvider) ?? entry.track;
    final progress = ref.watch(progressProvider);
    return Padding(
      padding: const EdgeInsets.fromLTRB(AuraSpace.md, AuraSpace.md, AuraSpace.md, AuraSpace.xs),
      child: Semantics(
        label: 'Now playing: ${t.title} by ${t.artist}',
        child: AuraCard(
          radius: AuraRadius.large,
          padding: const EdgeInsets.all(AuraSpace.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('NOW PLAYING', style: AuraType.caption.copyWith(color: a.accent, fontWeight: FontWeight.w700, letterSpacing: 1.2)),
            const SizedBox(height: AuraSpace.sm),
            Row(children: [
              Artwork(track: t, size: 72, radius: AuraRadius.medium),
              const SizedBox(width: AuraSpace.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AuraType.title.copyWith(color: a.text)),
                  const SizedBox(height: AuraSpace.xxs),
                  Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: AuraType.body.copyWith(color: a.text2)),
                ]),
              ),
            ]),
            const SizedBox(height: AuraSpace.md),
            ClipRRect(
              borderRadius: BorderRadius.circular(AuraRadius.full),
              child: LinearProgressIndicator(value: progress, minHeight: 3, color: a.accent, backgroundColor: a.hairline),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Shuffle, repeat, clear and save: at the bottom, within thumb reach.
class _Actions extends ConsumerWidget {
  const _Actions({required this.timeline, required this.onSave});
  final QueueTimeline timeline;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = Aura.of(context);
    final h = ref.read(audioHandlerProvider);
    final shuffle = ref.watch(shuffleProvider).value ?? false;
    final loop = ref.watch(loopModeProvider).value ?? LoopMode.off;
    final hasUpcoming = timeline.upcomingCount > 0;
    return Container(
      decoration: BoxDecoration(color: a.raised, border: Border(top: BorderSide(color: a.hairline))),
      padding: const EdgeInsets.symmetric(horizontal: AuraSpace.xs, vertical: AuraSpace.xxs),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        AuraIconButton(icon: LI.shuffle, label: shuffle ? 'Shuffle on' : 'Shuffle off', selected: shuffle, onTap: () => h.setShuffle(!shuffle)),
        AuraIconButton(
          icon: loop == LoopMode.one ? LI.repeat1 : LI.repeat,
          label: switch (loop) { LoopMode.off => 'Repeat off', LoopMode.all => 'Repeat all', LoopMode.one => 'Repeat this song' },
          selected: loop != LoopMode.off,
          onTap: h.cycleRepeat,
        ),
        AuraIconButton(
          icon: LI.trash,
          label: 'Clear upcoming',
          onTap: hasUpcoming
              ? () {
                  h.clearUpNext();
                  showAuraToast(context, 'Cleared what was coming next');
                }
              : null,
        ),
        AuraIconButton(icon: LI.listPlus, label: 'Save queue as playlist', onTap: timeline.current == null ? null : onSave),
      ]),
    );
  }
}
