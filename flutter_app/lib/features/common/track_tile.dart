import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../audio/player_controller.dart';
import '../../audio/radio_controller.dart';
import '../../core/logic/radio.dart';
import '../../core/theme/icons.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/duration_format.dart';
import '../../core/widgets/artwork.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass.dart';
import '../../data/models/track.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/repositories/settings_repository.dart';

const trackRowExtent = 58.0;

/// Library row: art 44 · title · artist · album · duration · ⋯ (7.9).
class TrackTile extends ConsumerWidget {
  const TrackTile({
    super.key,
    required this.track,
    required this.onTap,
    this.subtitle,
    this.leadingNumber,
    this.trailing,
    this.showArt = true,
    this.highlight,
  });

  final Track track;
  final VoidCallback onTap;
  final String? subtitle;
  final String? leadingNumber;
  final Widget? trailing;
  final bool showArt;

  /// Bold + accent number when this row is the playing song.
  final bool? highlight;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playingId = ref.watch(currentTrackProvider.select((t) => t?.id));
    final isCurrent = highlight ?? playingId == track.id;
    final accent = ref.watch(skinProvider.select((s) => s.accent));
    return Semantics(
      button: true,
      label: '${track.title} by ${track.artist}${isCurrent ? ', playing' : ''}',
      child: InkWell(
        onTap: onTap,
        onLongPress: () => showTrackMenu(context, ref, track),
        child: SizedBox(
          height: trackRowExtent,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Row(
              children: [
                if (leadingNumber != null)
                  SizedBox(
                    width: 36,
                    child: Text(leadingNumber!,
                        style: T.body(15, color: isCurrent ? accent : LulamaTokens.text2).copyWith(fontFeatures: T.tabular)),
                  ),
                if (showArt) ...[
                  Artwork(track: track, size: 42, radius: 10),
                  const SizedBox(width: 16),
                ],
                Expanded(
                  child: ExcludeSemantics(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: T.body(17, weight: isCurrent ? FontWeight.w600 : FontWeight.w400)),
                        const SizedBox(height: 2),
                        Text(subtitle ?? '${track.artist} · ${track.album}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: T.body(14, color: LulamaTokens.text2)),
                      ],
                    ),
                  ),
                ),
                trailing ??
                    Text(fmtMs(track.durationMs),
                        style: T.body(14, color: LulamaTokens.text2).copyWith(fontFeatures: T.tabular)),
                IconButton(
                  tooltip: 'More for ${track.title}',
                  onPressed: () => showTrackMenu(context, ref, track),
                  icon: const Icon(LI.more, color: LulamaTokens.text2, size: 20),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> showTrackMenu(BuildContext context, WidgetRef ref, Track t) {
  final h = ref.read(audioHandlerProvider);
  return showLulamaSheet(
    context,
    builder: (ctx) {
      void done(String msg) {
        Navigator.of(ctx).pop();
        showToast(context, msg);
      }

      final liked = ref.read(libraryProvider).byId[t.id]?.liked ?? t.liked;
      return SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              contentPadding: const EdgeInsets.fromLTRB(24, 12, 24, 4),
              leading: Artwork(track: t, size: 48, radius: 12),
              title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(17, weight: FontWeight.w600)),
              subtitle: Text('${t.artist} · ${t.format}', style: T.body(14, color: LulamaTokens.text2)),
            ),
            SheetAction(icon: LI.listPlus, label: 'Play next', onTap: () {
              h.playNextTrack(t);
              done('Plays next');
            }),
            SheetAction(icon: LI.radio, label: 'Start radio', onTap: () async {
              Navigator.of(ctx).pop();
              final msg = await startRadio(ref, RadioSeed.song(t));
              if (context.mounted) showToast(context, msg);
            }),
            SheetAction(icon: LI.user, label: 'Radio for ${t.artist}', onTap: () async {
              Navigator.of(ctx).pop();
              final msg = await startRadio(ref, RadioSeed.artist(t.artist));
              if (context.mounted) showToast(context, msg);
            }),
            SheetAction(icon: LI.listEnd, label: 'Add to queue', onTap: () {
              h.addToQueue(t);
              done('Added to queue');
            }),
            SheetAction(icon: LI.playlists, label: 'Add to playlist', onTap: () {
              Navigator.of(ctx).pop();
              pickPlaylistFor(context, ref, [t.id]);
            }),
            SheetAction(icon: LI.heart, label: liked ? 'Remove from Liked' : 'Like', onTap: () {
              ref.read(libraryProvider.notifier).toggleLike(t.id);
              h.refreshControls();
              done(liked ? 'Removed from Liked' : 'Added to Liked');
            }),
            SheetAction(icon: LI.edit, label: 'Edit tags', onTap: () {
              Navigator.of(ctx).pop();
              editTags(context, ref, t);
            }),
            SheetAction(icon: LI.share, label: 'Share', onTap: () {
              Navigator.of(ctx).pop();
              final path = t.path;
              if (path != null && !path.startsWith('content:')) {
                SharePlus.instance.share(ShareParams(files: [XFile(path)], text: '${t.title} — ${t.artist}'));
              } else {
                SharePlus.instance.share(ShareParams(text: 'Listening to ${t.title} by ${t.artist}'));
              }
            }),
            SheetAction(icon: LI.disc, label: 'Go to album', onTap: () {
              Navigator.of(ctx).pop();
              context.push('/album/${t.albumId}');
            }),
            SheetAction(icon: LI.user, label: 'Go to artist', onTap: () {
              Navigator.of(ctx).pop();
              context.push('/artist/${Uri.encodeComponent(t.artist)}');
            }),
            const SizedBox(height: 8),
          ],
        ),
      );
    },
  );
}

/// Choose an existing playlist or create a new one with [ids].
Future<void> pickPlaylistFor(BuildContext context, WidgetRef ref, List<int> ids) async {
  final pls = ref.read(playlistsProvider);
  await showLulamaSheet(
    context,
    builder: (ctx) => ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.symmetric(vertical: 12),
      children: [
        Padding(padding: const EdgeInsets.fromLTRB(24, 8, 24, 8), child: Text('Add to playlist', style: T.display(22))),
        SheetAction(
          icon: LI.plus,
          label: 'New playlist',
          onTap: () async {
            Navigator.of(ctx).pop();
            final name = await promptText(context, title: 'New playlist', hint: 'Name', action: 'Create', maxLength: 40);
            if (name == null) return;
            await ref.read(playlistsProvider.notifier).create(name, ids);
            if (context.mounted) showToast(context, 'Playlist created');
          },
        ),
        for (final p in pls)
          SheetAction(
            icon: LI.playlists,
            label: p.name,
            onTap: () {
              ref.read(playlistsProvider.notifier).add(p.id, ids);
              Navigator.of(ctx).pop();
              showToast(context, 'Added to ${p.name}');
            },
          ),
      ],
    ),
  );
}

/// Tag editing. Edits are stored in LULAMA's library (the file is unchanged).
Future<void> editTags(BuildContext context, WidgetRef ref, Track t) async {
  final title = TextEditingController(text: t.title);
  final artist = TextEditingController(text: t.artist);
  final album = TextEditingController(text: t.album);
  await showLulamaSheet(
    context,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Edit tags', style: T.display(22)),
          const SizedBox(height: 6),
          Text('Changes show everywhere in LULAMA. The audio file itself is not modified.',
              style: T.body(13, color: LulamaTokens.text2)),
          const SizedBox(height: 16),
          SectionLabel('Title', padding: const EdgeInsets.only(bottom: 8)),
          GlassField(controller: title),
          SectionLabel('Artist', padding: const EdgeInsets.only(top: 14, bottom: 8)),
          GlassField(controller: artist),
          SectionLabel('Album', padding: const EdgeInsets.only(top: 14, bottom: 8)),
          GlassField(controller: album),
          const SizedBox(height: 20),
          LimePill(
            label: 'Save',
            expand: true,
            onTap: () async {
              await ref.read(libraryProvider.notifier).editTags(
                    t.id,
                    title: title.text.trim().isEmpty ? t.title : title.text.trim(),
                    artist: artist.text.trim().isEmpty ? t.artist : artist.text.trim(),
                    album: album.text.trim().isEmpty ? t.album : album.text.trim(),
                  );
              ref.read(audioHandlerProvider).refreshTracks(ref.read(libraryProvider).byId);
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
          ),
        ],
      ),
    ),
  );
}
