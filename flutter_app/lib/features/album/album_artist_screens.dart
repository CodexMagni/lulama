import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/aura.dart';
import '../../audio/player_controller.dart';
import '../../core/logic/album_insights.dart';
import '../../core/theme/icons.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/duration_format.dart';
import '../../core/widgets/artwork.dart';
import '../../core/widgets/ambient_backdrop.dart';
import '../../core/widgets/aura_components.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/pressable.dart';
import '../../data/models/track.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../../audio/radio_controller.dart';
import '../../core/logic/radio.dart';
import '../common/track_tile.dart';
import '../shell/app_shell.dart';
import 'vinyl_record.dart';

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
                      Text('NOW PLAYING', style: T.label(color: Aura.of(context).text2)),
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

// ── Shared detail page (the reference "Image 2" layout) ─────────────────────

/// Artist and Album pages: a continuous ambient canvas from the cover (or a
/// clean white page on Crisp Light), round glass Back on the left and one
/// frosted "Share | •••" capsule on the right that stay put while the page
/// scrolls under them, and the floating glass mini player at the bottom.
class _GlassDetail extends ConsumerWidget {
  const _GlassDetail({required this.cover, required this.slivers, required this.actions});
  final Track? cover;
  final List<Widget> slivers;

  /// Icons in the top-right capsule.
  final List<(IconData, String, VoidCallback)> actions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = Aura.of(context);
    final hasMini = ref.watch(currentTrackProvider.select((t) => t != null));
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: a.background,
      body: Stack(children: [
        Positioned.fill(child: AmbientArtBackdrop(track: cover, heroFraction: 0, light: !a.isDark, scrim: false)),
        CustomScrollView(slivers: [
          ...slivers,
          SliverToBoxAdapter(child: SizedBox(height: (hasMini ? miniHeight + 28 : 24) + MediaQuery.paddingOf(context).bottom)),
        ]),
        // Floating top row: always over the artwork, so always white.
        Positioned(
          left: AuraSpace.xs,
          right: AuraSpace.xs,
          top: top + AuraSpace.xxs,
          child: Row(children: [
            GlassCircleButton(icon: LI.back, label: 'Back', size: 40, iconSize: 18, color: Colors.white, fill: _overArtFill, onTap: () => context.pop()),
            const Spacer(),
            GlassActionCapsule(actions: actions, color: Colors.white, fill: _overArtFill),
          ]),
        ),
        if (hasMini)
          Positioned(
            left: AuraSpace.md,
            right: AuraSpace.md,
            bottom: MediaQuery.paddingOf(context).bottom + 12,
            child: const MiniPlayer(),
          ),
      ]),
    );
  }
}

/// Glass over artwork: a darker frost so white icons read on bright covers.
const _overArtFill = Color(0x47202024);

/// The cover, full width, melting into the canvas (Ambient Glass) or with a
/// soft dark foot for white type (Crisp Light). [overlay] sits at its foot.
class _ArtHero extends StatelessWidget {
  const _ArtHero({required this.cover, required this.height, required this.overlay});
  final Track? cover;
  final double height;
  final Widget overlay;

  @override
  Widget build(BuildContext context) {
    final light = !Aura.of(context).isDark;
    return SizedBox(
      height: height,
      child: Stack(fit: StackFit.expand, children: [
        if (light)
          Artwork(track: cover, radius: 0, cacheSize: 1200)
        else
          ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (r) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0, 0.5, 0.85, 1],
              colors: [Colors.white, Colors.white, Color(0x55FFFFFF), Color(0x00FFFFFF)],
            ).createShader(r),
            child: Artwork(track: cover, radius: 0, cacheSize: 1200),
          ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const [0, 0.22, 0.55, 1],
              colors: light
                  ? const [Color(0x38000000), Color(0x00000000), Color(0x00000000), Color(0x8C000000)]
                  : const [Color(0x38000000), Color(0x00000000), Color(0x00000000), Color(0x00000000)],
            ),
          ),
        ),
        Positioned(left: 0, right: 0, bottom: 0, child: overlay),
      ]),
    );
  }
}

/// Frosted pill over the hero with real local facts ("★ Your #1 artist").
class _HeroBadge extends StatelessWidget {
  const _HeroBadge(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Glass(
        radius: AuraRadius.full,
        fill: _overArtFill,
        padding: const EdgeInsets.symmetric(horizontal: AuraSpace.sm, vertical: 5),
        child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(12, weight: FontWeight.w600, color: Colors.white)),
      );
}

/// "Top Songs >": bold heading with a quiet chevron; tappable when [onTap].
class _SectionHead extends StatelessWidget {
  const _SectionHead(this.title, {this.onTap});
  final String title;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final a = Aura.of(context);
    final row = Row(mainAxisSize: MainAxisSize.min, children: [
      Text(title, style: T.section(color: a.text)),
      if (onTap != null) ...[const SizedBox(width: 2), Icon(LI.forward, size: 16, color: a.text2)],
    ]);
    return Padding(
      padding: const EdgeInsets.fromLTRB(AuraSpace.page, AuraSpace.lg, AuraSpace.page, AuraSpace.xxs),
      child: Align(
        alignment: Alignment.centerLeft,
        child: onTap == null
            ? Semantics(header: true, child: row)
            : Pressable(onTap: onTap, semanticLabel: title, child: SizedBox(height: AuraIcon.target, child: row)),
      ),
    );
  }
}

/// The artist's newest album as a frosted glass card: cover, overline,
/// title, count · minutes, and a + (add to a playlist).
class _FeaturedCard extends ConsumerWidget {
  const _FeaturedCard({required this.album, required this.overline});
  final Album album;
  final String overline;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = Aura.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(AuraSpace.md, AuraSpace.md, AuraSpace.md, 0),
      child: Pressable(
        onTap: () => context.push('/album/${album.id}'),
        semanticLabel: '$overline: ${album.title}',
        scale: 0.98,
        child: Glass(
          radius: 22,
          fill: a.isDark ? a.glassFill : a.card,
          highlight: a.isDark,
          stroke: a.isDark ? LulamaTokens.glassStroke : null,
          padding: const EdgeInsets.all(AuraSpace.sm),
          child: Row(children: [
            Artwork(track: album.cover, size: 72, radius: 12),
            const SizedBox(width: AuraSpace.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(overline.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: T.overline(color: a.text2)),
                const SizedBox(height: 2),
                Text(album.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.body(15, weight: FontWeight.w600, color: a.text)),
                const SizedBox(height: 2),
                Text('${album.tracks.length} song${album.tracks.length == 1 ? '' : 's'} · ${fmtTotalMinutes(album.totalMs)}',
                    maxLines: 1, style: T.body(12.5, color: a.text2)),
              ]),
            ),
            Pressable(
              onTap: () => pickPlaylistFor(context, ref, [for (final t in album.tracks) t.id]),
              semanticLabel: 'Add ${album.title} to a playlist',
              child: SizedBox.square(
                dimension: AuraIcon.target,
                child: Center(
                  child: a.isDark
                      ? Icon(LI.plus, size: 20, color: a.text)
                      : Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.black.withValues(alpha: 0.06)),
                          child: Icon(LI.plus, size: 16, color: a.accent),
                        ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// A song row with a rounded-square thumbnail (or track number), bold
/// title, quiet subtitle, a hairline that starts at the text and •••.
class _GlassSongRow extends ConsumerWidget {
  const _GlassSongRow({required this.track, required this.subtitle, required this.onTap, this.number, this.last = false});
  final Track track;
  final String subtitle;
  final VoidCallback onTap;
  final String? number;
  final bool last;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = Aura.of(context);
    final playing = ref.watch(currentTrackProvider.select((t) => t?.id == track.id));
    return Semantics(
      container: true,
      button: true,
      label: '${track.title}, $subtitle${playing ? ', playing' : ''}',
      onTap: onTap,
      explicitChildNodes: true,
      child: InkWell(
        excludeFromSemantics: true,
        onTap: onTap,
        onLongPress: () => showTrackMenu(context, ref, track),
        child: SizedBox(
          height: 62,
          child: Row(children: [
            const SizedBox(width: AuraSpace.page - 4),
            if (number != null)
              SizedBox(
                width: 28,
                child: ExcludeSemantics(
                  child: Text(number!, style: T.body(12, weight: FontWeight.w500, color: playing ? a.accent : a.text2).copyWith(fontFeatures: T.tabular)),
                ),
              )
            else ...[
              Artwork(track: track, size: 48, radius: 9),
              const SizedBox(width: AuraSpace.sm),
            ],
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(border: last ? null : Border(bottom: BorderSide(color: a.hairline, width: 0.8))),
                child: Row(children: [
                  Expanded(
                    child: ExcludeSemantics(
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(track.title,
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(15.5, weight: FontWeight.w600, color: playing ? a.accent : a.text)),
                        const SizedBox(height: 1),
                        Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(13, color: a.text2)),
                      ]),
                    ),
                  ),
                  Pressable(
                    onTap: () => showTrackMenu(context, ref, track),
                    semanticLabel: 'More for ${track.title}',
                    child: SizedBox.square(dimension: AuraIcon.target, child: Icon(LI.more, size: 18, color: a.text)),
                  ),
                ]),
              ),
            ),
            const SizedBox(width: AuraSpace.xxs),
          ]),
        ),
      ),
    );
  }
}

/// Albums as a horizontal shelf of rounded-square covers with soft shadows.
class _AlbumShelf extends StatelessWidget {
  const _AlbumShelf({required this.albums});
  final List<Album> albums;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return SizedBox(
      height: AuraAlbumCard.heightFor(156, scale) + 16,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(AuraSpace.page, AuraSpace.xs, AuraSpace.page, AuraSpace.xs),
        itemCount: albums.length,
        separatorBuilder: (_, _) => const SizedBox(width: AuraSpace.md),
        itemBuilder: (context, i) {
          final al = albums[i];
          return AuraAlbumCard(
            cover: al.cover,
            title: al.title,
            subtitle: al.year > 0 ? '${al.year}' : '${al.tracks.length} songs',
            onTap: () => context.push('/album/${al.id}'),
          );
        },
      ),
    );
  }
}

/// Album Experience: the record in its sleeve, release year and disc
/// sides, how much of it you've heard, your history with it, favourites,
/// the booklet, and full-album mode (plays start to finish, then shows the
/// album-complete screen).
class AlbumScreen extends ConsumerStatefulWidget {
  const AlbumScreen({super.key, required this.albumId});
  final int albumId;

  @override
  ConsumerState<AlbumScreen> createState() => _AlbumScreenState();
}

class _AlbumScreenState extends ConsumerState<AlbumScreen> {
  /// Tap the cover to slide the record out of its sleeve.
  bool _vinyl = false;

  @override
  Widget build(BuildContext context) {
    final albumId = widget.albumId;
    final album = ref.watch(libraryProvider.select((l) => l.album(albumId)));
    if (album == null) {
      return Scaffold(
        backgroundColor: ref.watch(skinProvider).tone,
        body: const SafeArea(child: Column(children: [ScreenHeader(title: 'Album'), EmptyState(title: 'Album not found', message: 'It may have been removed from your phone.')])),
      );
    }
    final a = Aura.of(context);
    final player = ref.read(playerProvider);
    final liked = ref.watch(likedAlbumsProvider).contains(album.id);
    final playingHere = ref.watch(currentTrackProvider.select((t) => t?.albumId == albumId)) && (ref.watch(playingProvider).value ?? false);
    // Re-checked whenever the queue moves (full-album mode is a queue tag).
    ref.watch(queueIndexProvider);
    final fullAlbumOn = ref.read(audioHandlerProvider).albumModeId == albumId;
    final history = albumHistory(album, ref.watch(allTimeListenProvider).value ?? const {});
    final done = albumCompletion(album);
    final discs = discsOf(album);
    final width = MediaQuery.sizeOf(context).width;
    final art = math.min(240.0, width - 2 * AuraSpace.xxl - AuraSpace.lg);
    final lossless = album.tracks.isNotEmpty && album.tracks.every((t) => t.isLossless);
    final ink = a.text;

    return _GlassDetail(
      cover: album.cover,
      actions: [
        (LI.share, 'Share album', () => shareTrack(album.cover)),
        (LI.booklet, 'Open booklet', () => context.push('/album/${album.id}/booklet')),
        (LI.more, 'Album options', () => showTrackMenu(context, ref, album.cover)),
      ],
      slivers: [
        SliverToBoxAdapter(child: SizedBox(height: MediaQuery.paddingOf(context).top + 64)),
        // Centred cover with a deep soft shadow; tap for the vinyl.
        SliverToBoxAdapter(
          child: Center(
            child: Pressable(
              onTap: () => setState(() => _vinyl = !_vinyl),
              semanticLabel: _vinyl ? 'Show the cover' : 'Show the record',
              scale: 0.98,
              child: AnimatedSwitcher(
                duration: AuraMotion.of(context, AuraMotion.slow),
                child: _vinyl
                    ? SizedBox(
                        key: const ValueKey('vinyl'),
                        height: art,
                        child: Center(child: VinylSleeve(cover: album.cover, spinning: playingHere, size: art / 1.45)),
                      )
                    : Container(
                        key: const ValueKey('cover'),
                        width: art,
                        height: art,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: a.isDark ? 0.45 : 0.18), blurRadius: 36, offset: const Offset(0, 16))],
                        ),
                        child: Artwork(track: album.cover, size: art, radius: 16, cacheSize: (art * 3).round()),
                      ),
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.md, AuraSpace.lg, 0),
            child: Column(children: [
              Semantics(
                header: true,
                child: Text(album.title, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.hero(color: ink)),
              ),
              const SizedBox(height: AuraSpace.xxs),
              Pressable(
                onTap: () => context.push('/artist/${Uri.encodeComponent(album.artist)}'),
                semanticLabel: 'Artist ${album.artist}',
                child: Text(
                  album.artist,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.body(17, weight: FontWeight.w500, color: a.isDark ? ink.withValues(alpha: 0.82) : a.accent),
                ),
              ),
              const SizedBox(height: AuraSpace.xxs),
              Text(
                [if (album.year > 0) '${album.year}', '${album.tracks.length} songs', fmtTotalMinutes(album.totalMs), if (lossless) album.cover.format].join(' · '),
                textAlign: TextAlign.center,
                style: T.body(13, color: a.text2),
              ),
              const SizedBox(height: AuraSpace.md),
              // [ shuffle ]  ( ▶ play album )  [ ☆ ]
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                GlassCircleButton(
                  icon: LI.shuffle,
                  label: 'Shuffle album',
                  size: 44,
                  iconSize: 18,
                  onTap: () => player.playList(album.tracks, shuffle: true, from: album.title),
                ),
                const SizedBox(width: AuraSpace.lg),
                HeroPlayButton(size: 62, label: fullAlbumOn ? 'Playing album' : 'Play album', onTap: () => player.playFullAlbum(album)),
                const SizedBox(width: AuraSpace.lg),
                GlassCircleButton(
                  icon: liked ? LI.starFill : LI.star,
                  label: liked ? 'Remove album from favourites' : 'Add album to favourites',
                  size: 44,
                  iconSize: 18,
                  color: liked && !a.isDark ? a.accent : null,
                  onTap: () => ref.read(settingsProvider.notifier).toggleAlbumLike(album.id),
                ),
              ]),
              const SizedBox(height: AuraSpace.xs),
              Text('Play album plays it start to finish, in order, with no crossfade.', textAlign: TextAlign.center, style: T.body(12, color: a.text2)),
              const SizedBox(height: AuraSpace.md),
              // How much of the album you've heard, in a frosted pill.
              Semantics(
                label: 'You have heard ${history.songsHeard} of ${history.totalSongs} songs',
                child: Glass(
                  radius: AuraRadius.full,
                  fill: a.isDark ? a.glassFill : a.card,
                  highlight: a.isDark,
                  stroke: a.isDark ? LulamaTokens.glassStroke : null,
                  padding: const EdgeInsets.symmetric(horizontal: AuraSpace.md, vertical: AuraSpace.xs),
                  child: Row(children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AuraRadius.full),
                        child: LinearProgressIndicator(value: done, minHeight: 4, color: a.isDark ? Colors.white : a.accent, backgroundColor: ink.withValues(alpha: 0.14)),
                      ),
                    ),
                    const SizedBox(width: AuraSpace.sm),
                    ExcludeSemantics(
                      child: Text(done >= 1 ? 'Complete' : '${(done * 100).round()}% heard', style: T.body(12, weight: FontWeight.w600, color: a.text2)),
                    ),
                  ]),
                ),
              ),
              const SizedBox(height: AuraSpace.sm),
              Text(albumDescription(album), maxLines: 3, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: T.body(13, height: 1.4, color: a.text2)),
              if (!history.isEmpty) ...[
                const SizedBox(height: AuraSpace.xs),
                Text(
                  [
                    "You've listened ${listenTimeLabel(history.listenedSeconds)}",
                    if (history.lastPlayed != null) 'last played ${agoLabel(history.lastPlayed!)}',
                  ].join(' · '),
                  textAlign: TextAlign.center,
                  style: T.body(12.5, color: a.text2),
                ),
              ] else if (album.neverPlayed) ...[
                const SizedBox(height: AuraSpace.xs),
                Text('Never played · try it', style: T.body(12.5, weight: FontWeight.w600, color: a.accent)),
              ],
            ]),
          ),
        ),
        for (final (n, tracks) in discs) ...[
          SliverToBoxAdapter(child: discs.length > 1 ? _SectionHead('Disc $n') : const SizedBox(height: AuraSpace.md)),
          SliverList.builder(
            itemCount: tracks.length,
            itemBuilder: (_, i) => _GlassSongRow(
              track: tracks[i],
              number: twoDigits(tracks[i].number > 0 ? tracks[i].number : i + 1),
              subtitle: tracks[i].artist != album.artist ? '${tracks[i].artist} · ${fmtMs(tracks[i].durationMs)}' : fmtMs(tracks[i].durationMs),
              last: i == tracks.length - 1,
              onTap: () => player.playFullAlbum(album, index: album.tracks.indexOf(tracks[i])),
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
      return Scaffold(
        backgroundColor: ref.watch(skinProvider).tone,
        body: const SafeArea(child: Column(children: [ScreenHeader(title: 'Artist'), EmptyState(title: 'Artist not found', message: '')])),
      );
    }
    final a = Aura.of(context);
    final minutesMap = ref.watch(monthListenProvider).value ?? const {};
    final secs = artist.tracks.fold<int>(0, (a, t) => a + (minutesMap[t.id] ?? 0));
    // "#1 this month" = most listened artist by local history.
    final byArtist = <String, int>{};
    for (final t in lib.tracks) {
      byArtist[t.artist] = (byArtist[t.artist] ?? 0) + (minutesMap[t.id] ?? 0);
    }
    final isTop = secs > 0 && byArtist.values.every((v) => v <= secs);
    final albums = lib.albums.where((a) => a.tracks.any((t) => t.artist == name)).toList();
    final newest = albums.isEmpty ? null : ([...albums]..sort((x, y) => y.year.compareTo(x.year))).first;
    final top = [...artist.tracks]..sort((a, b) => b.playCount.compareTo(a.playCount));
    final player = ref.read(playerProvider);
    final size = MediaQuery.sizeOf(context);
    final heroH = math.min(size.width * 1.12, size.height * 0.58);
    final light = !a.isDark;
    final n = artist.tracks.length;
    final badge = isTop ? '★ Your #1 artist this month' : '$n song${n == 1 ? '' : 's'} · ${albums.length} album${albums.length == 1 ? '' : 's'}';
    void play() => player.playList(artist.tracks, from: name);
    void info() => _showArtistInfo(context, ref, name, artist.tracks, albums.length, secs);

    final nameText = Semantics(
      header: true,
      child: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: light ? TextAlign.left : TextAlign.center, style: T.hero(color: Colors.white)),
    );
    final overlay = Padding(
      padding: const EdgeInsets.fromLTRB(AuraSpace.page, 0, AuraSpace.page, AuraSpace.md),
      child: light
          // Crisp Light: name left, red play right (the white-page layout).
          ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _HeroBadge(badge),
              const SizedBox(height: AuraSpace.xs),
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Expanded(child: nameText),
                const SizedBox(width: AuraSpace.sm),
                HeroPlayButton(size: 48, label: 'Play $name', onTap: play),
              ]),
            ])
          // Ambient Glass: centred badge, name and [ i ] ( ▶ ) [ shuffle ].
          : Column(children: [
              _HeroBadge(badge),
              const SizedBox(height: AuraSpace.xs),
              nameText,
              const SizedBox(height: AuraSpace.md),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                GlassCircleButton(icon: LI.info, label: 'About $name', size: 44, iconSize: 20, color: Colors.white, fill: _overArtFill, onTap: info),
                const SizedBox(width: AuraSpace.lg),
                HeroPlayButton(size: 62, label: 'Play $name', onTap: play),
                const SizedBox(width: AuraSpace.lg),
                GlassCircleButton(
                  icon: LI.shuffle,
                  label: 'Shuffle $name',
                  size: 44,
                  iconSize: 18,
                  color: Colors.white,
                  fill: _overArtFill,
                  onTap: () => player.playList(artist.tracks, shuffle: true, from: name),
                ),
              ]),
            ]),
    );

    return _GlassDetail(
      cover: artist.cover,
      actions: [
        (LI.share, 'Share', () => shareTrack(artist.cover)),
        (LI.more, 'Artist options', () => _showArtistMenu(context, ref, name, artist.tracks, info)),
      ],
      slivers: [
        SliverToBoxAdapter(child: _ArtHero(cover: artist.cover, height: heroH, overlay: overlay)),
        if (newest != null)
          SliverToBoxAdapter(child: _FeaturedCard(album: newest, overline: newest.year > 0 ? 'Latest release · ${newest.year}' : 'Featured album')),
        SliverToBoxAdapter(child: _SectionHead('Top Songs', onTap: () => player.playList(top, from: name))),
        SliverList.builder(
          itemCount: math.min(top.length, 5),
          itemBuilder: (_, i) {
            final t = top[i];
            return _GlassSongRow(
              track: t,
              subtitle: [t.album, if (t.year > 0) '${t.year}', if (t.playCount > 0) '${t.playCount} play${t.playCount == 1 ? '' : 's'}'].join(' · '),
              last: i == math.min(top.length, 5) - 1,
              onTap: () => player.playList(top, index: i, from: name),
            );
          },
        ),
        if (albums.isNotEmpty) ...[
          const SliverToBoxAdapter(child: _SectionHead('Albums')),
          SliverToBoxAdapter(child: _AlbumShelf(albums: albums)),
        ],
      ],
    );
  }
}

/// Quick facts from this phone's own listening, plus Artist Radio.
void _showArtistInfo(BuildContext context, WidgetRef ref, String name, List<Track> tracks, int albums, int monthSecs) {
  final plays = tracks.fold<int>(0, (a, t) => a + t.playCount);
  showLulamaSheet<void>(
    context,
    builder: (ctx) {
      final a = Aura.of(ctx);
      Widget fact(String value, String label) => Expanded(
            child: Column(children: [
              Text(value, style: T.display(22, weight: FontWeight.w700, color: a.text)),
              Text(label, textAlign: TextAlign.center, style: T.body(12, color: a.text2)),
            ]),
          );
      return Padding(
        padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.md, AuraSpace.lg, AuraSpace.lg),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.section(color: a.text)),
          const SizedBox(height: AuraSpace.xxs),
          Text('From your listening on this phone.', style: T.body(13, color: a.text2)),
          const SizedBox(height: AuraSpace.md),
          Row(children: [
            fact(fmtCount(monthSecs ~/ 60), 'min this month'),
            fact(fmtCount(plays), 'plays'),
            fact('${tracks.length}', 'songs'),
            fact('$albums', albums == 1 ? 'album' : 'albums'),
          ]),
          const SizedBox(height: AuraSpace.lg),
          LimePill(
            label: 'Start artist radio',
            icon: LI.radio,
            expand: true,
            onTap: () async {
              Navigator.pop(ctx);
              final msg = await startRadio(ref, RadioSeed.artist(name));
              if (context.mounted) showToast(context, msg);
            },
          ),
        ]),
      );
    },
  );
}

void _showArtistMenu(BuildContext context, WidgetRef ref, String name, List<Track> tracks, VoidCallback info) {
  final player = ref.read(playerProvider);
  showLulamaSheet<void>(
    context,
    builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [
      const SizedBox(height: AuraSpace.sm),
      SheetAction(
        icon: LI.shuffle,
        label: 'Shuffle all',
        onTap: () {
          Navigator.pop(ctx);
          player.playList(tracks, shuffle: true, from: name);
        },
      ),
      SheetAction(
        icon: LI.radio,
        label: 'Start artist radio',
        onTap: () async {
          Navigator.pop(ctx);
          final msg = await startRadio(ref, RadioSeed.artist(name));
          if (context.mounted) showToast(context, msg);
        },
      ),
      SheetAction(
        icon: LI.playlists,
        label: 'Add all to a playlist',
        onTap: () {
          Navigator.pop(ctx);
          pickPlaylistFor(context, ref, [for (final t in tracks) t.id]);
        },
      ),
      SheetAction(
        icon: LI.info,
        label: 'Listening facts',
        onTap: () {
          Navigator.pop(ctx);
          info();
        },
      ),
      const SizedBox(height: AuraSpace.md),
    ]),
  );
}
