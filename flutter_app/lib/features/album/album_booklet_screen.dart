import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/aura.dart';
import '../../audio/player_controller.dart';
import '../../core/logic/album_insights.dart';
import '../../core/theme/icons.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/duration_format.dart';
import '../../core/widgets/artwork.dart';
import '../../core/widgets/atmosphere_background.dart';
import '../../core/widgets/common.dart';
import '../../data/models/track.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/repositories/settings_repository.dart';

/// Album booklet: swipe through cover → liner notes → a tracklist per disc,
/// like the booklet inside a CD case. Everything comes from the files' own
/// tags and your listening on this phone.
class AlbumBookletScreen extends ConsumerStatefulWidget {
  const AlbumBookletScreen({super.key, required this.albumId});
  final int albumId;

  @override
  ConsumerState<AlbumBookletScreen> createState() => _AlbumBookletScreenState();
}

class _AlbumBookletScreenState extends ConsumerState<AlbumBookletScreen> {
  final _pages = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final album = ref.watch(libraryProvider.select((l) => l.album(widget.albumId)));
    if (album == null) {
      return Scaffold(
        backgroundColor: ref.watch(skinProvider).tone,
        body: const SafeArea(child: Column(children: [ScreenHeader(title: 'Booklet'), EmptyState(title: 'Album not found', message: '')])),
      );
    }
    final discs = discsOf(album);
    final pages = <Widget>[
      _CoverPage(album: album),
      _NotesPage(album: album),
      for (final (n, tracks) in discs) _TracklistPage(album: album, disc: n, tracks: tracks, showDisc: discs.length > 1),
    ];
    final tone = ref.watch(skinProvider.select((s) => s.tone));
    return Scaffold(
      backgroundColor: tone,
      body: AtmosphereBackground(
        track: album.cover,
        child: SafeArea(
          child: Column(children: [
            ScreenHeader(title: 'Booklet', leadingIcon: LI.down, leadingLabel: 'Close booklet', onLeading: () => Navigator.of(context).maybePop()),
            Expanded(
              child: PageView(
                controller: _pages,
                onPageChanged: (i) => setState(() => _page = i),
                children: pages,
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: AuraSpace.md, top: AuraSpace.xs),
              child: Semantics(
                label: 'Page ${_page + 1} of ${pages.length}',
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (var i = 0; i < pages.length; i++)
                    AnimatedContainer(
                      duration: LulamaTokens.ui,
                      margin: const EdgeInsets.symmetric(horizontal: AuraSpace.xxs),
                      width: i == _page ? 18 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: i == _page ? Colors.white : Colors.white30,
                        borderRadius: BorderRadius.circular(AuraRadius.small),
                      ),
                    ),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _CoverPage extends StatelessWidget {
  const _CoverPage({required this.album});
  final Album album;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(AuraSpace.xl, AuraSpace.sm, AuraSpace.xl, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: LayoutBuilder(
              builder: (_, c) => Align(
                alignment: Alignment.topCenter,
                child: Artwork(track: album.cover, size: c.maxWidth < c.maxHeight ? c.maxWidth : c.maxHeight, radius: 8),
              ),
            ),
          ),
          const SizedBox(height: AuraSpace.lg),
          Text(album.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.display(26, weight: FontWeight.w700)),
          const SizedBox(height: AuraSpace.xxs),
          Text([album.artist, if (album.year > 0) '${album.year}'].join(' · '), style: T.body(15, color: Aura.of(context).text2)),
          const SizedBox(height: AuraSpace.md),
          Text('Swipe for liner notes and tracklist', style: T.body(13, color: Aura.of(context).text2)),
          const SizedBox(height: AuraSpace.xs),
        ]),
      );
}

class _NotesPage extends ConsumerWidget {
  const _NotesPage({required this.album});
  final Album album;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final secs = ref.watch(allTimeListenProvider).value ?? const {};
    final h = albumHistory(album, secs);
    final genres = {for (final t in album.tracks) if ((t.genre ?? '').trim().isNotEmpty) t.genre!.trim()};
    final bytes = album.tracks.fold<int>(0, (a, t) => a + t.sizeBytes);
    final formats = {for (final t in album.tracks) t.format}.join(', ');
    final facts = <(String, String)>[
      if (album.year > 0) ('Released', '${album.year}'),
      if (genres.isNotEmpty) ('Genre', genres.take(3).join(', ')),
      ('Songs', '${album.tracks.length}'),
      ('Length', fmtTotalMinutes(album.totalMs)),
      if (discsOf(album).length > 1) ('Discs', '${discsOf(album).length}'),
      ('Format', formats),
      if (bytes > 0) ('Size', '${(bytes / (1024 * 1024)).toStringAsFixed(bytes > 100 * 1024 * 1024 ? 0 : 1)} MB'),
    ];
    return ListView(padding: const EdgeInsets.fromLTRB(AuraSpace.xl, AuraSpace.sm, AuraSpace.xl, AuraSpace.sm), children: [
      Text('Liner notes', style: T.label(color: Aura.of(context).text2)),
      const SizedBox(height: AuraSpace.sm),
      Text(albumDescription(album), style: T.body(16, height: 1.45)),
      const SizedBox(height: AuraSpace.lg),
      for (final (k, v) in facts) _Fact(k, v),
      const SizedBox(height: AuraSpace.lg),
      Text('Your history', style: T.label(color: Aura.of(context).text2)),
      const SizedBox(height: AuraSpace.sm),
      if (h.isEmpty)
        Text("You haven't played this album yet.", style: T.body(15, color: Aura.of(context).text2))
      else ...[
        _Fact('Listened', listenTimeLabel(h.listenedSeconds)),
        _Fact('Plays', '${h.plays}'),
        _Fact('Songs heard', '${h.songsHeard} of ${h.totalSongs}'),
        if (h.lastPlayed != null) _Fact('Last played', agoLabel(h.lastPlayed!)),
        if (h.favouriteTrack != null) _Fact('Your favourite', h.favouriteTrack!.title),
      ],
    ]);
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: AuraSpace.xs),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Aura.of(context).hairline))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 120, child: Text(label, style: T.body(14, color: Aura.of(context).text2))),
          Expanded(child: Text(value, style: T.body(14, weight: FontWeight.w500))),
        ]),
      );
}

class _TracklistPage extends ConsumerWidget {
  const _TracklistPage({required this.album, required this.disc, required this.tracks, required this.showDisc});
  final Album album;
  final int disc;
  final List<Track> tracks;
  final bool showDisc;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playingId = ref.watch(currentTrackProvider.select((t) => t?.id));
    final accent = ref.watch(skinProvider.select((s) => s.accent));
    return ListView(padding: const EdgeInsets.fromLTRB(AuraSpace.xl, AuraSpace.sm, AuraSpace.xl, AuraSpace.sm), children: [
      Text(showDisc ? 'Disc $disc' : 'Tracklist', style: T.label(color: Aura.of(context).text2)),
      const SizedBox(height: AuraSpace.xs),
      for (var i = 0; i < tracks.length; i++)
        InkWell(
          onTap: () => ref.read(playerProvider).playFullAlbum(album, index: album.tracks.indexOf(tracks[i])),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AuraSpace.sm),
            child: Row(children: [
              SizedBox(
                width: 34,
                child: Text(twoDigits(tracks[i].number > 0 ? tracks[i].number : i + 1),
                    style: T.body(14, color: tracks[i].id == playingId ? accent : Aura.of(context).text2).copyWith(fontFeatures: T.tabular)),
              ),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tracks[i].title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.body(15, weight: tracks[i].id == playingId ? FontWeight.w600 : FontWeight.w400)),
                  if (tracks[i].artist != album.artist)
                    Text(tracks[i].artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(12, color: Aura.of(context).text2)),
                ]),
              ),
              Text(fmtMs(tracks[i].durationMs), style: T.body(13, color: Aura.of(context).text2).copyWith(fontFeatures: T.tabular)),
            ]),
          ),
        ),
    ]);
  }
}
