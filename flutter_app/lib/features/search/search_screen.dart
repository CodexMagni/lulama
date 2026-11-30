import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../audio/player_controller.dart';
import '../../core/theme/icons.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/duration_format.dart';
import '../../core/utils/fuzzy_match.dart';
import '../../core/widgets/artwork.dart';
import '../../core/widgets/atmosphere_background.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/pressable.dart';
import '../../data/models/track.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../common/track_tile.dart';
import '../shell/app_shell.dart';

class SearchResults {
  const SearchResults(this.songs, this.albums, this.artists);
  final List<Track> songs;
  final List<Album> albums;
  final List<Artist> artists;
  bool get isEmpty => songs.isEmpty && albums.isEmpty && artists.isEmpty;
}

/// Live search, no edit distance on the hot path (< 100 ms for 5,000 songs).
SearchResults searchLibrary(LibraryState lib, String raw) {
  final q = normalise(raw);
  if (q.isEmpty) return const SearchResults([], [], []);
  List<V> rank<V>(Iterable<V> items, String Function(V) key, int limit) {
    final scored = <(V, double)>[];
    for (final it in items) {
      final s = quickScore(q, key(it));
      if (s > 0) scored.add((it, s));
    }
    scored.sort((a, b) => b.$2.compareTo(a.$2));
    return scored.take(limit).map((e) => e.$1).toList();
  }

  return SearchResults(
    rank(lib.tracks, (t) => '${t.title} ${t.artist}', 60),
    rank(lib.albums, (a) => a.title, 12),
    rank(lib.artists, (a) => a.name, 12),
  );
}

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});
  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _c = TextEditingController();
  Timer? _debounce;
  String _query = '';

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
    final results = searchLibrary(lib, _query);
    final skin = settings.skin;

    return AtmosphereBackground(
      useArtwork: false,
      fadeStop: 0.35,
      child: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverSafeArea(
            bottom: false,
            sliver: SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 22, 0),
                child: Row(children: [
                  GlassButton(icon: LI.back, label: 'Back to home', size: 44, onTap: () => context.go('/')),
                  const SizedBox(width: 14),
                  Semantics(header: true, child: Text('Search', style: T.display(46, weight: FontWeight.w700))),
                ]),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 8),
              child: GlassField(
                controller: _c,
                hint: 'Songs, artists, albums',
                onChanged: _onChanged,
                onSubmitted: _remember,
                textInputAction: TextInputAction.search,
                prefix: const Padding(padding: EdgeInsets.only(left: 16, right: 12), child: Icon(LI.search, color: Colors.white)),
                suffix: Pressable(
                  onTap: () => context.push('/voice'),
                  semanticLabel: 'Voice control',
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(color: skin.accent, shape: BoxShape.circle),
                    child: Icon(LI.mic, color: skin.onAccent, size: 22),
                  ),
                ),
              ),
            ),
          ),
          if (_query.trim().isEmpty) ..._browse(lib, settings) else ..._results(results),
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
    const tones = [Color(0xFFB8592E), Color(0xFF1F5E63), Color(0xFF6A4C9C), Color(0xFF2A5D3A), Color(0xFF8B2E4A)];
    final tiles = <Widget>[
      for (var i = 0; i < top.length && i < 4; i++)
        _BrowseTile(
          label: top[i].key,
          caption: '${fmtCount(top[i].value)} songs',
          color: tones[i % tones.length],
          onTap: () => context.push('/collection/genre?name=${Uri.encodeComponent(top[i].key)}'),
        ),
      _BrowseTile(label: 'Albums', caption: '${fmtCount(lib.albums.length)} albums', color: const Color(0xFF5B4790), onTap: () => context.go('/library')),
      if (lossless > 0)
        _BrowseTile(label: 'Hi-Res', caption: 'FLAC · WAV · lossless', color: ref.watch(skinProvider).surface, onTap: () => context.push('/collection/hires')),
    ];
    return [
      if (settings.recentSearches.isNotEmpty) ...[
        SliverToBoxAdapter(
          child: SectionLabel('Recent searches',
              trailing: Pressable(
                onTap: () => ref.read(settingsProvider.notifier).update((s) => s.copyWith(recentSearches: const [])),
                semanticLabel: 'Clear recent searches',
                child: Text('Clear', style: T.body(13, color: LulamaTokens.text2)),
              )),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Wrap(spacing: 10, runSpacing: 10, children: [
              for (final r in settings.recentSearches) GlassPill(label: r, height: 40, onTap: () => _setQuery(r)),
            ]),
          ),
        ),
      ],
      const SliverToBoxAdapter(child: SectionLabel('Browse your library')),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 22),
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
          padding: const EdgeInsets.fromLTRB(22, 16, 22, 0),
          child: Text(top.isEmpty ? 'Genres appear here when your songs have genre tags.' : "Genres come from your songs' own tags.",
              style: T.body(14, color: LulamaTokens.text2)),
        ),
      ),
    ];
  }

  List<Widget> _results(SearchResults r) {
    if (r.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: EmptyState(icon: LI.search, title: 'No matches', message: 'Nothing in your library matches "$_query".'),
        ),
      ];
    }
    final player = ref.read(playerProvider);
    return [
      if (r.artists.isNotEmpty) ...[
        const SliverToBoxAdapter(child: SectionLabel('Artists')),
        SliverList.builder(
          itemCount: r.artists.length,
          itemBuilder: (_, i) {
            final a = r.artists[i];
            return ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 22),
              leading: Artwork(track: a.cover, size: 48, circle: true),
              title: Text(a.name, style: T.body(17)),
              subtitle: Text('Artist · ${a.tracks.length} songs', style: T.body(13, color: LulamaTokens.text2)),
              onTap: () {
                _remember(_query);
                context.push('/artist/${Uri.encodeComponent(a.name)}');
              },
            );
          },
        ),
      ],
      if (r.albums.isNotEmpty) ...[
        const SliverToBoxAdapter(child: SectionLabel('Albums')),
        SliverList.builder(
          itemCount: r.albums.length,
          itemBuilder: (_, i) {
            final a = r.albums[i];
            return ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 22),
              leading: Artwork(track: a.cover, size: 48, radius: 12),
              title: Text(a.title, style: T.body(17)),
              subtitle: Text('Album · ${a.artist}', style: T.body(13, color: LulamaTokens.text2)),
              onTap: () {
                _remember(_query);
                context.push('/album/${a.id}');
              },
            );
          },
        ),
      ],
      if (r.songs.isNotEmpty) ...[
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
                player.playList(r.songs, index: i);
              },
            ),
          ),
        ),
      ],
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
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color.lerp(color, Colors.white, 0.12)!, Color.lerp(color, Colors.black, 0.35)!],
            ),
            border: Border.all(color: LulamaTokens.hairline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(caption, style: T.body(14, color: Colors.white70)),
              const Spacer(),
              Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.display(26, weight: FontWeight.w700)),
            ],
          ),
        ),
      );
}
