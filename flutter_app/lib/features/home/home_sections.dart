import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/aura.dart';
import '../../audio/player_controller.dart';
import '../../core/atmosphere/atmosphere_controller.dart';
import '../../core/theme/icons.dart';
import '../../core/theme/motion.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/artwork.dart';
import '../../core/widgets/pressable.dart';
import '../../data/models/track.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/repositories/settings_repository.dart';

// Home building blocks. Every section uses only music on this phone and
// hides itself when it has nothing to show, so Home never looks unfinished.

/// Big, warm greeting: "Hi, name" over a bold question, then the rotating
/// motivational line underneath (quietly).
class HomeHeadline extends StatelessWidget {
  const HomeHeadline({super.key, required this.name, required this.timeGreeting, this.quote});
  final String name;
  final String? timeGreeting;
  final Widget? quote;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.md, AuraSpace.lg, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(timeGreeting == null ? 'Hi, $name' : '$timeGreeting, $name', style: T.body(15, color: LulamaTokens.text2)),
          const SizedBox(height: AuraSpace.xs),
          Semantics(
            header: true,
            child: Text('What are we\nplaying today?', style: T.display(38, weight: FontWeight.w700, height: 1.02)),
          ),
          if (quote != null) ...[const SizedBox(height: AuraSpace.sm), quote!],
        ]),
      );
}

/// Continue listening: the song that's playing (or the last one you heard),
/// lit by its own artwork colours, with live progress and a big play button.
class ContinueListeningCard extends ConsumerWidget {
  const ContinueListeningCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(currentTrackProvider);
    final last = ref.watch(libraryProvider.select((l) {
      Track? best;
      for (final t in l.tracks) {
        if (t.lastPlayedMs != null && (best == null || t.lastPlayedMs! > best.lastPlayedMs!)) best = t;
      }
      return best;
    }));
    final t = current ?? last;
    if (t == null) return const SizedBox.shrink();
    final skin = ref.watch(skinProvider);
    final glow = glowFor(ref.watch(paletteProvider(t)).value);
    final playing = current != null && (ref.watch(playingProvider).value ?? false);

    void play() {
      final player = ref.read(playerProvider);
      if (current != null) {
        player.toggle();
      } else {
        final album = ref.read(libraryProvider).album(t.albumId);
        final list = album?.tracks ?? [t];
        player.playList(list, index: list.indexOf(t).clamp(0, list.length - 1));
      }
    }

    return Pressable(
      onTap: () => current != null ? context.push('/now-playing') : play(),
      scale: 0.985,
      semanticLabel: '${current != null ? 'Now playing' : 'Continue listening'}: ${t.title} by ${t.artist}',
      child: TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: glow),
        duration: Motion.background,
        builder: (_, c, child) => Container(
          height: 116,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AuraRadius.large),
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [(c ?? glow).withValues(alpha: 0.55), skin.surface],
            ),
            border: Border.all(color: LulamaTokens.hairline),
          ),
          child: child,
        ),
        child: Padding(
          padding: const EdgeInsets.all(AuraSpace.sm),
          child: Row(children: [
            Artwork(track: t, size: 92, radius: 20),
            const SizedBox(width: AuraSpace.md),
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(current != null ? 'NOW PLAYING' : 'CONTINUE LISTENING', style: T.label(color: Colors.white70)),
                const SizedBox(height: AuraSpace.xxs),
                Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(17, weight: FontWeight.w600)),
                Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(13, color: LulamaTokens.text2)),
                if (current != null) ...[const SizedBox(height: AuraSpace.sm), const _MiniProgress()],
              ]),
            ),
            const SizedBox(width: AuraSpace.sm),
            Pressable(
              onTap: play,
              semanticLabel: playing ? 'Pause' : 'Play',
              child: Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: skin.accent,
                  boxShadow: [BoxShadow(color: skin.accent.withValues(alpha: 0.5), blurRadius: 22)],
                ),
                child: AnimatedSwitcher(
                  duration: Motion.fast,
                  child: Icon(playing ? LI.pause : LI.play, key: ValueKey(playing), color: skin.onAccent, size: 22, fill: 1),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _MiniProgress extends ConsumerWidget {
  const _MiniProgress();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(progressProvider);
    final accent = ref.watch(skinProvider.select((s) => s.accent));
    return ClipRRect(
      borderRadius: BorderRadius.circular(AuraRadius.small),
      child: LinearProgressIndicator(value: p, minHeight: 3, color: accent, backgroundColor: Colors.white24),
    );
  }
}

/// Four quick ways in: Shuffle all, Favourites, Recently played, All songs.
class QuickActions extends ConsumerWidget {
  const QuickActions({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final skin = ref.watch(skinProvider);
    final accent = skin.accent;
    Widget tile(IconData icon, String label, VoidCallback onTap) => Expanded(
          child: Pressable(
            onTap: onTap,
            semanticLabel: label,
            child: Container(
              height: 84,
              padding: const EdgeInsets.all(AuraSpace.sm),
              decoration: BoxDecoration(
                color: skin.surface,
                borderRadius: BorderRadius.circular(AuraRadius.medium),
                border: Border.all(color: LulamaTokens.hairline),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Icon(icon, size: 18, color: accent),
                Text(label, maxLines: 2, style: T.body(12.5, weight: FontWeight.w500, height: 1.15)),
              ]),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
      child: Row(children: [
        tile(LI.shuffle, 'Shuffle\nall', () {
          final tracks = ref.read(libraryProvider).tracks;
          if (tracks.isNotEmpty) ref.read(playerProvider).playList(tracks, shuffle: true);
        }),
        const SizedBox(width: AuraSpace.xs),
        tile(LI.heart, 'Liked\nsongs', () => context.push('/collection/liked')),
        const SizedBox(width: AuraSpace.xs),
        tile(LI.clock, 'Recently\nplayed', () => context.push('/collection/recent')),
        const SizedBox(width: AuraSpace.xs),
        tile(LI.music, 'All\nsongs', () => context.go('/library?tab=songs')),
      ]),
    );
  }
}

/// Section title with an optional "See all".
class ShelfTitle extends StatelessWidget {
  const ShelfTitle(this.title, {super.key, this.onSeeAll});
  final String title;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.xl, AuraSpace.sm, AuraSpace.sm),
        child: Row(children: [
          Expanded(child: Semantics(header: true, child: Text(title, style: T.display(20, weight: FontWeight.w700)))),
          if (onSeeAll != null)
            TextButton(
              onPressed: onSeeAll,
              child: Text('See all', style: T.body(13, color: LulamaTokens.text2)),
            ),
        ]),
      );
}

/// A sideways shelf of songs. Tap plays the shelf from that song;
/// long-press opens the song's album.
class TrackShelf extends ConsumerWidget {
  const TrackShelf({super.key, required this.title, required this.tracks, this.onSeeAll});
  final String title;
  final List<Track> tracks;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (tracks.isEmpty) return const SizedBox.shrink();
    final shown = tracks.take(15).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ShelfTitle(title, onSeeAll: onSeeAll),
      SizedBox(
        height: 190,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
          itemCount: shown.length,
          separatorBuilder: (_, _) => const SizedBox(width: AuraSpace.sm),
          itemBuilder: (_, i) {
            final t = shown[i];
            return Pressable(
              onTap: () => ref.read(playerProvider).playList(shown, index: i),
              onLongPress: () {
                Motion.thud();
                context.push('/album/${t.albumId}');
              },
              semanticLabel: '${t.title} by ${t.artist}',
              child: SizedBox(
                width: 136,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Artwork(track: t, size: 136, radius: 20, cacheSize: 340),
                  const SizedBox(height: AuraSpace.xs),
                  Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(14, weight: FontWeight.w600)),
                  Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(12, color: LulamaTokens.text2)),
                ]),
              ),
            );
          },
        ),
      ),
    ]);
  }
}

/// Your albums, as large rounded covers.
class AlbumShelf extends ConsumerWidget {
  const AlbumShelf({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final albums = ref.watch(libraryProvider.select((l) => l.albums));
    final liked = ref.watch(likedAlbumsProvider);
    if (albums.length < 2) return const SizedBox.shrink();
    // Favourites first, then most played.
    int plays(Album a) => a.tracks.fold(0, (s, t) => s + t.playCount);
    final sorted = [...albums]..sort((a, b) {
        final f = (liked.contains(b.id) ? 1 : 0) - (liked.contains(a.id) ? 1 : 0);
        return f != 0 ? f : plays(b).compareTo(plays(a));
      });
    final shown = sorted.take(12).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ShelfTitle('Your albums', onSeeAll: () => context.go('/library?tab=albums')),
      SizedBox(
        height: 214,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
          itemCount: shown.length,
          separatorBuilder: (_, _) => const SizedBox(width: AuraSpace.sm),
          itemBuilder: (_, i) {
            final a = shown[i];
            return Pressable(
              onTap: () => context.push('/album/${a.id}'),
              semanticLabel: 'Album ${a.title} by ${a.artist}',
              child: SizedBox(
                width: 158,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Artwork(track: a.cover, size: 158, radius: 24, cacheSize: 400),
                  const SizedBox(height: AuraSpace.xs),
                  Text(a.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(14, weight: FontWeight.w600)),
                  Text(a.year > 0 ? '${a.artist} · ${a.year}' : a.artist,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(12, color: LulamaTokens.text2)),
                ]),
              ),
            );
          },
        ),
      ),
    ]);
  }
}

/// Your artists, as round portraits (their first song's artwork).
class ArtistShelf extends ConsumerWidget {
  const ArtistShelf({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final artists = ref.watch(libraryProvider.select((l) => l.artists));
    if (artists.length < 2) return const SizedBox.shrink();
    final shown = ([...artists]..sort((a, b) => b.plays.compareTo(a.plays))).where((a) => a.name != 'Unknown artist').take(14).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ShelfTitle('Your artists', onSeeAll: () => context.go('/library?tab=artists')),
      SizedBox(
        height: 132,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
          itemCount: shown.length,
          separatorBuilder: (_, _) => const SizedBox(width: AuraSpace.md),
          itemBuilder: (_, i) {
            final a = shown[i];
            return Pressable(
              onTap: () => context.push('/artist/${Uri.encodeComponent(a.name)}'),
              semanticLabel: 'Artist ${a.name}',
              child: SizedBox(
                width: 92,
                child: Column(children: [
                  Artwork(track: a.cover, size: 92, circle: true, cacheSize: 230),
                  const SizedBox(height: AuraSpace.xs),
                  Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: T.body(12.5, weight: FontWeight.w500)),
                ]),
              ),
            );
          },
        ),
      ),
    ]);
  }
}

/// Shown on Home when the library is empty: a calm invitation to scan.
class EmptyLibraryHero extends ConsumerWidget {
  const EmptyLibraryHero({super.key, required this.onScan, required this.onImport, required this.accent});
  final VoidCallback onScan;
  final VoidCallback onImport;
  final Color accent;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
        padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.xl, AuraSpace.lg, 0),
        child: Container(
          padding: const EdgeInsets.all(AuraSpace.lg),
          decoration: BoxDecoration(
            color: ref.watch(skinProvider).surface,
            borderRadius: BorderRadius.circular(AuraRadius.large),
            border: Border.all(color: LulamaTokens.hairline),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accent.withValues(alpha: 0.15),
                boxShadow: [BoxShadow(color: accent.withValues(alpha: 0.35), blurRadius: 30)],
              ),
              child: Icon(LI.music, color: accent),
            ),
            const SizedBox(height: AuraSpace.md),
            Text('Your music lives here', style: T.display(22, weight: FontWeight.w700)),
            const SizedBox(height: AuraSpace.xs),
            Text('LULAMA plays the songs already on your phone. Nothing leaves your device.',
                style: T.body(14, color: LulamaTokens.text2, height: 1.4)),
            const SizedBox(height: AuraSpace.md),
            Row(children: [
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: accent, minimumSize: const Size.fromHeight(46)),
                  onPressed: onScan,
                  child: Text('Find my music', style: T.body(15, weight: FontWeight.w600, color: ref.watch(skinProvider).onAccent)),
                ),
              ),
              const SizedBox(width: AuraSpace.sm),
              TextButton(onPressed: onImport, child: Text('Import files', style: T.body(14, color: Colors.white))),
            ]),
          ]),
        ),
      );
}
