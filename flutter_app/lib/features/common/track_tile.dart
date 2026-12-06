import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../audio/player_controller.dart';
import '../../audio/radio_controller.dart';
import '../../core/logic/radio.dart';
import '../../core/theme/aura.dart';
import '../../core/theme/icons.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/artwork.dart';
import '../../core/widgets/aura_components.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass.dart';
import '../../data/models/track.dart';
import '../../data/repositories/library_repository.dart';

/// Height of every song row (the Aura song row).
const trackRowExtent = AuraSongRow.height;

/// A song in any list: the Aura song row, with the song menu on long
/// press and on the ⋯ button, and the playing song highlighted.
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

  /// Overrides "is this the playing song?".
  final bool? highlight;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playingId = ref.watch(currentTrackProvider.select((t) => t?.id));
    final isCurrent = highlight ?? playingId == track.id;
    final a = Aura.of(context);
    return AuraSongRow(
      track: track,
      onTap: onTap,
      onMore: () => showTrackMenu(context, ref, track),
      subtitle: subtitle ?? '${track.artist} · ${track.album}',
      trailing: trailing,
      showArt: showArt,
      playing: isCurrent,
      leading: leadingNumber == null
          ? null
          : SizedBox(
              width: AuraSpace.lg,
              child: Text(leadingNumber!,
                  style: AuraType.caption.copyWith(color: isCurrent ? a.accent : a.text2, fontFeatures: AuraType.tabular)),
            ),
    );
  }
}

/// Opens the phone's share sheet for a song: the file itself when the
/// phone gives a path, otherwise just its name.
void shareTrack(Track t) {
  final path = t.path;
  if (path != null && !path.startsWith('content:')) {
    SharePlus.instance.share(ShareParams(files: [XFile(path)], text: '${t.title} — ${t.artist}'));
  } else {
    SharePlus.instance.share(ShareParams(text: 'Listening to ${t.title} by ${t.artist}'));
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
              contentPadding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.sm, AuraSpace.lg, AuraSpace.xxs),
              leading: Artwork(track: t, size: 48, radius: 12),
              title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(17, weight: FontWeight.w600)),
              subtitle: Text('${t.artist} · ${t.format}', style: T.body(14, color: Aura.of(context).text2)),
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
              shareTrack(t);
            }),
            SheetAction(icon: LI.disc, label: 'Go to album', onTap: () {
              Navigator.of(ctx).pop();
              context.push('/album/${t.albumId}');
            }),
            SheetAction(icon: LI.user, label: 'Go to artist', onTap: () {
              Navigator.of(ctx).pop();
              context.push('/artist/${Uri.encodeComponent(t.artist)}');
            }),
            const SizedBox(height: AuraSpace.xs),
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
      padding: const EdgeInsets.symmetric(vertical: AuraSpace.sm),
      children: [
        Padding(padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.xs, AuraSpace.lg, AuraSpace.xs), child: Text('Add to playlist', style: T.display(22))),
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
      padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.md, AuraSpace.lg, AuraSpace.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Edit tags', style: T.display(22)),
          const SizedBox(height: AuraSpace.xs),
          Text('Changes show everywhere in LULAMA. The audio file itself is not modified.',
              style: T.body(13, color: Aura.of(context).text2)),
          const SizedBox(height: AuraSpace.md),
          SectionLabel('Title', padding: const EdgeInsets.only(bottom: AuraSpace.xs)),
          GlassField(controller: title),
          SectionLabel('Artist', padding: const EdgeInsets.only(top: AuraSpace.md, bottom: AuraSpace.xs)),
          GlassField(controller: artist),
          SectionLabel('Album', padding: const EdgeInsets.only(top: AuraSpace.md, bottom: AuraSpace.xs)),
          GlassField(controller: album),
          const SizedBox(height: AuraSpace.lg),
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
