import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';

import '../../core/theme/aura.dart';
import '../../audio/player_controller.dart';
import '../../core/atmosphere/atmosphere_controller.dart';
import '../../core/logic/album_insights.dart';
import '../../core/theme/icons.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/duration_format.dart';
import '../../core/widgets/artwork.dart';
import '../../core/widgets/atmosphere_background.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/pressable.dart';
import '../../data/models/track.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../common/track_tile.dart';
import 'vinyl_record.dart';

/// Hero header used by Album and Artist (7.7 / 7.8).
class _Hero extends StatelessWidget {
  const _Hero({required this.pill, required this.title, required this.meta, required this.actions});
  final String? pill;
  final String title;
  final String meta;
  final Widget actions;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(AuraSpace.lg, 0, AuraSpace.lg, AuraSpace.xs),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (pill != null)
              Glass(
                radius: 999,
                padding: const EdgeInsets.symmetric(horizontal: AuraSpace.md, vertical: AuraSpace.xs),
                child: Text(pill!, style: T.body(15, weight: FontWeight.w500)),
              ),
            const SizedBox(height: AuraSpace.md),
            Semantics(
              header: true,
              child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.display(56, weight: FontWeight.w700, height: 0.98)),
            ),
            const SizedBox(height: AuraSpace.sm),
            Text(meta, style: T.body(17, color: LulamaTokens.text2)),
            const SizedBox(height: AuraSpace.lg),
            actions,
          ],
        ),
      );
}

Widget _actions(WidgetRef ref, List<Track> tracks, {bool repeat = false, String? from}) {
  final player = ref.read(playerProvider);
  return Row(
    children: [
      LimePill(label: 'Listen', icon: LI.play, height: 48, fontSize: 16, onTap: tracks.isEmpty ? null : () => player.playList(tracks, from: from)),
      const SizedBox(width: AuraSpace.sm),
      GlassPill(label: 'Shuffle', icon: LI.shuffle, height: 48, fontSize: 16, blur: true, onTap: tracks.isEmpty ? null : () => player.playList(tracks, shuffle: true, from: from)),
      if (repeat) ...[
        const Spacer(),
        Consumer(builder: (context, ref, _) {
          final loop = ref.watch(loopModeProvider).value ?? LoopMode.off;
          return GlassButton(
            icon: loop == LoopMode.one ? LI.repeat1 : LI.repeat,
            label: 'Repeat: ${loop.name}',
            size: 58,
            active: loop != LoopMode.off,
            onTap: () => ref.read(playerProvider).cycleRepeat(),
          );
        }),
      ],
    ],
  );
}

/// Glass "now playing" bar with a progress ring (7.7).
class NowPlayingBar extends ConsumerWidget {
  const NowPlayingBar({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(currentTrackProvider);
    if (t == null) return const SizedBox.shrink();
    final playing = ref.watch(playingProvider).value ?? false;
    final progress = ref.watch(progressProvider);
    final accent = ref.watch(skinProvider.select((s) => s.accent));
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.paddingOf(context).bottom + 12),
      child: Pressable(
        onTap: () => context.push('/now-playing'),
        scale: 0.98,
        semanticLabel: 'Now playing ${t.title}. Open player',
        child: Glass(
          radius: 999,
          fill: const Color(0xCC1C1D22),
          child: SizedBox(
            height: 76,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(AuraSpace.xl, 0, AuraSpace.sm, 0),
              child: Row(children: [
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('NOW PLAYING', style: T.label()),
                      Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(19, weight: FontWeight.w600)),
                    ],
                  ),
                ),
                Pressable(
                  onTap: () => ref.read(playerProvider).toggle(),
                  semanticLabel: playing ? 'Pause' : 'Play',
                  child: SizedBox.square(
                    dimension: 60,
                    child: Stack(alignment: Alignment.center, children: [
                      CircularProgressIndicator(value: progress, strokeWidth: 3, color: accent, backgroundColor: Colors.white24),
                      Icon(playing ? LI.pause : LI.play, color: Colors.white, size: 22),
                    ]),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailScaffold extends ConsumerWidget {
  const _DetailScaffold({required this.title, required this.cover, required this.slivers, this.topGap = 0.16});
  final String title;
  final Track? cover;
  final List<Widget> slivers;

  /// Space above the hero, as a share of screen height.
  final double topGap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final glow = cover == null ? settings.skin.glow : glowFor(ref.watch(paletteProvider(cover!)).value);
    return Scaffold(
      backgroundColor: settings.skin.tone,
      body: AtmosphereBackground(
        track: cover,
        glow: glow,
        glowOpacity: 0.85,
        fadeStop: 0.5,
        child: Stack(children: [
          CustomScrollView(slivers: [
            SliverSafeArea(
              bottom: false,
              sliver: SliverToBoxAdapter(
                child: ScreenHeader(
                  title: title,
                  trailing: GlassButton(icon: LI.menu, label: 'Options', onTap: cover == null ? null : () => showTrackMenu(context, ref, cover!)),
                ),
              ),
            ),
            SliverToBoxAdapter(child: SizedBox(height: MediaQuery.sizeOf(context).height * topGap)),
            ...slivers,
            SliverToBoxAdapter(child: SizedBox(height: 120 + MediaQuery.paddingOf(context).bottom)),
          ]),
          const Positioned(left: 0, right: 0, bottom: 0, child: NowPlayingBar()),
        ]),
      ),
    );
  }
}

/// Album Experience: the record in its sleeve, release year and disc
/// sides, how much of it you've heard, your history with it, favourites,
/// the booklet, and full-album mode (plays start to finish, then shows the
/// album-complete screen).
class AlbumScreen extends ConsumerWidget {
  const AlbumScreen({super.key, required this.albumId});
  final int albumId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final album = ref.watch(libraryProvider.select((l) => l.album(albumId)));
    if (album == null) {
      return Scaffold(backgroundColor: ref.watch(skinProvider).tone, body: const SafeArea(child: Column(children: [ScreenHeader(title: 'Album'), EmptyState(title: 'Album not found', message: 'It may have been removed from your phone.')])));
    }
    final player = ref.read(playerProvider);
    final skin = ref.watch(skinProvider);
    final liked = ref.watch(likedAlbumsProvider).contains(album.id);
    final playingHere = ref.watch(currentTrackProvider.select((t) => t?.albumId == albumId)) &&
        (ref.watch(playingProvider).value ?? false);
    // Re-checked whenever the queue moves (full-album mode is a queue tag).
    ref.watch(queueIndexProvider);
    final fullAlbumOn = ref.read(audioHandlerProvider).albumModeId == albumId;
    final history = albumHistory(album, ref.watch(allTimeListenProvider).value ?? const {});
    final done = albumCompletion(album);
    final discs = discsOf(album);
    final width = MediaQuery.sizeOf(context).width;

    return _DetailScaffold(
      title: 'Album',
      cover: album.cover,
      topGap: 0.02,
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.xs, AuraSpace.lg, AuraSpace.md),
            child: Align(
              alignment: Alignment.centerLeft,
              child: VinylSleeve(cover: album.cover, spinning: playingHere, size: (width - 44) / 1.45),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Semantics(
                header: true,
                child: Text(album.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.display(30, weight: FontWeight.w700, height: 1.05)),
              ),
              const SizedBox(height: AuraSpace.xs),
              Text(
                [album.artist, if (album.year > 0) '${album.year}', '${album.tracks.length} songs', fmtTotalMinutes(album.totalMs)].join(' · '),
                style: T.body(14, color: LulamaTokens.text2),
              ),
              const SizedBox(height: AuraSpace.md),
              // How much of the album you've heard.
              Semantics(
                label: 'You have heard ${history.songsHeard} of ${history.totalSongs} songs',
                child: Row(children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AuraRadius.small),
                      child: LinearProgressIndicator(value: done, minHeight: 4, color: skin.accent, backgroundColor: Colors.white12),
                    ),
                  ),
                  const SizedBox(width: AuraSpace.sm),
                  Text(done >= 1 ? 'Complete' : '${(done * 100).round()}% heard', style: T.body(12, color: LulamaTokens.text2)),
                ]),
              ),
              const SizedBox(height: AuraSpace.md),
              Row(children: [
                Expanded(
                  child: LimePill(
                    label: fullAlbumOn ? 'Playing album' : 'Play album',
                    icon: LI.play,
                    height: 44,
                    fontSize: 15,
                    expand: true,
                    onTap: () => player.playFullAlbum(album),
                  ),
                ),
                const SizedBox(width: AuraSpace.sm),
                GlassButton(icon: LI.shuffle, label: 'Shuffle album', size: 44, onTap: () => player.playList(album.tracks, shuffle: true, from: album.title)),
                const SizedBox(width: AuraSpace.xs),
                GlassButton(
                  icon: liked ? Icons.favorite_rounded : LI.heart,
                  label: liked ? 'Remove album from favourites' : 'Add album to favourites',
                  size: 44,
                  active: liked,
                  onTap: () => ref.read(settingsProvider.notifier).toggleAlbumLike(album.id),
                ),
                const SizedBox(width: AuraSpace.xs),
                GlassButton(icon: LI.booklet, label: 'Open booklet', size: 44, onTap: () => context.push('/album/${album.id}/booklet')),
              ]),
              const SizedBox(height: AuraSpace.xs),
              Text('Play album plays it start to finish, in order, with no crossfade.', style: T.body(12, color: LulamaTokens.text2)),
              const SizedBox(height: AuraSpace.md),
              Text(albumDescription(album), maxLines: 3, overflow: TextOverflow.ellipsis, style: T.body(14, height: 1.4)),
              if (!history.isEmpty) ...[
                const SizedBox(height: AuraSpace.sm),
                Text(
                  [
                    "You've listened ${listenTimeLabel(history.listenedSeconds)}",
                    if (history.lastPlayed != null) 'last played ${agoLabel(history.lastPlayed!)}',
                  ].join(' · '),
                  style: T.body(13, color: LulamaTokens.text2),
                ),
              ] else if (album.neverPlayed) ...[
                const SizedBox(height: AuraSpace.sm),
                Text('Never played · try it', style: T.body(13, color: skin.accent)),
              ],
            ]),
          ),
        ),
        for (final (n, tracks) in discs) ...[
          SliverToBoxAdapter(
            child: discs.length > 1 ? SectionLabel('Disc $n') : const SizedBox(height: AuraSpace.md),
          ),
          SliverFixedExtentList(
            itemExtent: trackRowExtent,
            delegate: SliverChildBuilderDelegate(
              childCount: tracks.length,
              (_, i) => TrackTile(
                track: tracks[i],
                showArt: false,
                leadingNumber: twoDigits(tracks[i].number > 0 ? tracks[i].number : i + 1),
                subtitle: tracks[i].artist != album.artist ? '${tracks[i].artist} · ${fmtMs(tracks[i].durationMs)}' : fmtMs(tracks[i].durationMs),
                trailing: const SizedBox(),
                onTap: () => player.playFullAlbum(album, index: album.tracks.indexOf(tracks[i])),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class ArtistScreen extends ConsumerWidget {
  const ArtistScreen({super.key, required this.name});
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lib = ref.watch(libraryProvider);
    final artist = lib.artist(name);
    if (artist == null) {
      return Scaffold(backgroundColor: ref.watch(skinProvider).tone, body: const SafeArea(child: Column(children: [ScreenHeader(title: 'Artist'), EmptyState(title: 'Artist not found', message: '')])));
    }
    final minutesMap = ref.watch(monthListenProvider).value ?? const {};
    final secs = artist.tracks.fold<int>(0, (a, t) => a + (minutesMap[t.id] ?? 0));
    // "#1 this month" = most listened artist by local history.
    final byArtist = <String, int>{};
    for (final t in lib.tracks) {
      byArtist[t.artist] = (byArtist[t.artist] ?? 0) + (minutesMap[t.id] ?? 0);
    }
    final isTop = secs > 0 && byArtist.values.every((v) => v <= secs);
    final albums = lib.albums.where((a) => a.tracks.any((t) => t.artist == name)).toList();
    final top = [...artist.tracks]..sort((a, b) => b.playCount.compareTo(a.playCount));
    final player = ref.read(playerProvider);

    return _DetailScaffold(
      title: 'Artist',
      cover: artist.cover,
      slivers: [
        SliverToBoxAdapter(
          child: _Hero(
            pill: isTop ? 'Your #1 artist this month' : null,
            title: name,
            meta: '${artist.tracks.length} songs · ${albums.length} album${albums.length == 1 ? '' : 's'} · ${fmtCount(secs ~/ 60)} minutes played',
            actions: _actions(ref, artist.tracks, from: name),
          ),
        ),
        const SliverToBoxAdapter(child: SectionLabel('Top songs · by your plays')),
        SliverList.builder(
          itemCount: math.min(top.length, 5),
          itemBuilder: (_, i) => InkWell(
            onTap: () => player.playList(top, index: i, from: name),
            child: Container(
              height: 66,
              margin: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: LulamaTokens.hairline))),
              child: Row(children: [
                SizedBox(width: 44, child: Text(twoDigits(i + 1), style: T.body(15, color: LulamaTokens.text2))),
                Expanded(child: Text(top[i].title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(19))),
                Text('${top[i].playCount} play${top[i].playCount == 1 ? '' : 's'}', style: T.body(15, color: LulamaTokens.text2)),
              ]),
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SectionLabel('Albums')),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 230,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
              itemCount: albums.length,
              separatorBuilder: (_, _) => const SizedBox(width: AuraSpace.md),
              itemBuilder: (_, i) {
                final a = albums[i];
                return Pressable(
                  onTap: () => context.push('/album/${a.id}'),
                  semanticLabel: 'Album ${a.title}',
                  child: SizedBox(
                    width: 180,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Artwork(track: a.cover, size: 180, radius: 26),
                      const SizedBox(height: AuraSpace.sm),
                      Text(a.year > 0 ? '${a.title} · ${a.year}' : a.title,
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(16, weight: FontWeight.w600)),
                    ]),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
