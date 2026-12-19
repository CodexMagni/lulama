import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/aura.dart';
import '../../audio/player_controller.dart';
import '../../core/logic/album_insights.dart';
import '../../core/logic/rediscover.dart';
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
import 'roulette_wheel.dart';

/// Discover: find your own music again. Listening Roulette at the top, then
/// rule-based lists built from your plays, likes, dates and tags.
class DiscoverScreen extends ConsumerStatefulWidget {
  const DiscoverScreen({super.key});

  @override
  ConsumerState<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends ConsumerState<DiscoverScreen> {
  final _wheel = GlobalKey<RouletteWheelState>();
  final _rng = math.Random();
  RouletteResult? _result;
  bool _spinning = false;

  Future<void> _spin(List<RouletteSlice> slices) async {
    if (_spinning || slices.isEmpty) return;
    final lib = ref.read(libraryProvider);
    setState(() {
      _spinning = true;
      _result = null;
    });
    final i = _rng.nextInt(slices.length);
    final result = spinSlice(slices[i], lib.tracks, lib.albums, rng: _rng);
    await _wheel.currentState?.spinTo(i, _rng);
    if (!mounted) return;
    setState(() {
      _spinning = false;
      _result = result;
    });
  }

  void _play(RouletteResult r) {
    final player = ref.read(playerProvider);
    if (r.album != null) {
      player.playFullAlbum(r.album!);
    } else {
      player.playList(r.tracks);
    }
    showToast(context, 'Playing ${r.title}');
  }

  @override
  Widget build(BuildContext context) {
    final lib = ref.watch(libraryProvider);
    final skin = ref.watch(skinProvider);
    final slices = availableSlices(lib.tracks, lib.albums);
    final gems = forgottenGems(lib.tracks);
    final hidden = hiddenFavourites(lib.tracks);
    final cuts = deepCuts(lib.tracks);
    final toFinish = albumsToFinish(lib.albums).take(12).toList();
    final decades = byDecade(lib.tracks);
    final genres = byGenre(lib.tracks);
    final width = MediaQuery.sizeOf(context).width;

    return Scaffold(
      backgroundColor: skin.tone,
      body: AtmosphereBackground(
        light: const Alignment(0, -0.25),
        useArtwork: false,
        fadeStop: 0.4,
        child: SafeArea(
          bottom: false,
          child: CustomScrollView(slivers: [
            SliverToBoxAdapter(child: ScreenHeader(title: 'Discover', onLeading: () => context.pop())),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.sm, AuraSpace.lg, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Semantics(header: true, child: Text('Discover', style: T.display(30, weight: FontWeight.w700))),
                  const SizedBox(height: AuraSpace.xxs),
                  Text('Find your own music again · all on this phone', style: T.body(14, color: Aura.of(context).text2)),
                ]),
              ),
            ),
            if (lib.isEmpty)
              const SliverToBoxAdapter(
                child: EmptyState(title: 'No music yet', message: 'Scan your phone or import files, then come back to discover.'),
              )
            else ...[
              // ── Listening Roulette ──
              const SliverToBoxAdapter(child: SectionLabel('Listening Roulette', padding: EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.lg, AuraSpace.lg, AuraSpace.sm))),
              SliverToBoxAdapter(
                child: Center(
                  child: RouletteWheel(
                    key: _wheel,
                    slices: slices,
                    accent: skin.accent,
                    glow: skin.glow,
                    size: math.min(width - 88, 300),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.md, AuraSpace.lg, 0),
                  child: AnimatedSwitcher(
                    duration: LulamaTokens.ui,
                    child: _result == null
                        ? LimePill(
                            key: const ValueKey('spin'),
                            label: _spinning ? 'Spinning…' : 'Spin the wheel',
                            icon: LI.refresh,
                            expand: true,
                            height: 46,
                            onTap: _spinning ? null : () => _spin(slices),
                          )
                        : _ResultCard(
                            key: ValueKey(_result),
                            result: _result!,
                            onPlay: () => _play(_result!),
                            onSpin: () => _spin(slices),
                          ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.sm, AuraSpace.lg, 0),
                  child: GlassPill(
                    label: 'Random treasure · play any song',
                    icon: LI.sparkles,
                    expand: true,
                    height: 42,
                    fontSize: 14,
                    onTap: () {
                      final r = spinSlice(RouletteSlice.randomSong, lib.tracks, lib.albums, rng: _rng);
                      if (r != null) _play(r);
                    },
                  ),
                ),
              ),

              // ── Lists ──
              const SliverToBoxAdapter(child: SectionLabel('Rediscover', padding: EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.xl, AuraSpace.lg, AuraSpace.xs))),
              SliverToBoxAdapter(
                child: _ListRow(
                  icon: LI.clock,
                  title: 'Forgotten gems',
                  about: "Songs you loved but haven't played in 90 days",
                  tracks: gems,
                  kind: 'forgotten',
                ),
              ),
              SliverToBoxAdapter(
                child: _ListRow(
                  icon: LI.heart,
                  title: 'Hidden favourites',
                  about: 'Played 5+ times but never liked',
                  tracks: hidden,
                  kind: 'hidden',
                ),
              ),
              SliverToBoxAdapter(
                child: _ListRow(
                  icon: LI.disc,
                  title: 'Deep cuts',
                  about: 'Barely played songs by your top artists',
                  tracks: cuts,
                  kind: 'deepcuts',
                ),
              ),

              if (toFinish.isNotEmpty) ...[
                const SliverToBoxAdapter(child: SectionLabel('Albums to finish', padding: EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.lg, AuraSpace.lg, AuraSpace.sm))),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 178,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
                      itemCount: toFinish.length,
                      separatorBuilder: (_, _) => const SizedBox(width: AuraSpace.sm),
                      itemBuilder: (_, i) => _AlbumToFinish(album: toFinish[i], accent: skin.accent),
                    ),
                  ),
                ),
              ],

              if (decades.length >= 2) ...[
                const SliverToBoxAdapter(child: SectionLabel('Decade explorer', padding: EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.lg, AuraSpace.lg, AuraSpace.sm))),
                SliverToBoxAdapter(
                  child: _Chips(
                    items: [for (final e in decades.entries) (e.key, e.value.length)],
                    onTap: (d) => context.push('/collection/decade?name=${Uri.encodeQueryComponent(d)}'),
                  ),
                ),
              ],
              if (genres.isNotEmpty) ...[
                const SliverToBoxAdapter(child: SectionLabel('Genre journey', padding: EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.lg, AuraSpace.lg, AuraSpace.sm))),
                SliverToBoxAdapter(
                  child: _Chips(
                    items: [for (final e in genres.entries.take(16)) (e.key, e.value.length)],
                    onTap: (g) => context.push('/collection/genre?name=${Uri.encodeQueryComponent(g)}'),
                  ),
                ),
              ],
            ],
            SliverToBoxAdapter(child: SizedBox(height: 40 + MediaQuery.paddingOf(context).bottom)),
          ]),
        ),
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({super.key, required this.result, required this.onPlay, required this.onSpin});
  final RouletteResult result;
  final VoidCallback onPlay;
  final VoidCallback onSpin;

  @override
  Widget build(BuildContext context) => Glass(
        blur: false,
        padding: const EdgeInsets.all(AuraSpace.md),
        child: Row(children: [
          if (result.tracks.isNotEmpty) Artwork(track: result.album?.cover ?? result.tracks.first, size: 56, radius: 10),
          const SizedBox(width: AuraSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(result.slice.label.toUpperCase(), style: T.label(color: Aura.of(context).text2)),
              const SizedBox(height: AuraSpace.xxs),
              Text(result.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(16, weight: FontWeight.w600)),
              Text(result.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(12, color: Aura.of(context).text2)),
            ]),
          ),
          GlassButton(icon: LI.refresh, label: 'Spin again', size: 40, blur: false, onTap: onSpin),
          const SizedBox(width: AuraSpace.xs),
          GlassButton(icon: LI.play, label: 'Play ${result.title}', size: 44, active: true, onTap: onPlay),
        ]),
      );
}

class _ListRow extends ConsumerWidget {
  const _ListRow({required this.icon, required this.title, required this.about, required this.tracks, required this.kind});
  final IconData icon;
  final String title;
  final String about;
  final List<Track> tracks;
  final String kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final empty = tracks.isEmpty;
    return InkWell(
      onTap: empty ? null : () => context.push('/collection/$kind'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg, vertical: AuraSpace.sm),
        child: Row(children: [
          if (empty)
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(AuraRadius.small)),
              child: Icon(icon, color: Aura.of(context).text2, size: 20),
            )
          else
            Artwork(track: tracks.first, size: 48, radius: 10),
          const SizedBox(width: AuraSpace.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: T.body(15, weight: FontWeight.w600, color: empty ? Aura.of(context).text2 : Colors.white)),
              Text(empty ? '$about · nothing yet' : about, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(12, color: Aura.of(context).text2)),
            ]),
          ),
          if (!empty) ...[
            Text(fmtCount(tracks.length), style: T.body(13, color: Aura.of(context).text2)),
            const SizedBox(width: AuraSpace.xxs),
            IconButton(
              tooltip: 'Play $title',
              onPressed: () => ref.read(playerProvider).playList(tracks, from: title),
              icon: Icon(LI.play, size: 20, color: ref.watch(skinProvider.select((s) => s.accent))),
            ),
          ],
        ]),
      ),
    );
  }
}

class _AlbumToFinish extends StatelessWidget {
  const _AlbumToFinish({required this.album, required this.accent});
  final Album album;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final done = albumCompletion(album);
    return Pressable(
      onTap: () => context.push('/album/${album.id}'),
      semanticLabel: '${album.title}, ${(done * 100).round()} percent heard',
      child: SizedBox(
        width: 120,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Artwork(track: album.cover, size: 120, radius: 12, cacheSize: 300),
          const SizedBox(height: AuraSpace.xs),
          ClipRRect(
            borderRadius: BorderRadius.circular(AuraRadius.small),
            child: LinearProgressIndicator(value: done, minHeight: 3, color: accent, backgroundColor: Colors.white12),
          ),
          const SizedBox(height: AuraSpace.xxs),
          Text(album.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(13, weight: FontWeight.w600)),
          Text('${(done * 100).round()}% heard', style: T.body(11, color: Aura.of(context).text2)),
        ]),
      ),
    );
  }
}

class _Chips extends StatelessWidget {
  const _Chips({required this.items, required this.onTap});
  final List<(String, int)> items;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
        child: Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (name, n) in items) GlassPill(label: '$name · $n', height: 34, fontSize: 13, onTap: () => onTap(name)),
        ]),
      );
}
