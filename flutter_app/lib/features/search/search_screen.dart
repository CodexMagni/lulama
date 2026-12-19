import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/search/lyrics_search.dart';
import '../../core/theme/aura.dart';
import 'lyrics_search_controller.dart';
import '../../audio/player_controller.dart';
import '../../core/theme/icons.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/duration_format.dart';
import '../../core/search/search_engine.dart';
import '../../core/widgets/artwork.dart';
import '../../core/widgets/atmosphere_background.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/editorial.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/pressable.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../common/track_tile.dart';
import '../shell/app_shell.dart';

/// The search index, rebuilt only when the library or playlists change,
/// never on a keystroke.
final searchIndexProvider = Provider<SearchIndex>((ref) {
  final lib = ref.watch(libraryProvider);
  final playlists = ref.watch(playlistsProvider);
  return SearchIndex.build(tracks: lib.tracks, artists: lib.artists, albums: lib.albums, playlists: playlists);
});

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});
  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

/// Result type chips under the search bar.
enum SearchFilter {
  all('All', null),
  songs('Songs', 'songs'),
  artists('Artists', 'artists'),
  albums('Albums', 'albums'),
  playlists('Playlists', 'playlists'),
  genres('Genres', 'genres');

  const SearchFilter(this.label, this.section);
  final String label;

  /// The results section this chip shows (null = everything).
  final String? section;
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  SearchFilter _filter = SearchFilter.all;
  final _c = TextEditingController();
  Timer? _debounce;
  String _query = '';

  // Last search, so rebuilds (playback, likes) don't search again.
  SearchIndex? _lastIndex;
  String? _lastQuery;
  SearchResults _last = SearchResults.empty;

  SearchFilter? _lastFilter;

  SearchResults _search(SearchIndex index, String query) {
    if (!identical(index, _lastIndex) || query != _lastQuery || _filter != _lastFilter) {
      _lastIndex = index;
      _lastQuery = query;
      _lastFilter = _filter;
      // A single type shows more of that type.
      final one = _filter != SearchFilter.all;
      _last = index.search(query, songs: one ? 200 : 60, others: one ? 60 : 12);
    }
    return _last;
  }

  /// All / Songs / Artists … chips; types with no results are hidden.
  Widget _filters(SearchResults r) {
    final counts = {
      'songs': r.songs.length,
      'artists': r.artists.length,
      'albums': r.albums.length,
      'playlists': r.playlists.length,
      'genres': r.genres.length,
    };
    final shown = [
      for (final f in SearchFilter.values)
        if (f.section == null || (counts[f.section] ?? 0) > 0 || f == _filter) f,
    ];
    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.xs, AuraSpace.lg, AuraSpace.xs),
        children: [
          for (final f in shown)
            Padding(
              padding: const EdgeInsets.only(right: AuraSpace.xs),
              child: GlassPill(
                label: f.label,
                height: 38,
                fontSize: 14,
                selected: f == _filter,
                onTap: () => setState(() => _filter = f),
              ),
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _c.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 150), () => setState(() => _query = v));
  }

  void _remember(String q) {
    final t = q.trim();
    if (t.isEmpty) return;
    ref.read(settingsProvider.notifier).update((s) => s.copyWith(
          recentSearches: [t, ...s.recentSearches.where((x) => x.toLowerCase() != t.toLowerCase())].take(8).toList(),
        ));
  }

  void _setQuery(String q) {
    _c.text = q;
    _c.selection = TextSelection.collapsed(offset: q.length);
    setState(() => _query = q);
  }

  @override
  Widget build(BuildContext context) {
    final lib = ref.watch(libraryProvider);
    final settings = ref.watch(settingsProvider);
    final hasMini = ref.watch(currentTrackProvider.select((t) => t != null));
    final results = _search(ref.watch(searchIndexProvider), _query);
    // Lines inside saved lyrics (only with Songs or All shown).
    final hits = _query.trim().isEmpty || (_filter != SearchFilter.all && _filter != SearchFilter.songs)
        ? const <LyricHit>[]
        : searchLyrics(_query, ref.watch(lyricsIndexProvider).value ?? const {}, lib.byId, limit: 8);

    return AtmosphereBackground(
      light: Alignment.topRight,
      useArtwork: false,
      fadeStop: 0.35,
      child: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverSafeArea(
            bottom: false,
            sliver: SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AuraSpace.md, AuraSpace.sm, AuraSpace.lg, 0),
                child: Row(children: [
                  GlassButton(icon: LI.back, label: 'Back to home', size: 44, onTap: () => context.go('/')),
                  const SizedBox(width: AuraSpace.md),
                  const Flexible(child: TabTitle('Search')),
                ]),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.lg, AuraSpace.lg, AuraSpace.xs),
              child: GlassField(
                controller: _c,
                hint: 'Songs, artists, albums, playlists',
                onChanged: _onChanged,
                onSubmitted: _remember,
                textInputAction: TextInputAction.search,
                prefix: Padding(padding: const EdgeInsets.only(left: AuraSpace.md, right: AuraSpace.sm), child: Icon(LI.search, color: Aura.of(context).text2)),
                suffix: Pressable(
                  onTap: () => context.push('/voice'),
                  semanticLabel: 'Voice control',
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(color: Aura.of(context).primary, shape: BoxShape.circle),
                    child: Icon(LI.mic, color: Aura.of(context).onPrimary, size: 22),
                  ),
                ),
              ),
            ),
          ),
          if (_query.trim().isEmpty)
            ..._browse(lib, settings)
          else ...[
            if (!results.isEmpty || _filter != SearchFilter.all) SliverToBoxAdapter(child: _filters(results)),
            ..._results(results, hits),
          ],
          SliverToBoxAdapter(child: SizedBox(height: shellBottomInset(context, hasMini: hasMini))),
        ],
      ),
    );
  }

  List<Widget> _browse(LibraryState lib, AppSettings settings) {
    final genres = <String, int>{};
    for (final t in lib.tracks) {
      final g = t.genre;
      if (g != null && g.isNotEmpty) genres[g] = (genres[g] ?? 0) + 1;
    }
    final top = genres.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final lossless = lib.tracks.where((t) => t.isLossless).length;
    // Tile colours come from the skin's two lights (and mixes of them), so the
    // grid matches whichever look is chosen instead of fixed colours.
    final skin = ref.watch(skinProvider);
    final tones = [
      skin.glow2,
      skin.glow,
      Color.lerp(skin.glow, skin.glow2, 0.5)!,
      Color.lerp(skin.glow2, skin.tone, 0.25)!,
      Color.lerp(skin.glow, skin.tone, 0.2)!,
    ];
    final liked = lib.tracks.where((t) => t.liked).length;
    final tiles = <Widget>[
      _BrowseTile(
        label: 'Liked songs',
        caption: liked == 0 ? 'Tap ♥ on a song' : '${fmtCount(liked)} songs',
        color: tones[0],
        onTap: () => context.push('/collection/liked'),
      ),
      _BrowseTile(label: 'Recently added', caption: 'Newest first', color: tones[1], onTap: () => context.push('/collection/added')),
      for (var i = 0; i < top.length && i < 4; i++)
        _BrowseTile(
          label: top[i].key,
          caption: '${fmtCount(top[i].value)} songs',
          color: tones[(i + 2) % tones.length],
          onTap: () => context.push('/collection/genre?name=${Uri.encodeComponent(top[i].key)}'),
        ),
      _BrowseTile(label: 'Albums', caption: '${fmtCount(lib.albums.length)} albums', color: tones[3], onTap: () => context.go('/library?tab=albums')),
      _BrowseTile(label: 'Artists', caption: '${fmtCount(lib.artists.length)} artists', color: tones[4], onTap: () => context.go('/library?tab=artists')),
      if (lossless > 0)
        _BrowseTile(label: 'Hi-Res', caption: 'FLAC · WAV · lossless', color: skin.surface, onTap: () => context.push('/collection/hires')),
    ];
    return [
      if (settings.recentSearches.isNotEmpty) ...[
        SliverToBoxAdapter(
          child: SectionLabel('Recent searches',
              trailing: Pressable(
                onTap: () => ref.read(settingsProvider.notifier).update((s) => s.copyWith(recentSearches: const [])),
                semanticLabel: 'Clear recent searches',
                child: Text('Clear', style: T.body(13, color: Aura.of(context).text2)),
              )),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
            child: Wrap(spacing: 10, runSpacing: 10, children: [
              for (final r in settings.recentSearches) GlassPill(label: r, height: 40, onTap: () => _setQuery(r)),
            ]),
          ),
        ),
      ],
      const SliverToBoxAdapter(child: SectionLabel('Browse your library')),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
        sliver: SliverGrid.count(
          crossAxisCount: 2,
          mainAxisSpacing: 16,
          crossAxisSpacing: 16,
          childAspectRatio: 1.4,
          children: tiles,
        ),
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.md, AuraSpace.lg, 0),
          child: Text(top.isEmpty ? 'Genres appear here when your songs have genre tags.' : "Genres come from your songs' own tags.",
              style: T.body(14, color: Aura.of(context).text2)),
        ),
      ),
    ];
  }

  List<Widget> _results(SearchResults r, List<LyricHit> hits) {
    final hints = _hints(r);
    final lyricSection = [
      if (hits.isNotEmpty) ...[
        const SliverToBoxAdapter(child: SectionLabel('In lyrics')),
        SliverList.builder(
          itemCount: hits.length,
          itemBuilder: (_, i) => TrackTile(
            track: hits[i].track,
            subtitle: '“${hits[i].line}”',
            trailing: const SizedBox(),
            onTap: () {
              _remember(_query);
              ref.read(playerProvider).playList([for (final h in hits) h.track], index: i, from: 'your search');
            },
          ),
        ),
      ],
    ];
    if (r.isEmpty && hits.isNotEmpty) return [...hints, ...lyricSection];
    if (r.isEmpty) {
      return [
        ...hints,
        SliverToBoxAdapter(
          child: EmptyState(
            icon: LI.search,
            title: 'No matches',
            message: 'Nothing in your library is close to "$_query". Try fewer words, or part of a name.',
          ),
        ),
      ];
    }
    final player = ref.read(playerProvider);
    void open(String route) {
      _remember(_query);
      context.push(route);
    }

    Widget row({required Widget leading, required String title, required String subtitle, required VoidCallback onTap}) => ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
          leading: leading,
          title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(17)),
          subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(13, color: Aura.of(context).text2)),
          onTap: onTap,
        );

    Widget badge(IconData icon) => Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(color: ref.read(skinProvider).surface, borderRadius: BorderRadius.circular(AuraRadius.medium)),
          child: Icon(icon, color: ref.read(skinProvider).accent, size: 22),
        );

    final sections = <String, List<Widget>>{
      'artists': [
        const SliverToBoxAdapter(child: SectionLabel('Artists')),
        SliverList.builder(
          itemCount: r.artists.length,
          itemBuilder: (_, i) {
            final a = r.artists[i];
            return row(
              leading: Artwork(track: a.cover, size: 48, circle: true),
              title: a.name,
              subtitle: 'Artist · ${a.tracks.length} songs',
              onTap: () => open('/artist/${Uri.encodeComponent(a.name)}'),
            );
          },
        ),
      ],
      'albums': [
        const SliverToBoxAdapter(child: SectionLabel('Albums')),
        SliverList.builder(
          itemCount: r.albums.length,
          itemBuilder: (_, i) {
            final a = r.albums[i];
            return row(
              leading: Artwork(track: a.cover, size: 48, radius: 12),
              title: a.title,
              subtitle: 'Album · ${a.artist}',
              onTap: () => open('/album/${a.id}'),
            );
          },
        ),
      ],
      'playlists': [
        const SliverToBoxAdapter(child: SectionLabel('Playlists')),
        SliverList.builder(
          itemCount: r.playlists.length,
          itemBuilder: (_, i) {
            final p = r.playlists[i];
            return row(
              leading: badge(LI.playlists),
              title: p.name,
              subtitle: 'Playlist · ${p.trackIds.length} songs',
              onTap: () => open('/playlist/${p.id}'),
            );
          },
        ),
      ],
      'genres': [
        const SliverToBoxAdapter(child: SectionLabel('Genres')),
        SliverList.builder(
          itemCount: r.genres.length,
          itemBuilder: (_, i) {
            final g = r.genres[i];
            return row(
              leading: badge(LI.music),
              title: g.name,
              subtitle: 'Genre · ${g.count} songs',
              onTap: () => open('/collection/genre?name=${Uri.encodeComponent(g.name)}'),
            );
          },
        ),
      ],
      'songs': [
        const SliverToBoxAdapter(child: SectionLabel('Songs')),
        SliverFixedExtentList(
          itemExtent: trackRowExtent,
          delegate: SliverChildBuilderDelegate(
            childCount: r.songs.length,
            (_, i) => TrackTile(
              track: r.songs[i],
              subtitle: 'Song · ${r.songs[i].artist} · ${fmtMs(r.songs[i].durationMs)}',
              trailing: const SizedBox(),
              onTap: () {
                _remember(_query);
                player.playList(r.songs, index: i, from: 'your search');
              },
            ),
          ),
        ),
      ],
    };
    return [
      ...hints,
      if (r.closest) const SliverToBoxAdapter(child: SectionLabel('Closest matches')),
      for (final name in r.order)
        if (_filter.section == null || _filter.section == name) ...?sections[name],
      ...lyricSection,
    ];
  }

  /// "Did you mean …?" and similar names, when the search looks misspelt.
  List<Widget> _hints(SearchResults r) {
    if (r.didYouMean == null && r.alternatives.isEmpty) return const [];
    final accent = ref.read(skinProvider).accent;
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.sm, AuraSpace.lg, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (r.didYouMean != null)
              Pressable(
                onTap: () => _setQuery(r.didYouMean!),
                semanticLabel: 'Did you mean ${r.didYouMean}? Search for it',
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AuraSpace.xs),
                  child: Text.rich(TextSpan(children: [
                    TextSpan(text: 'Did you mean ', style: T.body(15, color: Aura.of(context).text2)),
                    TextSpan(text: r.didYouMean, style: T.body(15, weight: FontWeight.w600, color: accent)),
                    TextSpan(text: '?', style: T.body(15, color: Aura.of(context).text2)),
                  ])),
                ),
              ),
            if (r.alternatives.isNotEmpty) ...[
              const SizedBox(height: AuraSpace.xs),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final a in r.alternatives) GlassPill(label: a, height: 36, fontSize: 13.5, onTap: () => _setQuery(a)),
              ]),
            ],
          ]),
        ),
      ),
    ];
  }
}

class _BrowseTile extends StatelessWidget {
  const _BrowseTile({required this.label, required this.caption, required this.color, required this.onTap});
  final String label;
  final String caption;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        semanticLabel: '$label, $caption',
        child: Container(
          // Fill the grid cell (Pressable loosens the cell's constraints).
          width: double.infinity,
          height: double.infinity,
          padding: const EdgeInsets.all(AuraSpace.md),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AuraRadius.large),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color.lerp(color, Colors.white, 0.12)!, Color.lerp(color, Colors.black, 0.35)!],
            ),
            border: Border.all(color: Aura.of(context).hairline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(caption, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(14, color: Colors.white70)),
              const Spacer(),
              // Small tiles: the label takes the room it can and shrinks to fit.
              Flexible(
                flex: 6,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.bottomLeft,
                  child: Text(label, maxLines: 2, style: T.display(26, weight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
      );
}
