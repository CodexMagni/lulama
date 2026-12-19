import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/aura.dart';
import '../../audio/player_controller.dart';
import '../../core/atmosphere/atmosphere_controller.dart';
import '../../core/theme/icons.dart';
import '../../core/theme/motion.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/artwork.dart';
import '../../core/widgets/aura_components.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/pressable.dart';
import '../../data/models/track.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/repositories/settings_repository.dart';
import 'home_controllers.dart';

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
          Text(
            timeGreeting == null ? 'Hi, $name' : '$timeGreeting, $name',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: T.body(15, weight: FontWeight.w500, color: Aura.of(context).text2),
          ),
          const SizedBox(height: AuraSpace.xxs),
          Semantics(
            header: true,
            child: Text('What are we playing today?', style: T.hero(color: Aura.of(context).text)),
          ),
          if (quote != null) ...[const SizedBox(height: AuraSpace.sm), quote!],
        ]),
      );
}

/// Round profile button with your initial on a violet-to-peach disc. Opens
/// Identity Studio.
class ProfileOrb extends StatelessWidget {
  const ProfileOrb({super.key, required this.name, required this.onTap});
  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final a = Aura.of(context);
    final initial = name.trim().isEmpty ? '?' : name.trim().characters.first.toUpperCase();
    return Pressable(
      onTap: onTap,
      semanticLabel: 'Your profile, Identity Studio',
      child: SizedBox.square(
        dimension: AuraIcon.target,
        child: Center(
          child: Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [a.tint, a.warm ?? a.accent]),
              border: Border.all(color: a.primary.withValues(alpha: 0.6), width: 1.5),
            ),
            child: ExcludeSemantics(
              child: Text(initial, style: a.editorial ? AuraType.editorial(20).copyWith(color: avatarInk(a), fontStyle: FontStyle.normal, fontWeight: FontWeight.w600) : T.body(19, weight: FontWeight.w700, color: avatarInk(a))),
            ),
          ),
        ),
      ),
    );
  }
}

/// The search bar on Home: tap to search; the mic opens Voice control and
/// the sliders open the equaliser.
class HomeSearchBar extends StatelessWidget {
  const HomeSearchBar({super.key});

  @override
  Widget build(BuildContext context) {
    final a = Aura.of(context);
    // The search area and the mic are separate buttons (TalkBack reaches both).
    return Row(children: [
      Expanded(
        child: Glass(
          radius: 999,
          blur: false,
          highlight: false,
          child: SizedBox(
            height: AuraIcon.target + 4,
            child: Row(children: [
              Expanded(
                child: Pressable(
                  onTap: () => context.go('/search'),
                  scale: 0.98,
                  semanticLabel: 'Search songs, artists and lyrics',
                  child: SizedBox.expand(
                    child: Row(children: [
                      const SizedBox(width: AuraSpace.md),
                      Icon(LI.search, size: AuraIcon.small, color: a.text2),
                      const SizedBox(width: AuraSpace.sm),
                      Expanded(
                        child: Text('Search songs, artists, lyrics…', maxLines: 1, overflow: TextOverflow.ellipsis, style: AuraType.body.copyWith(color: a.text2)),
                      ),
                    ]),
                  ),
                ),
              ),
              GlassButton(icon: LI.mic, label: 'Voice control', size: 40, blur: false, onTap: () => context.push('/voice')),
              const SizedBox(width: AuraSpace.xxs + 2),
            ]),
          ),
        ),
      ),
      const SizedBox(width: AuraSpace.xs),
      GlassButton(icon: LI.eq, label: 'Equaliser', size: AuraIcon.target + 4, blur: false, onTap: () => context.push('/sound')),
    ]);
  }
}

/// Recent · Unplayed · Top as a row of pills; the chosen one is cream.
class HomeFilterPills extends StatelessWidget {
  const HomeFilterPills({super.key, required this.tab, required this.onTab});
  final HomeTab tab;
  final ValueChanged<HomeTab> onTab;

  static const labels = {HomeTab.recent: 'Recent', HomeTab.unplayed: 'Unplayed', HomeTab.top: 'Top'};

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
        child: Row(children: [
          for (final e in labels.entries) ...[
            GlassPill(label: e.value, selected: e.key == tab, height: 40, onTap: () => onTab(e.key)),
            const SizedBox(width: AuraSpace.xs),
          ],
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
    final glow = glowFor(ref.watch(paletteProvider(t)).value, fallback: skin.glow);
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
            border: Border.all(color: Aura.of(context).hairline),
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
                Text(current != null ? 'NOW PLAYING' : 'CONTINUE LISTENING', style: T.label(color: Aura.of(context).text2)),
                const SizedBox(height: AuraSpace.xxs),
                Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(17, weight: FontWeight.w600)),
                Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(13, color: Aura.of(context).text2)),
                if (current != null) ...[const SizedBox(height: AuraSpace.xs), const _MiniProgress()],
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
      child: LinearProgressIndicator(value: p, minHeight: 3, color: accent, backgroundColor: Aura.of(context).text.withValues(alpha: 0.18)),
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
                border: Border.all(color: Aura.of(context).hairline),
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
              child: Text('See all', style: T.body(13, color: Aura.of(context).text2)),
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
                  Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(12, color: Aura.of(context).text2)),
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
        height: AuraAlbumCard.heightFor(156, MediaQuery.textScalerOf(context).scale(1)),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AuraSpace.page),
          itemCount: shown.length,
          separatorBuilder: (_, _) => const SizedBox(width: AuraSpace.sm),
          itemBuilder: (_, i) {
            final a = shown[i];
            return AuraAlbumCard(
              cover: a.cover,
              title: a.title,
              subtitle: a.year > 0 ? '${a.artist} · ${a.year}' : a.artist,
              onTap: () => context.push('/album/${a.id}'),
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
        height: AuraArtistCircle.heightFor(92, MediaQuery.textScalerOf(context).scale(1)),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AuraSpace.page),
          itemCount: shown.length,
          separatorBuilder: (_, _) => const SizedBox(width: AuraSpace.md),
          itemBuilder: (_, i) {
            final a = shown[i];
            return AuraArtistCircle(
              cover: a.cover,
              name: a.name,
              onTap: () => context.push('/artist/${Uri.encodeComponent(a.name)}'),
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
            border: Border.all(color: Aura.of(context).hairline),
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
                style: T.body(14, color: Aura.of(context).text2, height: 1.4)),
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
              TextButton(onPressed: onImport, child: Text('Import files', style: T.body(14, color: Aura.of(context).text))),
            ]),
          ]),
        ),
      );
}

/// Ink for the letter on the avatar: whichever of light or dark text reads
/// better on its gradient (dark grey in Monochrome, light in Violet + Peach).
Color avatarInk(AuraColors a) {
  final mid = Color.lerp(a.tint, a.warm ?? a.accent, 0.5)!;
  return contrast(a.text, mid) >= contrast(AuraColors.plumInk, mid) ? a.text : AuraColors.plumInk;
}
