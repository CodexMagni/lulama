import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/aura.dart';
import '../insights/insight_sections.dart';
import '../../audio/player_controller.dart';
import '../../core/atmosphere/atmosphere_controller.dart';
import '../../core/atmosphere/palette_extractor.dart';
import '../../core/logic/discovery.dart';
import '../../core/logic/quotes.dart';
import '../../core/skins/skin_config.dart';
import '../../core/theme/icons.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/duration_format.dart';
import '../../core/widgets/artwork.dart';
import '../../core/widgets/atmosphere_background.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass.dart';
import '../../core/widgets/lulama_logo.dart';
import '../../core/widgets/pressable.dart';
import '../../data/models/track.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../shell/app_shell.dart';
import 'home_controllers.dart';
import '../../core/widgets/entrance.dart';
import 'home_sections.dart';

/// Home (7.3): the Day-09 "Vinyl Arc" layout.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  // The editorial pick card covers "never played"; the carousel opens on
  // what you've been listening to.
  HomeTab _tab = HomeTab.recent;
  int _active = 0;

  @override
  Widget build(BuildContext context) {
    final lib = ref.watch(libraryProvider);
    final cards = ref.watch(homeCardsProvider(_tab));
    final active = cards.isEmpty ? null : cards[math.min(_active, cards.length - 1)];
    final settings = ref.watch(settingsProvider);
    final cardGlow = active == null ? null : glowFor(ref.watch(paletteProvider(active)).value);
    final hasMini = ref.watch(currentTrackProvider.select((t) => t != null));

    return AtmosphereBackground(
      track: active,
      glow: cardGlow,
      imagePath: settings.headerImagePath,
      child: RefreshIndicator(
        color: Aura.of(context).onAccent,
        backgroundColor: Aura.of(context).accent,
        onRefresh: () async => ref.read(quoteProvider.notifier).refresh(),
        child: CustomScrollView(
          slivers: [
            SliverSafeArea(
              bottom: false,
              sliver: SliverToBoxAdapter(child: Entrance(id: 'home-header', child: _Header(settings: settings))),
            ),
            SliverToBoxAdapter(
              child: Entrance(
                id: 'home-greeting',
                index: 1,
                child: HomeHeadline(
                  name: settings.displayName,
                  timeGreeting: settings.timeGreeting ? timeGreeting(DateTime.now()) : null,
                  quote: _Quote(),
                ),
              ),
            ),
            if (lib.loaded && lib.isEmpty)
              SliverToBoxAdapter(
                child: EmptyLibraryHero(
                  accent: settings.skin.accent,
                  onScan: () => _scan(context),
                  onImport: () => ref.read(libraryProvider.notifier).importFiles(),
                ),
              )
            else ...[
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.lg, AuraSpace.lg, 0),
                  child: Entrance(id: 'home-continue', index: 2, child: ContinueListeningCard()),
                ),
              ),
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.only(top: AuraSpace.sm),
                  child: Entrance(id: 'home-quick', index: 3, child: QuickActions()),
                ),
              ),
              const SliverToBoxAdapter(child: Entrance(id: 'home-moods', index: 4, child: MoodShelf())),
              const SliverToBoxAdapter(child: SizedBox(height: AuraSpace.lg)),
              SliverToBoxAdapter(
                child: Entrance(id: 'home-carousel', index: 5, child: _CarouselSection(
                  tab: _tab,
                  cards: cards,
                  active: _active,
                  onTab: (t) => setState(() {
                    _tab = t;
                    _active = 0;
                  }),
                  onActive: (i) => setState(() => _active = i),
                )),
              ),
              const SliverToBoxAdapter(child: OnThisDaySection()),
              SliverToBoxAdapter(
                child: TrackShelf(
                  title: 'Your favourite tracks',
                  tracks: lib.tracks.where((t) => t.liked).toList(),
                  onSeeAll: () => context.push('/collection/liked'),
                ),
              ),
              SliverToBoxAdapter(
                child: TrackShelf(
                  title: 'Recently added',
                  tracks: (lib.tracks.toList()..sort((a, b) => b.dateAddedSec.compareTo(a.dateAddedSec))).take(15).toList(),
                  onSeeAll: () => context.push('/collection/added'),
                ),
              ),
              const SliverToBoxAdapter(child: AlbumShelf()),
              const SliverToBoxAdapter(child: ArtistShelf()),
            ],
            SliverToBoxAdapter(child: SizedBox(height: shellBottomInset(context, hasMini: hasMini))),
          ],
        ),
      ),
    );
  }

  Future<void> _scan(BuildContext context) async {
    final n = await ref.read(libraryProvider.notifier).scan();
    if (!context.mounted) return;
    if (n == null) {
      final p = await LibraryNotifier.requestPermission();
      if (p == ScanPermission.granted) {
        await ref.read(libraryProvider.notifier).scan();
      } else if (context.mounted) {
        showToast(context, 'LULAMA needs permission to read your music');
      }
    }
  }
}

class _Header extends ConsumerWidget {
  const _Header({required this.settings});
  final AppSettings settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
        padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.sm, AuraSpace.md, 0),
        child: Row(
          children: [
            const Expanded(child: Align(alignment: Alignment.centerLeft, child: Wordmark(size: 16, logoHeight: 24))),
            GlassButton(icon: LI.search, label: 'Search', size: 40, onTap: () => context.go('/search')),
            const SizedBox(width: AuraSpace.xs),
            GlassButton(icon: LI.menu, label: 'Quick menu', size: 40, onTap: () => showQuickMenu(context)),
          ],
        ),
      );
}

/// Quick links from the Home menu button.
void showQuickMenu(BuildContext context) => showLulamaSheet(
      context,
      builder: (ctx) {
        void go(String path) {
          Navigator.of(ctx).pop();
          context.push(path);
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: AuraSpace.sm),
            SheetAction(icon: LI.sparkles, label: 'Discover · Listening Roulette', onTap: () => go('/discover')),
            SheetAction(icon: LI.eq, label: 'Equaliser & bass', onTap: () => go('/sound')),
            SheetAction(icon: LI.moon, label: 'Sleep timer', onTap: () => go('/sleep')),
            SheetAction(icon: LI.mic, label: 'Voice control', onTap: () => go('/voice')),
            SheetAction(icon: LI.lock, label: 'Lock Mode', onTap: () => go('/lock')),
            SheetAction(icon: LI.palette, label: 'Design Studio', onTap: () => go('/design')),
            SheetAction(icon: LI.sparkles, label: 'Identity Studio', onTap: () => go('/identity')),
            const SizedBox(height: AuraSpace.xs),
          ],
        );
      },
    );


/// Types itself in, letter by letter, over 400 ms (section 11).
class TypewriterText extends StatelessWidget {
  const TypewriterText(this.text, {super.key, required this.style});
  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.of(context).disableAnimations;
    return Semantics(
      label: text,
      child: ExcludeSemantics(
        child: TweenAnimationBuilder<int>(
          key: ValueKey(text),
          tween: IntTween(begin: reduce ? text.length : 0, end: text.length),
          duration: AuraMotion.slow,
          builder: (_, n, _) => Text.rich(
            TextSpan(children: [
              TextSpan(text: text.substring(0, n)),
              // Invisible remainder keeps the layout from jumping.
              TextSpan(text: text.substring(n), style: const TextStyle(color: Colors.transparent)),
            ]),
            style: style,
          ),
        ),
      ),
    );
  }
}

class _CarouselSection extends ConsumerWidget {
  const _CarouselSection({
    required this.tab,
    required this.cards,
    required this.active,
    required this.onTab,
    required this.onActive,
  });

  final HomeTab tab;
  final List<Track> cards;
  final int active;
  final ValueChanged<HomeTab> onTab;
  final ValueChanged<int> onActive;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final width = MediaQuery.sizeOf(context).width;
    final cardW = math.min(176.0, (width - 76) * 0.54);
    final cardH = cardW * 270 / 220;
    final discovery = ref.watch(discoveryProvider);
    final caption = switch (tab) {
      HomeTab.unplayed => discovery?.pick.label ?? "You haven't played this yet",
      HomeTab.recent => 'Recently played',
      HomeTab.top => 'Your most played',
    };

    return Padding(
      padding: const EdgeInsets.only(top: AuraSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 76, right: AuraSpace.lg),
            child: Row(
              children: [
                Flexible(
                  child: Glass(
                    radius: 999,
                    blur: false,
                    padding: const EdgeInsets.symmetric(horizontal: AuraSpace.md, vertical: AuraSpace.xs),
                    child: Text(caption, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(15, weight: FontWeight.w500)),
                  ),
                ),
                const SizedBox(width: AuraSpace.sm),
                if (tab == HomeTab.unplayed && discovery != null && discovery.pick.mode != DiscoveryMode.empty)
                  _Countdown(nextAt: discovery.nextAt, onSkip: () => ref.read(discoveryProvider.notifier).pickNow()),
              ],
            ),
          ),
          const SizedBox(height: AuraSpace.md),
          SizedBox(
            height: cardH + 20,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _VerticalTabs(tab: tab, onTab: onTab),
                Expanded(
                  child: cards.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.only(right: AuraSpace.lg),
                            child: Text(
                              tab == HomeTab.top
                                  ? 'Play a few songs and your favourites will show up here.'
                                  : 'Nothing here yet.',
                              style: T.body(15, color: Aura.of(context).text2),
                            ),
                          ),
                        )
                      : _Carousel(cards: cards, cardW: cardW, cardH: cardH, active: active, onActive: onActive, tab: tab),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Countdown extends StatelessWidget {
  const _Countdown({required this.nextAt, required this.onSkip});
  final DateTime nextAt;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onSkip,
        semanticLabel: 'Pick another song now',
        child: StreamBuilder<int>(
          stream: Stream.periodic(const Duration(seconds: 1), (i) => i),
          builder: (context, _) {
            final left = nextAt.difference(DateTime.now());
            final s = left.isNegative ? Duration.zero : left;
            return Text('New pick in ${fmtDuration(s)}',
                style: T.body(15, color: Aura.of(context).text2).copyWith(fontFeatures: T.tabular));
          },
        ),
      );
}

class _VerticalTabs extends StatelessWidget {
  const _VerticalTabs({required this.tab, required this.onTab});
  final HomeTab tab;
  final ValueChanged<HomeTab> onTab;

  @override
  Widget build(BuildContext context) {
    Widget item(HomeTab t, String label) => Expanded(
          child: Pressable(
            onTap: () => onTab(t),
            semanticLabel: '$label${t == tab ? ', selected' : ''}',
            child: Center(
              child: RotatedBox(
                quarterTurns: 3,
                child: AnimatedDefaultTextStyle(
                  duration: LulamaTokens.ui,
                  style: t == tab
                      ? T.body(19, weight: FontWeight.w600)
                      : T.body(19, weight: FontWeight.w300, color: Colors.white.withValues(alpha: 0.6)),
                  child: Text(label, maxLines: 1),
                ),
              ),
            ),
          ),
        );
    return SizedBox(
      width: 56,
      child: Column(children: [item(HomeTab.recent, 'Recent'), item(HomeTab.unplayed, 'Unplayed'), item(HomeTab.top, 'Top')]),
    );
  }
}

class _Carousel extends ConsumerStatefulWidget {
  const _Carousel({
    required this.cards,
    required this.cardW,
    required this.cardH,
    required this.active,
    required this.onActive,
    required this.tab,
  });

  final List<Track> cards;
  final double cardW;
  final double cardH;
  final int active;
  final ValueChanged<int> onActive;
  final HomeTab tab;

  @override
  ConsumerState<_Carousel> createState() => _CarouselState();
}

class _CarouselState extends ConsumerState<_Carousel> {
  PageController? _pc;
  double? _fraction;

  @override
  void didUpdateWidget(covariant _Carousel old) {
    super.didUpdateWidget(old);
    if (old.tab != widget.tab && _pc?.hasClients == true) _pc!.jumpToPage(0);
  }

  @override
  void dispose() {
    _pc?.dispose();
    super.dispose();
  }

  void _play(Track t, int index) {
    final lib = ref.read(libraryProvider);
    final player = ref.read(playerProvider);
    if (widget.tab == HomeTab.unplayed) {
      final album = lib.album(t.albumId);
      final list = album?.tracks ?? [t];
      player.playList(list, index: math.max(0, list.indexOf(t)));
    } else {
      player.playList(widget.cards, index: index);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final fraction = ((widget.cardW + 18) / c.maxWidth).clamp(0.3, 1.0);
      if (_pc == null || _fraction != fraction) {
        final page = _pc?.hasClients == true ? _pc!.page?.round() ?? widget.active : widget.active;
        _pc?.dispose();
        _pc = PageController(viewportFraction: fraction, initialPage: page);
        _fraction = fraction;
      }
      return PageView.builder(
        controller: _pc,
        padEnds: false,
        clipBehavior: Clip.none,
        itemCount: widget.cards.length,
        onPageChanged: widget.onActive,
        itemBuilder: (context, i) {
          final t = widget.cards[i];
          return Align(
            alignment: Alignment.topLeft,
            child: HomeCard(
              track: t,
              width: widget.cardW,
              height: widget.cardH,
              active: i == widget.active,
              onPlay: () => _play(t, i),
              onTap: i == widget.active
                  ? () => _play(t, i)
                  : () => _pc!.animateToPage(i, duration: LulamaTokens.ui, curve: LulamaTokens.ease),
            ),
          );
        },
      );
    });
  }
}

/// Art-filled frame card (7.3): solid frame in the song's colour, artwork
/// inside, scrim, centred title, lime play, heart.
class HomeCard extends ConsumerWidget {
  const HomeCard({
    super.key,
    required this.track,
    required this.width,
    required this.height,
    required this.active,
    required this.onPlay,
    required this.onTap,
  });

  final Track track;
  final double width;
  final double height;
  final bool active;
  final VoidCallback onPlay;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final skin = ref.watch(skinProvider);
    final palette = ref.watch(paletteProvider(track)).value ?? peekPalette(track) ?? ArtPalette.fallback;
    final frame = palette.chromatic ? palette.vibrant : skin.glow;
    final liked = ref.watch(libraryProvider.select((l) => l.byId[track.id]?.liked ?? false));
    final glassCard = skin.homeCard == HomeCardStyle.glassCard;
    final r = 30 * skin.cornerScale;

    return Pressable(
      onTap: onTap,
      scale: 0.98,
      semanticLabel: '${track.title} by ${track.artist}${active ? '' : '. Bring forward'}',
      child: AnimatedScale(
        scale: active ? 1 : 0.94,
        duration: LulamaTokens.ui,
        curve: LulamaTokens.ease,
        alignment: Alignment.centerLeft,
        child: TweenAnimationBuilder<Color?>(
          tween: ColorTween(end: frame),
          duration: LulamaTokens.atmosphere,
          builder: (_, c, child) => Container(
            width: width,
            height: height,
            padding: const EdgeInsets.all(AuraSpace.xs),
            decoration: BoxDecoration(
              color: glassCard ? Colors.white.withValues(alpha: 0.1) : c,
              borderRadius: BorderRadius.circular(r),
              border: glassCard ? Border.all(color: LulamaTokens.glassStroke) : null,
              boxShadow: [BoxShadow(color: (c ?? frame).withValues(alpha: 0.35), blurRadius: 40, offset: const Offset(0, 18))],
            ),
            child: child,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(r - 8),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Artwork(track: track, radius: 0, cacheSize: (width * 2.5).round()),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [0.35, 1],
                      colors: [Color(0x00030407), Color(0xD9030407)],
                    ),
                  ),
                ),
                Positioned(
                  left: 14,
                  right: 14,
                  bottom: 60,
                  child: Column(
                    children: [
                      Text(track.title,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: T.display(24, weight: FontWeight.w700)),
                      const SizedBox(height: AuraSpace.xxs),
                      Text(track.artist,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: T.body(17, color: Aura.of(context).text2)),
                    ],
                  ),
                ),
                Positioned(
                  left: 12,
                  bottom: 12,
                  child: Pressable(
                    onTap: onPlay,
                    semanticLabel: 'Play ${track.title}',
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(color: skin.accent, shape: BoxShape.circle),
                      child: Icon(LI.play, color: skin.onAccent, size: 19),
                    ),
                  ),
                ),
                Positioned(
                  right: 6,
                  bottom: 10,
                  child: IconButton(
                    tooltip: liked ? 'Unlike' : 'Like',
                    iconSize: 24,
                    onPressed: () => ref.read(libraryProvider.notifier).toggleLike(track.id),
                    icon: Icon(LI.heart, color: liked ? skin.accent : Colors.white, fill: liked ? 1 : 0),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}


/// The rotating motivational line (changes every few minutes), kept quiet.
class _Quote extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quote = ref.watch(quoteProvider);
    if (quote == null) return const SizedBox.shrink();
    return TypewriterText(quote, style: T.body(14, color: Aura.of(context).text2, height: 1.35));
  }
}
