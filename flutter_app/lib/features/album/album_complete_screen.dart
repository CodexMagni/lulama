import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/aura.dart';
import '../../audio/player_controller.dart';
import '../../core/logic/album_insights.dart';
import '../../core/theme/icons.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/duration_format.dart';
import '../../core/widgets/atmosphere_background.dart';
import '../../core/widgets/glass.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/repositories/settings_repository.dart';
import 'vinyl_record.dart';

/// Shown when an album played in full-album mode reaches its end:
/// the artwork, a short summary, and what to do next.
class AlbumCompleteScreen extends ConsumerStatefulWidget {
  const AlbumCompleteScreen({super.key, required this.albumId});
  final int albumId;

  @override
  ConsumerState<AlbumCompleteScreen> createState() => _AlbumCompleteScreenState();
}

class _AlbumCompleteScreenState extends ConsumerState<AlbumCompleteScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _in = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));

  @override
  void initState() {
    super.initState();
    _in.forward();
  }

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final album = ref.watch(libraryProvider.select((l) => l.album(widget.albumId)));
    final liked = ref.watch(likedAlbumsProvider).contains(widget.albumId);
    final skin = ref.watch(skinProvider);
    void close() => Navigator.of(context).maybePop();
    if (album == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => close());
      return const SizedBox.shrink();
    }
    final secs = ref.watch(allTimeListenProvider).value ?? const {};
    final h = albumHistory(album, secs);
    final reduce = MediaQuery.disableAnimationsOf(context);
    final fade = CurvedAnimation(parent: _in, curve: Curves.easeOutCubic);
    final width = MediaQuery.sizeOf(context).width;
    final sleeve = (width - 56) / 1.45;

    return Scaffold(
      backgroundColor: skin.tone,
      body: AtmosphereBackground(
        track: album.cover,
        glowOpacity: 0.85,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AuraSpace.xl, AuraSpace.lg, AuraSpace.xl, AuraSpace.lg),
            child: FadeTransition(
              opacity: reduce ? const AlwaysStoppedAnimation(1) : fade,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('ALBUM COMPLETE', style: T.label(color: skin.accent)),
                const Spacer(),
                Center(child: VinylSleeve(cover: album.cover, spinning: false, size: sleeve)),
                const Spacer(),
                Semantics(
                  header: true,
                  child: Text(album.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.display(28, weight: FontWeight.w700)),
                ),
                const SizedBox(height: AuraSpace.xxs),
                Text([album.artist, if (album.year > 0) '${album.year}'].join(' · '), style: T.body(15, color: LulamaTokens.text2)),
                const SizedBox(height: AuraSpace.md),
                Text(
                  "That's the end of the record · ${album.tracks.length} songs, ${fmtTotalMinutes(album.totalMs)}. "
                  "You've heard ${h.songsHeard} of ${h.totalSongs} songs on it."
                  '${h.favouriteTrack != null ? ' Your favourite so far: ${h.favouriteTrack!.title}.' : ''}',
                  style: T.body(15, height: 1.4),
                ),
                const SizedBox(height: AuraSpace.lg),
                Row(children: [
                  Expanded(
                    child: LimePill(
                      label: 'Play again',
                      icon: LI.repeat,
                      expand: true,
                      onTap: () {
                        ref.read(playerProvider).playFullAlbum(album);
                        close();
                      },
                    ),
                  ),
                  const SizedBox(width: AuraSpace.sm),
                  GlassButton(
                    icon: liked ? Icons.favorite_rounded : LI.heart,
                    label: liked ? 'Remove album from favourites' : 'Add album to favourites',
                    size: 46,
                    active: liked,
                    onTap: () => ref.read(settingsProvider.notifier).toggleAlbumLike(album.id),
                  ),
                ]),
                const SizedBox(height: AuraSpace.sm),
                GlassPill(label: 'Done', expand: true, height: 46, onTap: close),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
