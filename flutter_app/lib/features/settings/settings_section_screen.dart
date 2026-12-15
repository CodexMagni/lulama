import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flex_color_picker/flex_color_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/aura.dart';
import '../../core/theme/icons.dart';
import '../../core/theme/motion.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/duration_format.dart';
import '../../core/widgets/atmosphere_background.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass.dart';
import '../../data/repositories/backup_file.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../library/folders_screen.dart';
import '../now_playing/visualiser.dart';
import 'palette_picker.dart';
import 'settings_widgets.dart';

/// The pages behind the Settings hub. The enum name is the route:
/// /settings/appearance, /settings/playback, …
enum SettingsSection {
  appearance('Appearance', LI.palette),
  playback('Playback', LI.play),
  lockMode('Lock Mode', LI.lock),
  notification('Notification & lock screen', LI.bell),
  widgets('Home screen widgets', LI.phone),
  library('Music library', LI.music),
  backup('Backup', LI.download);

  const SettingsSection(this.title, this.icon);
  final String title;
  final IconData icon;

  String get path => '/settings/$name';

  static SettingsSection fromName(String? name) =>
      values.firstWhere((s) => s.name == name, orElse: () => SettingsSection.appearance);
}

class SettingsSectionScreen extends ConsumerWidget {
  const SettingsSectionScreen({super.key, required this.section});
  final SettingsSection section;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tone = ref.watch(skinProvider.select((s) => s.tone));
    return Scaffold(
      backgroundColor: tone,
      body: AtmosphereBackground(
        light: Alignment.topRight,
        useArtwork: false,
        fadeStop: 0.3,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.only(bottom: AuraSpace.xl),
            children: [
              ScreenHeader(title: section.title),
              const SizedBox(height: AuraSpace.xs),
              ...switch (section) {
                SettingsSection.appearance => _appearance(context, ref),
                SettingsSection.playback => _playback(context, ref),
                SettingsSection.lockMode => _lockMode(context, ref),
                SettingsSection.notification => _notification(context, ref),
                SettingsSection.widgets => _widgets(context, ref),
                SettingsSection.library => _library(context, ref),
                SettingsSection.backup => _backup(context, ref),
              },
            ],
          ),
        ),
      ),
    );
  }
}

void _set(WidgetRef ref, AppSettings Function(AppSettings) f) => ref.read(settingsProvider.notifier).update(f);

// ── Appearance ─────────────────────────────────────────────────────────────

List<Widget> _appearance(BuildContext context, WidgetRef ref) {
  final s = ref.watch(settingsProvider);
  return [
    SettingsCard(children: [
      SettingsRow(icon: LI.palette, title: 'Design Studio', subtitle: 'Player style, buttons and navigation', onTap: () => context.push('/design')),
      SettingsRow(
        icon: LI.sparkles,
        title: 'Motion Studio',
        subtitle: s.motion.reduce ? 'Reduced' : s.motion.style.label,
        onTap: () => context.push('/motion'),
      ),
      const PalettePicker(),
      SettingsToggle(
        title: 'Colour from artwork',
        subtitle: 'Screens take their colours from the song that is playing. Off: the colours picked above.',
        value: s.colourFromArtwork,
        onChanged: (v) => _set(ref, (x) => x.copyWith(colourFromArtwork: v)),
      ),
    ]),
    const SectionLabel('Performance'),
    SettingsCard(children: [
      SettingsToggle(
        title: 'Reduce effects',
        subtitle: 'No blur and fewer animations. Smoother on older phones and saves battery. Music is not affected.',
        value: s.reduceEffects,
        onChanged: (v) => _set(ref, (x) => x.copyWith(reduceEffects: v)),
      ),
      SettingsToggle(
        title: 'Automatically with Battery Saver',
        subtitle: 'Reduces effects whenever Battery Saver is on',
        value: s.reduceEffectsWithSaver,
        onChanged: (v) => _set(ref, (x) => x.copyWith(reduceEffectsWithSaver: v)),
      ),
    ]),
    const SectionLabel('Size'),
    SettingsCard(children: [
      SettingsChoices<double>(
        title: 'Text and tile size',
        options: const [('Small', 0.9), ('Default', 1.0), ('Large', 1.1)],
        selected: s.displayScale,
        onPick: (v) => _set(ref, (x) => x.copyWith(displayScale: v)),
      ),
    ]),
  ];
}

// ── Playback ───────────────────────────────────────────────────────────────

List<Widget> _playback(BuildContext context, WidgetRef ref) {
  final s = ref.watch(settingsProvider);
  return [
    SettingsCard(children: [
      SettingsChoices<int>(
        title: 'Crossfade',
        subtitle: s.crossfadeSeconds == 0
            ? 'Off. Songs still play gaplessly, so live albums and DJ mixes flow with no pause.'
            : 'Songs overlap by ${s.crossfadeSeconds} s. Very short tracks and Repeat one play gaplessly instead.',
        options: const [('Off', 0), ('2 s', 2), ('4 s', 4), ('6 s', 6), ('8 s', 8), ('12 s', 12)],
        selected: s.crossfadeSeconds,
        onPick: (v) => _set(ref, (x) => x.copyWith(crossfadeSeconds: v)),
      ),
      SettingsChoices<int>(
        title: 'Hold to seek',
        subtitle: 'How far each step jumps while you hold back or next',
        options: const [('5 s', 5), ('10 s', 10), ('15 s', 15)],
        selected: s.holdSeekStep,
        onPick: (v) => _set(ref, (x) => x.copyWith(holdSeekStep: v)),
      ),
      SettingsChoices<String>(
        title: 'Visualiser',
        subtitle: 'On Now Playing. It moves with playback but does not hear the sound: that would need the microphone, which LULAMA never asks for. Stops when paused.',
        options: [for (final v in VisualiserStyle.values) (v.label, v.name)],
        selected: VisualiserStyle.fromName(s.visualiser).name,
        onPick: (v) => _set(ref, (x) => x.copyWith(visualiser: v)),
      ),
      SettingsToggle(
        title: 'Even out loudness',
        subtitle: 'Turns loud songs down using their ReplayGain tags. Songs without tags play as they are.',
        value: s.normalise,
        onChanged: (v) => _set(ref, (x) => x.copyWith(normalise: v)),
      ),
      SettingsToggle(
        title: 'Resume long tracks',
        subtitle: 'Mixes, audiobooks and podcasts of 20 minutes or more start where you stopped. Off: every song starts from the beginning.',
        value: s.resumeLongTracks,
        onChanged: (v) => _set(ref, (x) => x.copyWith(resumeLongTracks: v)),
      ),
    ]),
  ];
}

// ── Lock Mode ──────────────────────────────────────────────────────────────

List<Widget> _lockMode(BuildContext context, WidgetRef ref) {
  final s = ref.watch(settingsProvider);
  return [
    SettingsCard(children: [
      SettingsRow(icon: LI.lock, title: 'Open Lock Mode', onTap: () => context.push('/lock')),
    ]),
    const SectionLabel('Options'),
    SettingsCard(children: [
      SettingsToggle(
        title: 'Keep the screen on',
        value: s.lockKeepAwake,
        onChanged: (v) => _set(ref, (x) => x.copyWith(lockKeepAwake: v)),
      ),
      if (Platform.isAndroid)
        SettingsToggle(
          title: 'Open when charging',
          subtitle: 'Starts when you plug in, if a song is loaded and LULAMA is running',
          value: s.lockOnCharge,
          onChanged: (v) => _set(ref, (x) => x.copyWith(lockOnCharge: v)),
        ),
      SettingsToggle(
        title: 'Lock the tile buttons too',
        value: s.lockTileButtonsLocked,
        onChanged: (v) => _set(ref, (x) => x.copyWith(lockTileButtonsLocked: v)),
      ),
    ]),
  ];
}

// ── Notification & lock screen ─────────────────────────────────────────────

List<Widget> _notification(BuildContext context, WidgetRef ref) {
  final s = ref.watch(settingsProvider);
  return [
    SettingsCard(children: [
      SettingsChoices<String>(
        title: 'Extra button',
        subtitle: 'Shown with previous, play and next',
        options: const [('Like', 'like'), ('Shuffle', 'shuffle'), ('Repeat', 'repeat'), ('None', 'none')],
        selected: s.notificationExtra,
        onPick: (v) => _set(ref, (x) => x.copyWith(notificationExtra: v)),
      ),
      SettingsToggle(
        title: 'Keep it while paused',
        subtitle: s.notificationKeepWhenPaused
            ? 'The notification stays while music is paused'
            : 'You can swipe the notification away when paused',
        value: s.notificationKeepWhenPaused,
        onChanged: (v) => _set(ref, (x) => x.copyWith(notificationKeepWhenPaused: v)),
      ),
    ]),
    const SettingsNote('"Keep it while paused" takes effect the next time LULAMA starts.'),
    const SectionLabel('Not showing up?'),
    SettingsCard(children: [
      SettingsRow(
        icon: LI.shield,
        title: 'Check permissions',
        subtitle: 'Notifications must be allowed for LULAMA',
        onTap: () => context.push('/permissions'),
      ),
    ]),
  ];
}

// ── Home screen widgets ────────────────────────────────────────────────────

List<Widget> _widgets(BuildContext context, WidgetRef ref) {
  final s = ref.watch(settingsProvider);
  final playlists = ref.watch(playlistsProvider);
  final chosen = playlists.where((pl) => pl.id == s.widgetPlaylistId).firstOrNull;

  Future<void> pickColour(String title, int current, ValueChanged<int> onPick) async {
    var picked = Color(current);
    final ok = await ColorPicker(
      color: picked,
      onColorChanged: (c) => picked = c,
      pickersEnabled: const {ColorPickerType.wheel: true, ColorPickerType.primary: false, ColorPickerType.accent: false},
      showColorCode: true,
      colorCodeHasColor: true,
      enableShadesSelection: false,
      heading: Text(title, style: T.display(20)),
    ).showPickerDialog(context, backgroundColor: s.skin.surface);
    if (ok) onPick(picked.toARGB32());
  }

  Widget swatch(int c) => Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(color: Color(c), shape: BoxShape.circle, border: Border.all(color: Colors.white38)),
      );

  void pickPlaylist() => showLulamaSheet<void>(
        context,
        builder: (ctx) => SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const SizedBox(height: AuraSpace.sm),
            for (final pl in playlists)
              SheetAction(
                icon: pl.id == s.widgetPlaylistId ? LI.check : LI.playlists,
                label: pl.name,
                onTap: () {
                  Navigator.of(ctx).pop();
                  _set(ref, (x) => x.copyWith(widgetPlaylistId: pl.id));
                },
              ),
            const SizedBox(height: AuraSpace.xs),
          ]),
        ),
      );

  return [
    SettingsCard(children: [
      SettingsChoices<String>(
        title: 'Look',
        options: const [
          ('Artwork colours', 'auto'),
          ('Dark', 'dark'),
          ('Light', 'light'),
          ('Clear', 'transparent'),
          ('Custom', 'custom'),
        ],
        selected: s.widgetStyle,
        onPick: (v) => _set(ref, (x) => x.copyWith(widgetStyle: v)),
      ),
      if (s.widgetStyle != 'transparent')
        SettingsSlider(
          title: 'Opacity',
          value: s.widgetOpacity,
          divisions: 20,
          onChanged: (v) => _set(ref, (x) => x.copyWith(widgetOpacity: v)),
        ),
      if (s.widgetStyle == 'custom') ...[
        SettingsRow(
          title: 'Background colour',
          trailing: swatch(s.widgetBg),
          onTap: () => pickColour('Widget background', s.widgetBg, (c) => _set(ref, (x) => x.copyWith(widgetBg: c))),
        ),
        SettingsRow(
          title: 'Button colour',
          trailing: swatch(s.widgetAccent),
          onTap: () => pickColour('Widget buttons', s.widgetAccent, (c) => _set(ref, (x) => x.copyWith(widgetAccent: c))),
        ),
      ],
    ]),
    const SectionLabel('Playlist widget'),
    SettingsCard(children: [
      SettingsRow(
        icon: LI.playlists,
        title: 'Playlist to show',
        subtitle: chosen?.name ?? (playlists.isEmpty ? 'No playlists yet. Make one in Playlists first.' : 'Choose one'),
        onTap: playlists.isEmpty ? null : pickPlaylist,
      ),
    ]),
    const SettingsNote(
      'To add a widget, press and hold an empty spot on your home screen, then tap Widgets, then LULAMA. '
      'There are 7: small, medium, large, artwork, playlist, favourites and play/pause.',
    ),
  ];
}

// ── Music library ──────────────────────────────────────────────────────────

List<Widget> _library(BuildContext context, WidgetRef ref) {
  final s = ref.watch(settingsProvider);
  final lib = ref.watch(libraryProvider);
  final lastScan = s.lastScanAtMs == null
      ? 'Not scanned yet'
      : 'Last scan: ${DateFormat('d MMM HH:mm').format(DateTime.fromMillisecondsSinceEpoch(s.lastScanAtMs!))}';

  Future<void> scan() async {
    var n = await ref.read(libraryProvider.notifier).scan();
    if (n == null && await LibraryNotifier.requestPermission() == ScanPermission.granted) {
      n = await ref.read(libraryProvider.notifier).scan();
    }
    if (context.mounted) showToast(context, n == null ? 'Permission needed to read music' : 'Found ${fmtCount(n)} songs');
  }

  Future<void> import() async {
    final n = await ref.read(libraryProvider.notifier).importFiles();
    if (context.mounted && n > 0) showToast(context, 'Imported $n song${n == 1 ? '' : 's'}');
  }

  return [
    SettingsCard(children: [
      SettingsRow(
        icon: LI.refresh,
        title: 'Scan for new music',
        subtitle: lib.scanning
            ? 'Scanning…'
            : lib.lastNewCount != null
                ? '${lib.lastNewCount} new song${lib.lastNewCount == 1 ? '' : 's'} found'
                : lastScan,
        onTap: lib.scanning ? null : scan,
      ),
      SettingsRow(icon: LI.folder, title: 'Import files', subtitle: 'Copy audio files into LULAMA', onTap: import),
    ]),
    const SectionLabel('What to include'),
    SettingsCard(children: [
      SettingsChoices<int>(
        title: 'Minimum song length',
        subtitle: 'Leaves out shorter files such as voice notes. Scan again after changing it.',
        options: const [('Any', 0), ('20 s', 20), ('60 s', 60)],
        selected: s.minSongSeconds,
        onPick: (v) => _set(ref, (x) => x.copyWith(minSongSeconds: v)),
      ),
    ]),
    const SectionLabel('Folders'),
    const SettingsCard(children: [FolderRulesCard()]),
    const SettingsNote('Hidden folders stay on your phone; their songs just stay out of LULAMA.'),
  ];
}

// ── Backup ─────────────────────────────────────────────────────────────────

List<Widget> _backup(BuildContext context, WidgetRef ref) => [
      SettingsCard(children: [
        SettingsRow(
          icon: LI.upload,
          title: 'Export backup',
          subtitle: 'Save or share a backup file',
          onTap: () => _exportBackup(ref),
        ),
        SettingsRow(
          icon: LI.download,
          title: 'Import backup',
          subtitle: 'Replaces your current settings, playlists, lyrics and listening stats',
          onTap: () => _importBackup(context, ref),
        ),
      ]),
      const SettingsNote('A backup holds your settings, playlists, lyrics, song edits and listening stats. Your music files are not included.'),
    ];

Future<void> _exportBackup(WidgetRef ref) async {
  final data = {
    'lulama_backup': 1,
    'created': DateTime.now().toIso8601String(),
    'settings': ref.read(settingsProvider).toJson(),
    'db': await ref.read(dbProvider).exportBackup(),
  };
  final dir = await getTemporaryDirectory();
  // Earlier exports stay in the app's cache only until the next one.
  for (final old in dir.listSync().whereType<File>().where((f) => p.basename(f.path).startsWith('lulama_backup_'))) {
    try {
      old.deleteSync();
    } catch (_) {}
  }
  final f = File(p.join(dir.path, 'lulama_backup_${DateFormat('yyyyMMdd').format(DateTime.now())}.json'));
  await f.writeAsString(jsonEncode(data));
  await SharePlus.instance.share(ShareParams(files: [XFile(f.path)], subject: 'LULAMA backup'));
}

Future<void> _importBackup(BuildContext context, WidgetRef ref) async {
  final res = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['json']);
  final path = res.isEmpty ? null : res.first.path;
  if (path == null || !context.mounted) return;
  // Read and check the whole file first: nothing changes unless it is a
  // complete backup and the person confirms.
  final ParsedBackup backup;
  try {
    backup = parseBackup(await File(path).readAsString());
  } on FormatException catch (e) {
    if (context.mounted) showToast(context, e.message);
    return;
  } catch (_) {
    if (context.mounted) showToast(context, "That file can't be opened.");
    return;
  }
  if (!context.mounted) return;
  final ok = await confirmRestore(context, backup);
  if (ok != true || !context.mounted) return;
  try {
    await ref.read(dbProvider).importBackup(backup.db);
    ref.read(settingsProvider.notifier).replace(backup.settings.copyWith(onboarded: true));
    await ref.read(libraryProvider.notifier).load();
    await ref.read(playlistsProvider.notifier).reload();
    if (context.mounted) showToast(context, 'Backup restored');
  } catch (_) {
    if (context.mounted) showToast(context, "The backup couldn't be restored. Your data was not changed.");
  }
}

/// "Replace everything with this backup?" with what the file holds.
/// Returns true only when Restore is tapped.
Future<bool?> confirmRestore(BuildContext context, ParsedBackup b) => showLulamaSheet<bool>(
      context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(AuraSpace.lg),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Restore this backup?', style: T.display(22)),
          const SizedBox(height: AuraSpace.xs),
          if (b.created != null)
            Text('Made ${DateFormat.yMMMd().add_Hm().format(b.created!.toLocal())}', style: T.body(14, color: Aura.of(ctx).text2)),
          Text(b.summary, style: T.body(14, color: Aura.of(ctx).text2)),
          const SizedBox(height: AuraSpace.xs),
          Text('It replaces your current settings, playlists, lyrics and listening stats. Your music files are not touched.',
              style: T.body(14, color: Aura.of(ctx).text)),
          const SizedBox(height: AuraSpace.md),
          Row(children: [
            Expanded(child: GlassPill(key: const ValueKey('restore-cancel'), label: 'Cancel', expand: true, height: 52, onTap: () => Navigator.pop(ctx, false))),
            const SizedBox(width: AuraSpace.sm),
            Expanded(child: LimePill(key: const ValueKey('restore-ok'), label: 'Restore', expand: true, onTap: () => Navigator.pop(ctx, true))),
          ]),
        ]),
      ),
    );
