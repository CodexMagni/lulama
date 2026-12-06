import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../../core/theme/aura.dart';
import '../../audio/player_controller.dart';
import '../../core/atmosphere/atmosphere_controller.dart';
import '../../core/logic/embedded_lyrics.dart';
import '../../core/logic/lrc.dart';
import '../../core/theme/icons.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/duration_format.dart';
import '../../core/widgets/arc_seek_bar.dart';
import '../../core/widgets/artwork.dart';
import '../../core/widgets/atmosphere_background.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass.dart';
import '../../data/models/track.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../now_playing/player_controls.dart';

/// Lyrics for a track (R8: only lyrics inside the song file, .lrc files,
/// saved text, or what you type: never downloaded, never invented).
class LyricsData {
  const LyricsData({required this.raw, required this.source});
  final String raw;
  final String source;
  List<LyricLine> get lines => parseLrc(raw);
  bool get synced => isSyncedLrc(raw);
}

final lyricsProvider = FutureProvider.family<LyricsData?, Track>((ref, t) async {
  final db = ref.read(dbProvider);
  final saved = await db.lyrics(t.id);
  if (saved != null) return LyricsData(raw: saved, source: await db.lyricsSource(t.id) ?? 'LULAMA');
  // A sidecar .lrc next to the song (readable where storage access allows).
  final path = t.path;
  if (path != null && !path.startsWith('content:')) {
    final lrc = File('${p.withoutExtension(path)}.lrc');
    try {
      if (await lrc.exists()) {
        final raw = await lrc.readAsString();
        final name = p.basename(lrc.path);
        await db.saveLyrics(t.id, raw, name);
        return LyricsData(raw: raw, source: name);
      }
    } on FileSystemException {
      // No access; the user can import the file instead.
    }
    // Lyrics stored inside the song file's own tags (ID3 / FLAC / M4A).
    final embedded = await readEmbeddedLyrics(path);
    if (embedded != null) return LyricsData(raw: embedded, source: 'the song file');
  }
  return null;
});

class LyricsScreen extends ConsumerStatefulWidget {
  const LyricsScreen({super.key});
  @override
  ConsumerState<LyricsScreen> createState() => _LyricsScreenState();
}

class _LyricsScreenState extends ConsumerState<LyricsScreen> {
  final _scroll = ScrollController();
  final _keys = <int, GlobalKey>{};
  int _lastActive = -2;

  /// Auto-scroll for lyrics without timings pauses while the person scrolls.
  DateTime _manualUntil = DateTime.fromMillisecondsSinceEpoch(0);

  /// Lyrics without timings: keep the text moving with the song, in
  /// proportion to how far through it we are. An estimate, labelled as one.
  void _autoScroll(double progress) {
    if (!_scroll.hasClients || DateTime.now().isBefore(_manualUntil)) return;
    final max = _scroll.position.maxScrollExtent;
    final target = (progress.clamp(0.0, 1.0) * max).toDouble();
    if ((target - _scroll.offset).abs() < 2) return;
    if (MediaQuery.of(context).disableAnimations) {
      _scroll.jumpTo(target);
    } else {
      _scroll.animateTo(target, duration: AuraMotion.slow, curve: AuraMotion.standard);
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _follow(int active) {
    if (active == _lastActive) return;
    _lastActive = active;
    final key = _keys[active];
    final ctx = key?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(ctx, alignment: 0.45, duration: LulamaTokens.ui, curve: LulamaTokens.ease);
    }
  }

  Future<void> _importLrc(Track t) async {
    final res = await FilePicker.pickFiles(type: FileType.any);
    final path = res.isEmpty ? null : res.first.path;
    if (path == null) return;
    final raw = await File(path).readAsString();
    if (parseLrc(raw).isEmpty && raw.trim().isEmpty) {
      if (mounted) showToast(context, 'That file has no lyrics');
      return;
    }
    await ref.read(dbProvider).saveLyrics(t.id, raw, p.basename(path));
    ref.invalidate(lyricsProvider(t));
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(currentTrackProvider);
    if (t == null) {
      return Scaffold(backgroundColor: ref.watch(skinProvider).tone, body: const EmptyState(title: 'Nothing playing', message: ''));
    }
    final data = ref.watch(lyricsProvider(t));
    final pos = ref.watch(positionProvider).value ?? Duration.zero;
    final skin = ref.watch(skinProvider);
    final glow = ref.watch(playerGlowProvider);
    final w = MediaQuery.sizeOf(context).width;
    final discR = w * 0.3;

    return Scaffold(
      backgroundColor: skin.tone,
      body: AtmosphereBackground(
        light: Alignment.centerLeft,
        track: t,
        glow: glow,
        imageOpacity: 0.5,
        fadeStop: 0.9,
        glowOpacity: 0.25,
        child: Stack(
          children: [
            // Half disc on the left edge with the arc progress.
            Positioned(
              left: -discR * 1.35,
              top: MediaQuery.sizeOf(context).height * 0.42 - discR * 1.35,
              child: SizedBox(
                width: discR * 2.7,
                height: discR * 2.7,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    GlowOrb(color: glow, size: discR * 2.7, opacity: 0.7),
                    Container(
                      width: discR * 1.75,
                      height: discR * 1.75,
                      padding: EdgeInsets.all(discR * 0.12),
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: LulamaTokens.midnight),
                      child: Artwork(track: t, circle: true, size: discR * 1.5),
                    ),
                    ArcSeekBar(
                      radius: discR * 1.2,
                      progress: ref.watch(progressProvider),
                      duration: ref.watch(durationProvider).value ?? t.duration,
                      accent: skin.accent,
                      startDeg: 270,
                      sweepDeg: 180,
                      onSeek: (d) => ref.read(playerProvider).seek(d),
                    ),
                  ],
                ),
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  ScreenHeader(
                    title: 'Lyrics',
                    leadingIcon: LI.up,
                    leadingLabel: 'Back to player',
                    onLeading: () => context.pop(),
                    trailing: IconButton(
                      tooltip: 'Lyrics options',
                      iconSize: 28,
                      onPressed: () => _menu(context, t, data.value),
                      icon: const Icon(LI.menu, color: Colors.white),
                    ),
                  ),
                  Expanded(
                    child: data.when(
                      loading: () => const SizedBox(),
                      error: (_, _) => _empty(t),
                      data: (d) => d == null || d.raw.trim().isEmpty ? _empty(t) : _lines(d, pos, w),
                    ),
                  ),
                  if (data.value != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(AuraSpace.lg, AuraSpace.xs, AuraSpace.lg, AuraSpace.sm),
                      child: Glass(
                        radius: 999,
                        blur: false,
                        padding: const EdgeInsets.symmetric(horizontal: AuraSpace.md, vertical: AuraSpace.sm),
                        child: Text(
                          data.value!.synced
                              ? 'Synced from ${data.value!.source} · Tap a line to jump there'
                              : 'From ${data.value!.source} · Scrolling with the song (no timings)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: T.body(14, color: Aura.of(context).text2),
                        ),
                      ),
                    ),
                  Text(fmtDuration(pos), style: T.body(16, color: Aura.of(context).text2).copyWith(fontFeatures: T.tabular)),
                  const SizedBox(height: AuraSpace.xxs),
                  Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.display(24, weight: FontWeight.w700)),
                  const SizedBox(height: AuraSpace.md),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
                    child: TransportRow(
                      playSize: 70,
                      trailing: IconButton(
                        tooltip: 'Share',
                        iconSize: 26,
                        onPressed: () => SharePlus.instance.share(ShareParams(text: 'Listening to ${t.title} by ${t.artist}')),
                        icon: const Icon(LI.share, color: Colors.white),
                      ),
                    ),
                  ),
                  const SizedBox(height: AuraSpace.xs),
                  const HoldBubble(),
                  const SizedBox(height: AuraSpace.xs),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _empty(Track t) => Center(
        child: SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.only(left: MediaQuery.sizeOf(context).width * 0.32),
            child: EmptyState(
              icon: LI.lyrics,
              title: 'No lyrics yet',
              message: 'LULAMA never downloads or invents lyrics. Import a .lrc file or type them in.',
              primaryLabel: 'Type lyrics',
              onPrimary: () => _openEditor(t, ''),
              secondaryLabel: 'Import .lrc',
              onSecondary: () => _importLrc(t),
            ),
          ),
        ),
      );

  Widget _lines(LyricsData d, Duration pos, double w) {
    final synced = d.synced;
    final lines = synced ? d.lines : d.raw.split('\n').where((l) => l.trim().isNotEmpty).map((l) => LyricLine(Duration.zero, l.trim())).toList();
    final active = synced ? activeLyricIndex(lines, pos) : -1;
    final progress = ref.read(progressProvider);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      synced ? _follow(active) : _autoScroll(progress);
    });
    return NotificationListener<UserScrollNotification>(
      onNotification: (_) {
        _manualUntil = DateTime.now().add(const Duration(seconds: 6));
        return false;
      },
      child: ShaderMask(
      shaderCallback: (r) => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: [0, 0.12, 0.88, 1],
        colors: [Colors.transparent, Colors.black, Colors.black, Colors.transparent],
      ).createShader(r),
      blendMode: BlendMode.dstIn,
      child: ListView.builder(
        controller: _scroll,
        padding: EdgeInsets.only(left: w * 0.42, right: AuraSpace.lg, top: 120, bottom: 160),
        itemCount: lines.length,
        itemBuilder: (context, i) {
          final key = _keys.putIfAbsent(i, GlobalKey.new);
          final isActive = i == active;
          final past = i < active;
          return GestureDetector(
            key: key,
            onTap: synced ? () => ref.read(playerProvider).seek(lines[i].time) : null,
            child: Semantics(
              button: synced,
              label: lines[i].text,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AuraSpace.sm),
                child: AnimatedDefaultTextStyle(
                  duration: LulamaTokens.ui,
                  curve: LulamaTokens.ease,
                  style: isActive
                      ? T.display(32, weight: FontWeight.w800, height: 1.12)
                      : T.display(22, weight: FontWeight.w600, color: Colors.white.withValues(alpha: past ? 0.3 : 0.42), height: 1.2),
                  child: Text(lines[i].text),
                ),
              ),
            ),
          );
        },
      ),
    ),
    );
  }

  void _menu(BuildContext context, Track t, LyricsData? d) => showLulamaSheet(
        context,
        builder: (ctx) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: AuraSpace.sm),
            SheetAction(icon: LI.edit, label: d == null ? 'Type lyrics' : (d.synced ? 'Edit lyrics' : 'Sync lyrics (tap along)'), onTap: () {
              Navigator.pop(ctx);
              _openEditor(t, d?.raw ?? '');
            }),
            SheetAction(icon: LI.upload, label: 'Import .lrc file', onTap: () {
              Navigator.pop(ctx);
              _importLrc(t);
            }),
            if (d != null)
              SheetAction(icon: LI.share, label: 'Export .lrc', onTap: () {
                Navigator.pop(ctx);
                SharePlus.instance.share(ShareParams(text: d.raw, subject: '${t.title}.lrc'));
              }),
            if (d != null)
              SheetAction(icon: LI.trash, label: 'Remove lyrics', destructive: true, onTap: () async {
                Navigator.pop(ctx);
                await ref.read(dbProvider).deleteLyrics(t.id);
                ref.invalidate(lyricsProvider(t));
              }),
            const SizedBox(height: AuraSpace.xs),
          ],
        ),
      );

  void _openEditor(Track t, String raw) => Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => LyricsEditor(track: t, initial: raw),
      ));
}

/// Type lyrics, then sync them: play the song and tap "Stamp" as each line
/// starts. Saves as .lrc text in LULAMA (and can be exported).
class LyricsEditor extends ConsumerStatefulWidget {
  const LyricsEditor({super.key, required this.track, required this.initial});
  final Track track;
  final String initial;
  @override
  ConsumerState<LyricsEditor> createState() => _LyricsEditorState();
}

class _LyricsEditorState extends ConsumerState<LyricsEditor> {
  late final TextEditingController _text;
  List<String> _plain = [];
  List<Duration?> _stamps = [];
  int _cursor = 0;
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    final parsed = parseLrc(widget.initial);
    _text = TextEditingController(text: parsed.isNotEmpty ? parsed.map((l) => l.text).join('\n') : widget.initial);
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _startSync() {
    _plain = _text.text.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
    if (_plain.isEmpty) return;
    _stamps = List.filled(_plain.length, null);
    _cursor = 0;
    final h = ref.read(audioHandlerProvider);
    if (h.current?.id == widget.track.id) {
      h.seek(Duration.zero);
      h.play();
    }
    setState(() => _syncing = true);
  }

  void _stamp() {
    if (_cursor >= _plain.length) return;
    setState(() => _stamps[_cursor++] = ref.read(audioHandlerProvider).player.position);
  }

  Future<void> _save({required bool synced}) async {
    final String raw;
    if (synced) {
      raw = serializeLrc([
        for (var i = 0; i < _plain.length; i++)
          if (_stamps[i] != null) LyricLine(_stamps[i]!, _plain[i]),
      ]);
    } else {
      raw = _text.text.trim();
    }
    await ref.read(dbProvider).saveLyrics(widget.track.id, raw, 'your lyrics');
    ref.invalidate(lyricsProvider(widget.track));
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final skin = ref.watch(skinProvider);
    return Scaffold(
      backgroundColor: skin.tone,
      body: SafeArea(
        child: Column(
          children: [
            ScreenHeader(title: _syncing ? 'Tap to sync' : 'Lyrics editor'),
            Expanded(
              child: _syncing
                  ? ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
                      itemCount: _plain.length,
                      itemBuilder: (_, i) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: AuraSpace.xs),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 64,
                              child: Text(_stamps[i] == null ? '--:--' : fmtDuration(_stamps[i]!),
                                  style: T.body(14, color: i == _cursor ? skin.accent : Aura.of(context).text2)),
                            ),
                            Expanded(
                              child: Text(_plain[i],
                                  style: T.body(18, weight: i == _cursor ? FontWeight.w700 : FontWeight.w400,
                                      color: i < _cursor ? Aura.of(context).text3 : Colors.white)),
                            ),
                          ],
                        ),
                      ),
                    )
                  : Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AuraSpace.lg),
                      child: GlassField(controller: _text, hint: 'One line per row…', maxLines: 18),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(AuraSpace.lg),
              child: _syncing
                  ? Row(
                      children: [
                        Expanded(child: GlassPill(label: 'Save', height: 40, expand: true, onTap: () => _save(synced: true))),
                        const SizedBox(width: AuraSpace.sm),
                        Expanded(
                          child: LimePill(
                            label: _cursor < _plain.length ? 'Stamp line ${_cursor + 1}' : 'Done',
                            expand: true,
                            height: 46,
                            onTap: _cursor < _plain.length ? _stamp : () => _save(synced: true),
                          ),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        Expanded(child: GlassPill(label: 'Save text', height: 40, expand: true, onTap: () => _save(synced: false))),
                        const SizedBox(width: AuraSpace.sm),
                        Expanded(child: LimePill(label: 'Tap to sync', height: 40, expand: true, onTap: _startSync)),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
