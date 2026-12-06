import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/aura.dart';
import '../../audio/player_controller.dart';
import '../../core/theme/icons.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/duration_format.dart';
import '../../core/widgets/artwork.dart';
import '../../core/widgets/atmosphere_background.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/editorial.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/pressable.dart';
import '../../data/models/track.dart';
import '../../core/logic/rediscover.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../common/track_tile.dart';
import '../shell/app_shell.dart';
import '../../core/widgets/editorial_card.dart';

/// Smart lists are plain rules over local stats (no AI).
enum SmartList { never, most, liked }

List<Track> smartTracks(LibraryState lib, SmartList s) => switch (s) {
      SmartList.never => lib.tracks.where((t) => t.playCount == 0).toList(),
      SmartList.most => (lib.tracks.where((t) => t.playCount > 0).toList()..sort((a, b) => b.playCount.compareTo(a.playCount)))
          .take(50)
          .toList(),
      SmartList.liked => lib.tracks.where((t) => t.liked).toList(),
    };

/// "Smart Mix": one tap builds a new 50-song queue from favourites,
/// favourite artists, never-played and rediscovered songs, and plays it.
class _SmartMixCard extends ConsumerStatefulWidget {
  const _SmartMixCard({required this.enabled});
  final bool enabled;

  @override
  ConsumerState<_SmartMixCard> createState() => _SmartMixCardState();
}

class _SmartMixCardState extends ConsumerState<_SmartMixCard> {
  bool _busy = false;

  Future<void> _play() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final n = await ref.read(playerProvider).playSmartMix();
      if (!mounted) return;
      showToast(context, n == 0 ? 'Add music first' : 'Smart Mix · $n songs');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lib = ref.watch(libraryProvider);
    if (!widget.enabled || lib.tracks.isEmpty) return const SizedBox.shrink();
    // Cover art: your most played song (falls back to the first song).
    final art = lib.tracks.reduce((a, b) => b.playCount > a.playCount ? b : a);
    return EditorialCard(
      tag: 'Smart Mix',
      title: _busy ? 'Mixing…' : 'Made from your listening',
      art: art,
      highlight: 'Favourites · your artists · new finds',
      meta: 'A new 50-song mix every time',
      figure: '50',
      primaryLabel: 'Play',
      onPrimary: _play,
      secondaryLabel: 'Discover',
      onSecondary: () => context.push('/discover'),
      onTap: _play,
      semanticLabel: 'Smart Mix. Plays a new mix of your favourites, favourite artists and songs to discover',
    );
  }
}

class PlaylistsScreen extends ConsumerWidget {
  const PlaylistsScreen({super.key});

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final name = await promptText(context, title: 'New playlist', hint: 'Name', action: 'Create', maxLength: 40);
    if (name == null || name.trim().isEmpty) return;
    final id = await ref.read(playlistsProvider.notifier).create(name);
    if (context.mounted) context.push('/playlist/$id');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lib = ref.watch(libraryProvider);
    final pls = ref.watch(playlistsProvider);
    final skin = ref.watch(skinProvider);
    final hasMini = ref.watch(currentTrackProvider.select((t) => t != null));

    Widget smart(SmartList s, IconData icon, String label) {
      final n = smartTracks(lib, s).length;
      final lime = s == SmartList.liked;
      final fg = lime ? skin.onAccent : Colors.white;
      return Expanded(
        child: Pressable(
          onTap: () => context.push('/collection/${s.name}'),
          semanticLabel: '$label, $n songs',
          child: Container(
            height: 150,
            padding: const EdgeInsets.all(AuraSpace.md),
            decoration: BoxDecoration(
              color: lime ? skin.accent : Colors.white.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(AuraRadius.large),
              border: lime ? null : Border.all(color: LulamaTokens.glassStroke),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, color: fg, size: 26, fill: lime ? 1 : 0),
              const Spacer(),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(18, weight: FontWeight.w600, color: fg)),
              Text('${fmtCount(n)} songs', style: T.body(15, color: fg.withValues(alpha: 0.75))),
            ]),
          ),
        ),
      );
    }

    return AtmosphereBackground(
      light: const Alignment(0, -1.3),
      useArtwork: false,
      fadeStop: 0.35,
      child: CustomScrollView(slivers: [
        SliverSafeArea(
          bottom: false,
          sliver: SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.md, AuraSpace.md, 0),
              child: Row(children: [
                Expanded(child: const DuoTitle('Your', 'playlists', size: 42, oneLine: true)),
                LimePill(label: 'New', icon: LI.plus, height: 40, fontSize: 16, onTap: () => _create(context, ref)),
              ]),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.xl, AuraSpace.lg, 0),
            child: _SmartMixCard(enabled: lib.tracks.isNotEmpty),
          ),
        ),
        const SliverToBoxAdapter(child: SectionLabel('Smart lists · built from your listening', padding: EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.xl, AuraSpace.lg, AuraSpace.sm))),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
            child: Row(children: [
              smart(SmartList.never, LI.clock, 'Never played'),
              const SizedBox(width: AuraSpace.sm),
              smart(SmartList.most, LI.chart, 'Most played'),
              const SizedBox(width: AuraSpace.sm),
              smart(SmartList.liked, Icons.favorite_rounded, 'Liked'),
            ]),
          ),
        ),
        SliverToBoxAdapter(child: SectionLabel('Your playlists · ${pls.length}')),
        if (pls.isEmpty)
          SliverToBoxAdapter(
            child: EmptyState(
              icon: LI.playlists,
              title: 'No playlists yet',
              message: 'Make one here, or use "Add to playlist" on any song.',
              primaryLabel: 'New playlist',
              onPrimary: () => _create(context, ref),
            ),
          )
        else
          SliverReorderableList(
            itemCount: pls.length,
            onReorderItem: (a, b) => ref.read(playlistsProvider.notifier).reorder(a, b),
            itemBuilder: (context, i) {
              final p = pls[i];
              final tracks = lib.resolve(p.trackIds);
              final ms = tracks.fold<int>(0, (a, t) => a + t.durationMs);
              return ReorderableDelayedDragStartListener(
                key: ValueKey(p.id),
                index: i,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => context.push('/playlist/${p.id}'),
                    child: Container(
                      height: 104,
                      margin: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
                      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Aura.of(context).hairline))),
                      child: Row(children: [
                        Mosaic(tracks: tracks, size: 80),
                        const SizedBox(width: AuraSpace.md),
                        Expanded(
                          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(20, weight: FontWeight.w600)),
                            Text('${tracks.length} songs · ${(ms / 60000).round()} min', style: T.body(15, color: Aura.of(context).text2)),
                          ]),
                        ),
                        GlassButton(
                          icon: LI.play,
                          label: 'Play ${p.name}',
                          size: 58,
                          blur: false,
                          onTap: tracks.isEmpty ? null : () => ref.read(playerProvider).playList(tracks, from: p.name),
                        ),
                        IconButton(
                          tooltip: 'Delete ${p.name}',
                          onPressed: () => _confirmDelete(context, ref, p),
                          icon: Icon(LI.trash, color: Aura.of(context).text2),
                        ),
                      ]),
                    ),
                  ),
                ),
              );
            },
          ),
        SliverToBoxAdapter(child: SizedBox(height: shellBottomInset(context, hasMini: hasMini))),
      ]),
    );
  }

  void _confirmDelete(BuildContext context, WidgetRef ref, Playlist p) => showLulamaSheet(
        context,
        builder: (ctx) => Padding(
          padding: const EdgeInsets.all(AuraSpace.lg),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('Delete "${p.name}"?', style: T.display(22)),
            const SizedBox(height: AuraSpace.xs),
            Text('The songs stay on your phone.', style: T.body(14, color: Aura.of(context).text2)),
            const SizedBox(height: AuraSpace.md),
            Row(children: [
              Expanded(child: GlassPill(label: 'Cancel', expand: true, height: 52, onTap: () => Navigator.pop(ctx))),
              const SizedBox(width: AuraSpace.sm),
              Expanded(
                child: LimePill(
                  label: 'Delete',
                  expand: true,
                  onTap: () {
                    ref.read(playlistsProvider.notifier).delete(p.id);
                    Navigator.pop(ctx);
                  },
                ),
              ),
            ]),
          ]),
        ),
      );
}

/// 2×2 artwork mosaic.
class Mosaic extends StatelessWidget {
  const Mosaic({super.key, required this.tracks, required this.size});
  final List<Track> tracks;
  final double size;

  @override
  Widget build(BuildContext context) {
    final seen = <int>{};
    final covers = tracks.where((t) => seen.add(t.albumId)).take(4).toList();
    if (covers.length < 4) return Artwork(track: covers.isEmpty ? null : covers.first, size: size, radius: 20);
    final h = size / 2;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AuraRadius.medium),
      child: SizedBox.square(
        dimension: size,
        child: Wrap(children: [for (final c in covers) Artwork(track: c, size: h, radius: 0)]),
      ),
    );
  }
}

/// A user playlist: play, rename, like, reorder, remove songs.
class PlaylistDetailScreen extends ConsumerWidget {
  const PlaylistDetailScreen({super.key, required this.id});
  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pls = ref.watch(playlistsProvider);
    final p = pls.where((x) => x.id == id).firstOrNull;
    final lib = ref.watch(libraryProvider);
    final tone = ref.watch(skinProvider.select((s) => s.tone));
    if (p == null) {
      return Scaffold(backgroundColor: tone, body: const SafeArea(child: Column(children: [ScreenHeader(title: 'Playlist')])));
    }
    final tracks = lib.resolve(p.trackIds);
    final notifier = ref.read(playlistsProvider.notifier);
    final player = ref.read(playerProvider);
    return Scaffold(
      backgroundColor: tone,
      body: AtmosphereBackground(
        track: tracks.firstOrNull,
        fadeStop: 0.45,
        child: SafeArea(
          bottom: false,
          child: Column(children: [
            ScreenHeader(
              title: 'Playlist',
              trailing: GlassButton(
                icon: LI.more,
                label: 'Playlist options',
                onTap: () => showLulamaSheet(
                  context,
                  builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [
                    const SizedBox(height: AuraSpace.sm),
                    SheetAction(icon: LI.edit, label: 'Rename', onTap: () async {
                      Navigator.pop(ctx);
                      final name = await promptText(context, title: 'Rename playlist', initial: p.name, maxLength: 40);
                      if (name != null) notifier.rename(p.id, name);
                    }),
                    SheetAction(icon: LI.heart, label: p.liked ? 'Unlike playlist' : 'Like playlist', onTap: () {
                      Navigator.pop(ctx);
                      notifier.toggleLike(p.id);
                    }),
                    SheetAction(icon: LI.trash, label: 'Delete playlist', destructive: true, onTap: () {
                      Navigator.pop(ctx);
                      notifier.delete(p.id);
                      context.pop();
                    }),
                    const SizedBox(height: AuraSpace.xs),
                  ]),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.lg, AuraSpace.lg, AuraSpace.md),
              child: Row(children: [
                Mosaic(tracks: tracks, size: 110),
                const SizedBox(width: AuraSpace.md),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.display(32, weight: FontWeight.w700)),
                    const SizedBox(height: AuraSpace.xxs),
                    Text('${tracks.length} songs · ${fmtTotalMinutes(tracks.fold(0, (a, t) => a + t.durationMs))}',
                        style: T.body(15, color: Aura.of(context).text2)),
                    if (p.liked) Text('Liked playlist', style: T.body(13, color: ref.watch(skinProvider).accent)),
                  ]),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
              child: Row(children: [
                LimePill(label: 'Listen', icon: LI.play, onTap: tracks.isEmpty ? null : () => player.playList(tracks, from: p.name)),
                const SizedBox(width: AuraSpace.sm),
                GlassPill(label: 'Shuffle', icon: LI.shuffle, height: 52, onTap: tracks.isEmpty ? null : () => player.playList(tracks, shuffle: true, from: p.name)),
              ]),
            ),
            const SizedBox(height: AuraSpace.sm),
            Expanded(
              child: tracks.isEmpty
                  ? const EmptyState(title: 'Empty playlist', message: 'Add songs with "Add to playlist" from any song menu.')
                  : ReorderableListView.builder(
                      padding: EdgeInsets.only(bottom: 40 + MediaQuery.paddingOf(context).bottom),
                      itemCount: tracks.length,
                      onReorderItem: (a, b) {
                        final ids = [...p.trackIds];
                        final item = ids.removeAt(a);
                        ids.insert(b, item);
                        notifier.setTracks(p.id, ids);
                      },
                      itemBuilder: (_, i) => Dismissible(
                        key: ValueKey('pl-${tracks[i].id}-$i'),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          color: Aura.of(context).danger.withValues(alpha: 0.25),
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: AuraSpace.xl),
                          child: Icon(LI.trash, color: Aura.of(context).danger),
                        ),
                        onDismissed: (_) => notifier.setTracks(p.id, [...p.trackIds]..removeAt(i)),
                        child: TrackTile(track: tracks[i], onTap: () => player.playList(tracks, index: i, from: p.name)),
                      ),
                    ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Smart lists, genres, Hi-Res.
class CollectionScreen extends ConsumerWidget {
  const CollectionScreen({super.key, required this.kind, this.name});
  final String kind;
  final String? name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lib = ref.watch(libraryProvider);
    final (String title, List<Track> tracks) = switch (kind) {
      'never' => ('Never played', smartTracks(lib, SmartList.never)),
      'most' => ('Most played', smartTracks(lib, SmartList.most)),
      'liked' => ('Liked', smartTracks(lib, SmartList.liked)),
      'hires' => ('Hi-Res', lib.tracks.where((t) => t.isLossless).toList()),
      'genre' => (name ?? 'Genre', lib.tracks.where((t) => t.genre?.trim().toLowerCase() == name?.trim().toLowerCase()).toList()),
      'forgotten' => ('Forgotten gems', forgottenGems(lib.tracks)),
      'recent' => (
          'Recently played',
          lib.tracks.where((t) => t.lastPlayedMs != null).toList()..sort((a, b) => b.lastPlayedMs!.compareTo(a.lastPlayedMs!))
        ),
      'added' => ('Recently added', lib.tracks.toList()..sort((a, b) => b.dateAddedSec.compareTo(a.dateAddedSec))),
      'hidden' => ('Hidden favourites', hiddenFavourites(lib.tracks)),
      'deepcuts' => ('Deep cuts', deepCuts(lib.tracks)),
      'decade' => ('The ${name ?? ''}', byDecade(lib.tracks)[name] ?? const <Track>[]),
      _ => ('Songs', lib.tracks),
    };
    final player = ref.read(playerProvider);
    return Scaffold(
      backgroundColor: ref.watch(skinProvider.select((s) => s.tone)),
      body: AtmosphereBackground(
        useArtwork: false,
        fadeStop: 0.4,
        child: SafeArea(
          bottom: false,
          child: CustomScrollView(slivers: [
            SliverToBoxAdapter(child: ScreenHeader(title: title)),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.md, AuraSpace.lg, AuraSpace.md),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: T.display(46, weight: FontWeight.w700)),
                  Text('${fmtCount(tracks.length)} songs', style: T.body(16, color: Aura.of(context).text2)),
                  const SizedBox(height: AuraSpace.md),
                  Row(children: [
                    LimePill(label: 'Listen', icon: LI.play, onTap: tracks.isEmpty ? null : () => player.playList(tracks, from: title)),
                    const SizedBox(width: AuraSpace.sm),
                    GlassPill(label: 'Shuffle', icon: LI.shuffle, height: 52, onTap: tracks.isEmpty ? null : () => player.playList(tracks, shuffle: true, from: title)),
                  ]),
                ]),
              ),
            ),
            if (tracks.isEmpty)
              const SliverToBoxAdapter(child: EmptyState(title: 'Nothing here yet', message: 'This list fills itself as you listen.'))
            else
              SliverFixedExtentList(
                itemExtent: trackRowExtent,
                delegate: SliverChildBuilderDelegate(
                  childCount: tracks.length,
                  (_, i) => TrackTile(
                    track: tracks[i],
                    trailing: kind == 'most'
                        ? Text('${tracks[i].playCount} plays', style: T.body(14, color: Aura.of(context).text2))
                        : kind == 'hires'
                            ? Glass(
                                radius: 999,
                                blur: false,
                                padding: const EdgeInsets.symmetric(horizontal: AuraSpace.sm, vertical: AuraSpace.xxs),
                                child: Text(tracks[i].format, style: T.body(12, weight: FontWeight.w600)),
                              )
                            : null,
                    onTap: () => player.playList(tracks, index: i, from: title),
                  ),
                ),
              ),
            SliverToBoxAdapter(child: SizedBox(height: 40 + MediaQuery.paddingOf(context).bottom)),
          ]),
        ),
      ),
    );
  }
}
