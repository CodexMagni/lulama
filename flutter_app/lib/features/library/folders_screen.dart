import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../audio/player_controller.dart';
import '../../core/logic/folders.dart';
import '../../core/theme/aura.dart';
import '../../core/theme/icons.dart';
import '../../core/widgets/aura_components.dart';
import '../../core/widgets/common.dart';
import '../../data/models/track.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/repositories/settings_repository.dart';

/// Browse music the way it is stored on the phone. Each folder can be
/// played, hidden from LULAMA, or made the only one shown.
class FoldersScreen extends ConsumerWidget {
  const FoldersScreen({super.key, this.path});
  final String? path;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = Aura.of(context);
    final tracks = ref.watch(libraryProvider.select((l) => l.tracks));
    final view = browseFolder(tracks, path);
    final title = path == null ? 'Folders' : view.dir.substring(view.dir.lastIndexOf('/') + 1);
    final all = view.dir.isEmpty ? view.songs : [for (final t in tracks) if (folderOf(t) case final p? when isWithin(p, view.dir)) t];
    return Scaffold(
      backgroundColor: a.background,
      body: SafeArea(
        child: CustomScrollView(slivers: [
          SliverToBoxAdapter(
            child: ScreenHeader(
              title: title,
              trailing: all.isEmpty
                  ? null
                  : AuraIconButton(
                      icon: LI.play,
                      label: 'Play everything in $title',
                      filled: true,
                      onTap: () => ref.read(playerProvider).playList(all, from: title),
                    ),
            ),
          ),
          if (view.dir.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AuraSpace.page, 0, AuraSpace.page, AuraSpace.xs),
                child: Text(view.dir, maxLines: 2, overflow: TextOverflow.ellipsis, style: AuraType.caption.copyWith(color: a.text2)),
              ),
            ),
          if (view.folders.isEmpty && view.songs.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: AuraEmptyState(
                icon: LI.folder,
                title: 'No folders to show',
                message: 'Your phone did not give file locations for these songs, or every folder is hidden. Check Settings > Your library.',
              ),
            ),
          SliverList.builder(
            itemCount: view.folders.length,
            itemBuilder: (_, i) {
              final f = view.folders[i];
              return _FolderRow(entry: f, onTap: () => context.push('/folders?path=${Uri.encodeComponent(f.path)}'));
            },
          ),
          if (view.songs.isNotEmpty) ...[
            SliverToBoxAdapter(child: AuraSectionHeader('Songs here', subtitle: '${view.songs.length} in this folder')),
            SliverList.builder(
              itemCount: view.songs.length,
              itemBuilder: (_, i) => AuraSongRow(
                track: view.songs[i],
                onTap: () => ref.read(playerProvider).playList(view.songs, index: i, from: title),
              ),
            ),
          ],
          const SliverToBoxAdapter(child: SizedBox(height: AuraSpace.xxl)),
        ]),
      ),
    );
  }
}

class _FolderRow extends ConsumerWidget {
  const _FolderRow({required this.entry, required this.onTap});
  final FolderEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = Aura.of(context);
    return Semantics(
      container: true,
      button: true,
      label: 'Folder ${entry.name}, ${entry.songs} songs',
      onTap: onTap,
      explicitChildNodes: true,
      child: InkWell(
        onTap: onTap,
        onLongPress: () => showFolderActions(context, ref, entry.path),
        child: SizedBox(
          height: AuraSongRow.height,
          child: Padding(
            padding: const EdgeInsets.only(left: AuraSpace.page, right: AuraSpace.xs),
            child: Row(children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(color: a.card, borderRadius: BorderRadius.circular(AuraRadius.small)),
                child: Icon(LI.folder, color: a.accent, size: AuraIcon.large),
              ),
              const SizedBox(width: AuraSpace.md),
              Expanded(
                child: ExcludeSemantics(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(entry.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AuraType.body.copyWith(color: a.text, fontWeight: FontWeight.w500)),
                    Text('${entry.songs} ${entry.songs == 1 ? 'song' : 'songs'}', style: AuraType.caption.copyWith(color: a.text2)),
                  ]),
                ),
              ),
              AuraIconButton(icon: LI.more, label: 'More for folder ${entry.name}', small: true, onTap: () => showFolderActions(context, ref, entry.path)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Play / hide / only-this for one folder.
Future<void> showFolderActions(BuildContext context, WidgetRef ref, String folder) {
  final name = folder.substring(folder.lastIndexOf('/') + 1);
  void set(AppSettings Function(AppSettings) f) => ref.read(settingsProvider.notifier).update(f);
  List<Track> inside() => [for (final t in ref.read(libraryProvider).tracks) if (folderOf(t) case final p? when isWithin(p, folder)) t];
  return showAuraSheet<void>(
    context,
    builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(AuraSpace.page, AuraSpace.md, AuraSpace.page, AuraSpace.xs),
        child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AuraType.title.copyWith(color: Aura.of(ctx).text)),
      ),
      SheetAction(
        icon: LI.play,
        label: 'Play this folder',
        onTap: () {
          Navigator.pop(ctx);
          ref.read(playerProvider).playList(inside(), from: name);
        },
      ),
      SheetAction(
        icon: LI.folderTree,
        label: 'Only show this folder',
        onTap: () {
          Navigator.pop(ctx);
          set((s) => s.copyWith(includedFolders: {...s.includedFolders, folder}.toList()));
          showToast(context, 'Showing only $name and the other folders you picked');
        },
      ),
      SheetAction(
        icon: LI.eyeOff,
        label: 'Hide this folder',
        destructive: true,
        onTap: () {
          Navigator.pop(ctx);
          set((s) => s.copyWith(excludedFolders: {...s.excludedFolders, folder}.toList()));
          showAuraToast(
            context,
            '$name hidden. Files are not deleted.',
            actionLabel: 'Undo',
            onAction: () => set((s) => s.copyWith(excludedFolders: s.excludedFolders.where((f) => f != folder).toList())),
          );
        },
      ),
      const SizedBox(height: AuraSpace.md),
    ]),
  );
}

/// Settings > Your library: the folder rules, each one removable.
class FolderRulesCard extends ConsumerWidget {
  const FolderRulesCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = Aura.of(context);
    final s = ref.watch(settingsProvider);
    void set(AppSettings Function(AppSettings) f) => ref.read(settingsProvider.notifier).update(f);
    Widget rule(String folder, String kind, VoidCallback remove) => ListTile(
          minTileHeight: AuraIcon.target + AuraSpace.xs,
          contentPadding: const EdgeInsets.only(left: AuraSpace.page, right: AuraSpace.xs),
          title: Text(folder.substring(folder.lastIndexOf('/') + 1), style: AuraType.body.copyWith(color: a.text)),
          subtitle: Text('$kind · $folder', maxLines: 1, overflow: TextOverflow.ellipsis, style: AuraType.caption.copyWith(color: a.text2)),
          trailing: AuraIconButton(icon: LI.close, label: 'Remove rule for $folder', small: true, onTap: remove),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ListTile(
        minTileHeight: AuraIcon.target + AuraSpace.xs,
        contentPadding: const EdgeInsets.symmetric(horizontal: AuraSpace.page),
        leading: Icon(LI.folder, color: a.text, size: AuraIcon.large),
        title: Text('Browse folders', style: AuraType.body.copyWith(color: a.text)),
        subtitle: Text(
          s.includedFolders.isEmpty && s.excludedFolders.isEmpty ? 'All folders are shown. Long-press a folder to hide it.' : 'Folder rules below',
          style: AuraType.caption.copyWith(color: a.text2),
        ),
        onTap: () => context.push('/folders'),
      ),
      for (final f in s.includedFolders)
        rule(f, 'Only these', () => set((x) => x.copyWith(includedFolders: x.includedFolders.where((e) => e != f).toList()))),
      for (final f in s.excludedFolders)
        rule(f, 'Hidden', () => set((x) => x.copyWith(excludedFolders: x.excludedFolders.where((e) => e != f).toList()))),
    ]);
  }
}
