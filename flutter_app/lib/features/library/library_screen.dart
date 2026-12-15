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
import '../../data/repositories/library_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../common/track_tile.dart';
import '../shell/app_shell.dart';

enum LibTab { songs, albums, artists, favourites, recent }

extension on LibTab {
  String get label => switch (this) {
        LibTab.songs => 'Songs',
        LibTab.albums => 'Albums',
        LibTab.artists => 'Artists',
        LibTab.favourites => 'Favourites',
        LibTab.recent => 'Recent',
      };
}

/// Library (7.9).
class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key, this.initialTab});

  /// Tab to open on, e.g. "albums" (from Home's "See all").
  final String? initialTab;
  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  LibTab _tab = LibTab.songs;

  @override
  void initState() {
    super.initState();
    _tab = LibTab.values.asNameMap()[widget.initialTab] ?? LibTab.songs;
  }

  @override
  void didUpdateWidget(LibraryScreen old) {
    super.didUpdateWidget(old);
    final t = LibTab.values.asNameMap()[widget.initialTab];
    if (t != null && widget.initialTab != old.initialTab) _tab = t;
  }
  SortMode _sort = SortMode.name;
  DurationFilter _length = DurationFilter.any;
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _cycleSort() {
    const quick = [SortMode.name, SortMode.artist, SortMode.dateAdded];
    final i = quick.indexOf(_sort);
    setState(() => _sort = quick[(i + 1) % quick.length]);
  }

  void _sortMenu() => showLulamaSheet(
        context,
        builder: (ctx) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: AuraSpace.sm),
            for (final m in SortMode.values)
              SheetAction(
                icon: m == _sort ? LI.check : LI.sort,
                label: m.label,
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() => _sort = m);
                },
              ),
            const SizedBox(height: AuraSpace.xs),
          ],
        ),
      );

  void _lengthMenu() => showLulamaSheet(
        context,
        builder: (ctx) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: AuraSpace.sm),
            for (final f in DurationFilter.values)
              SheetAction(
                icon: f == _length ? LI.check : LI.clock,
                label: f.label,
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() => _length = f);
                },
              ),
            const SizedBox(height: AuraSpace.xs),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final lib = ref.watch(libraryProvider);
    final hasMini = ref.watch(currentTrackProvider.select((t) => t != null));
    final bottom = shellBottomInset(context, hasMini: hasMini);

    List<Track> songs() => filterByDuration(
          switch (_tab) {
            LibTab.favourites => sortTracks(lib.tracks.where((t) => t.liked).toList(), _sort),
            LibTab.recent => (lib.tracks.where((t) => t.lastPlayedMs != null).toList()
              ..sort((a, b) => b.lastPlayedMs!.compareTo(a.lastPlayedMs!))),
            _ => sortTracks(lib.tracks, _sort),
          },
          _length,
        );

    final header = SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.md, AuraSpace.md, 0),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const DuoTitle('Your', 'library', size: 42, oneLine: true),
                      const SizedBox(height: AuraSpace.xxs),
                      Text(
                        '${fmtCount(lib.tracks.length)} songs · ${fmtCount(lib.albums.length)} albums · ${fmtCount(lib.artists.length)} artists',
                        style: T.body(16, color: Aura.of(context).text2),
                      ),
                    ],
                  ),
                ),
                GlassButton(icon: LI.search, label: 'Search', size: 40, onTap: () => context.go('/search')),
              ],
            ),
          ),
          SizedBox(
            height: 58,
            child: ListView(
              scrollDirection: Axis.horizontal,
              // 58 = 8 + a 48 dp touch row + 2 (the pills themselves are 38).
              padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.xs, AuraSpace.lg, 2),
              children: [
                for (final t in LibTab.values)
                  Padding(
                    padding: const EdgeInsets.only(right: AuraSpace.sm),
                    child: GlassPill(label: t.label, selected: t == _tab, height: 38, fontSize: 14, onTap: () => setState(() => _tab = t)),
                  ),
                GlassPill(label: 'Folders', icon: LI.folder, height: 38, fontSize: 14, onTap: () => context.push('/folders')),
              ],
            ),
          ),
        ],
      ),
    );

    Widget body;
    if (lib.loaded && lib.isEmpty) {
      body = SliverToBoxAdapter(
        child: EmptyState(
          title: 'No music found',
          message: 'Scan your phone again, or import audio files into LULAMA.',
          primaryLabel: lib.scanning ? 'Scanning…' : 'Scan again',
          onPrimary: lib.scanning
              ? null
              : () async {
                  final n = await ref.read(libraryProvider.notifier).scan();
                  if (n == null && await LibraryNotifier.requestPermission() == ScanPermission.granted) {
                    await ref.read(libraryProvider.notifier).scan();
                  }
                },
          secondaryLabel: 'Import files',
          onSecondary: () => ref.read(libraryProvider.notifier).importFiles(),
        ),
      );
    } else if (_tab == LibTab.albums) {
      // Favourite albums come first, marked with a heart.
      final likedIds = ref.watch(likedAlbumsProvider);
      final albums = [
        ...lib.albums.where((a) => likedIds.contains(a.id)),
        ...lib.albums.where((a) => !likedIds.contains(a.id)),
      ];
      body = SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
        sliver: SliverGrid(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 18,
            crossAxisSpacing: 16,
            childAspectRatio: 0.78,
          ),
          delegate: SliverChildBuilderDelegate(
            childCount: albums.length,
            (context, i) {
              final a = albums[i];
              final fav = likedIds.contains(a.id);
              return Pressable(
                onTap: () => context.push('/album/${a.id}'),
                semanticLabel: 'Album ${a.title} by ${a.artist}${fav ? ', favourite' : ''}',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AspectRatio(
                      aspectRatio: 1,
                      child: Stack(fit: StackFit.expand, children: [
                        Artwork(track: a.cover, radius: 22, cacheSize: 400),
                        if (fav)
                          const Positioned(
                            right: 10,
                            top: 10,
                            child: DecoratedBox(
                              decoration: BoxDecoration(shape: BoxShape.circle, color: Color(0x99000000)),
                              child: Padding(padding: EdgeInsets.all(AuraSpace.xs), child: Icon(Icons.favorite_rounded, size: 16, color: Colors.white)),
                            ),
                          ),
                      ]),
                    ),
                    const SizedBox(height: AuraSpace.xs),
                    Text(a.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(16, weight: FontWeight.w600)),
                    Text(a.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(14, color: Aura.of(context).text2)),
                  ],
                ),
              );
            },
          ),
        ),
      );
    } else if (_tab == LibTab.artists) {
      body = SliverFixedExtentList(
        itemExtent: 76,
        delegate: SliverChildBuilderDelegate(
          childCount: lib.artists.length,
          (context, i) {
            final a = lib.artists[i];
            return InkWell(
              onTap: () => context.push('/artist/${Uri.encodeComponent(a.name)}'),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
                child: Row(
                  children: [
                    Artwork(track: a.cover, size: 54, circle: true),
                    const SizedBox(width: AuraSpace.md),
                    Expanded(child: Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(17))),
                    Text('${a.tracks.length} song${a.tracks.length == 1 ? '' : 's'}', style: T.body(14, color: Aura.of(context).text2)),
                  ],
                ),
              ),
            );
          },
        ),
      );
    } else {
      final list = songs();
      body = list.isEmpty
          ? SliverToBoxAdapter(
              child: EmptyState(
                title: _length != DurationFilter.any
                    ? 'No songs ${_length.label.toLowerCase()}'
                    : _tab == LibTab.favourites
                        ? 'No favourites yet'
                        : 'Nothing played yet',
                message: _length != DurationFilter.any
                    ? 'Try another length, or tap Length to show all songs.'
                    : _tab == LibTab.favourites
                        ? 'Tap the heart on any song to keep it here.'
                        : 'Songs you play show up here.',
              ),
            )
          : SliverFixedExtentList(
              itemExtent: trackRowExtent,
              delegate: SliverChildBuilderDelegate(
                childCount: list.length,
                (context, i) => TrackTile(track: list[i], onTap: () => ref.read(playerProvider).playList(list, index: i, from: 'your library')),
              ),
            );
    }

    final showSort = _tab == LibTab.songs || _tab == LibTab.favourites;
    final showLength = showSort || _tab == LibTab.recent;
    final songList = songs();
    return AtmosphereBackground(
      light: Alignment.topRight,
      useArtwork: false,
      fadeStop: 0.35,
      child: Stack(
        children: [
          CustomScrollView(
            controller: _scroll,
            slivers: [
              SliverToBoxAdapter(child: header),
              if (showLength && !lib.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.xs, AuraSpace.lg, AuraSpace.sm),
                    child: Row(
                      children: [
                        Expanded(child: Text('${fmtCount(songList.length)} songs', style: T.body(14, color: Aura.of(context).text2))),
                        Pressable(
                          onTap: _lengthMenu,
                          onLongPress: () => setState(() => _length = DurationFilter.any),
                          semanticLabel: 'Filter by length: ${_length.label}. Long-press to clear',
                          child: Glass(
                            radius: 999,
                            blur: false,
                            fill: _length == DurationFilter.any ? LulamaTokens.glassFill : const Color(0x33FFFFFF),
                            padding: const EdgeInsets.symmetric(horizontal: AuraSpace.md, vertical: AuraSpace.xs),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              const Icon(LI.clock, size: 18, color: Colors.white),
                              const SizedBox(width: AuraSpace.xs),
                              Text(_length == DurationFilter.any ? 'Length' : _length.label, style: T.body(14)),
                            ]),
                          ),
                        ),
                        if (showSort) const SizedBox(width: AuraSpace.xs),
                        if (showSort) Pressable(
                          onTap: _cycleSort,
                          onLongPress: _sortMenu,
                          semanticLabel: 'Sort by ${_sort.label}. Long-press for more',
                          child: Glass(
                            radius: 999,
                            blur: false,
                            padding: const EdgeInsets.symmetric(horizontal: AuraSpace.md, vertical: AuraSpace.xs),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              const Icon(LI.sort, size: 18, color: Colors.white),
                              const SizedBox(width: AuraSpace.xs),
                              Text(_sort.label, style: T.body(14)),
                            ]),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              body,
              SliverToBoxAdapter(child: SizedBox(height: bottom)),
            ],
          ),
          if (_tab == LibTab.songs && _sort == SortMode.name && songList.length > 30)
            Positioned(
              right: 2,
              top: 220,
              bottom: bottom,
              child: _AzScroller(tracks: songList, controller: _scroll, topOffset: 250),
            ),
        ],
      ),
    );
  }
}

/// A–Z fast scroller for the name-sorted song list (fixed row extent).
class _AzScroller extends StatelessWidget {
  const _AzScroller({required this.tracks, required this.controller, required this.topOffset});
  final List<Track> tracks;
  final ScrollController controller;
  final double topOffset;

  static const _letters = '#ABCDEFGHIJKLMNOPQRSTUVWXYZ';

  void _jump(double dy, double h) {
    final i = (dy / h * _letters.length).floor().clamp(0, _letters.length - 1);
    final letter = _letters[i];
    var idx = tracks.indexWhere((t) {
      final c = t.title.isEmpty ? '#' : t.title[0].toUpperCase();
      return letter == '#' ? !RegExp('[A-Z]').hasMatch(c) : c.compareTo(letter) >= 0;
    });
    if (idx < 0) idx = tracks.length - 1;
    controller.jumpTo((topOffset + idx * trackRowExtent).clamp(0, controller.position.maxScrollExtent));
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onVerticalDragUpdate: (d) => _jump(d.localPosition.dy, c.maxHeight),
          onTapDown: (d) => _jump(d.localPosition.dy, c.maxHeight),
          child: SizedBox(
            width: 22,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (final l in _letters.split(''))
                  Text(l, style: T.body(10, weight: FontWeight.w600, color: Aura.of(context).text2)),
              ],
            ),
          ),
        ),
      );
}
