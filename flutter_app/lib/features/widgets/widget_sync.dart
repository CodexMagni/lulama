import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

import '../../audio/player_controller.dart';
import '../../core/atmosphere/atmosphere_controller.dart';
import '../../core/logic/validators.dart';
import '../../data/models/track.dart';
import '../../data/repositories/library_repository.dart';
import '../../core/skins/skin_config.dart';
import '../../data/repositories/settings_repository.dart';

/// Bridge to the native home-screen widgets (android/…/LulamaWidgets.kt).
abstract final class WidgetBridge {
  static const _ch = MethodChannel('lulama/widget');

  static Future<void> update(Map<String, Object?> state) async {
    try {
      await _ch.invokeMethod('update', state);
    } on MissingPluginException {
      // Not Android (tests, desktop): no widgets.
    } on PlatformException {
      // A widget refresh must never disturb playback.
    }
  }

  /// The action from a widget tap that started the app, if any.
  static Future<String?> takePendingAction() async {
    try {
      return await _ch.invokeMethod<String>('takeAction');
    } catch (_) {
      return null;
    }
  }

  static void listen(void Function(String action) onAction) {
    _ch.setMethodCallHandler((call) async {
      if (call.method == 'action' && call.arguments is String) onAction(call.arguments as String);
    });
  }
}

/// Colours for the widgets, from Settings → Home screen widgets.
/// [live] is the app's current look (skinProvider: the palette's colours);
/// without it the saved layout's starting colours are used.
({int bg, int fg, int fg2, int accent, int onAccent, int alpha}) widgetColours(AppSettings s, Color artworkGlow, {SkinConfig? live}) {
  int argb(Color c) => c.toARGB32();
  final skin = live ?? s.skin;
  final alpha = (s.widgetOpacity * 255).round();
  switch (s.widgetStyle) {
    case 'dark':
      return (bg: 0xFF121418, fg: 0xFFFFFFFF, fg2: 0xB3FFFFFF, accent: argb(skin.accent), onAccent: argb(skin.onAccent), alpha: alpha);
    case 'light':
      final accent = skin.glow;
      return (bg: 0xFFF3F4F6, fg: 0xFF0B0D12, fg2: 0x990B0D12, accent: argb(accent), onAccent: argb(onColor(accent)), alpha: alpha);
    case 'transparent':
      return (bg: 0xFF000000, fg: 0xFFFFFFFF, fg2: 0xCCFFFFFF, accent: argb(skin.accent), onAccent: argb(skin.onAccent), alpha: 0);
    case 'custom':
      final bg = Color(s.widgetBg);
      final accent = Color(s.widgetAccent);
      final fg = onColor(bg);
      return (
        bg: s.widgetBg,
        fg: argb(fg),
        fg2: argb(fg.withValues(alpha: 0.7)),
        accent: s.widgetAccent,
        onAccent: argb(onColor(accent)),
        alpha: alpha,
      );
    default: // 'auto': follows the playing song's artwork, like the app.
      final bg = Color.lerp(artworkGlow, skin.tone, 0.55)!;
      return (bg: argb(bg), fg: 0xFFFFFFFF, fg2: 0xB3FFFFFF, accent: argb(skin.accent), onAccent: argb(skin.onAccent), alpha: alpha);
  }
}

/// Keeps the widgets showing the current song, play state, likes and theme.
/// Started once from the app; pushes are debounced and cheap.
class WidgetSync {
  WidgetSync(this.ref);
  final WidgetRef ref;
  Timer? _debounce;
  Timer? _ticker;
  final _subs = <ProviderSubscription<Object?>>[];

  void start() {
    void watch<T>(ProviderListenable<T> p) => _subs.add(ref.listenManual<T>(p, (_, _) => schedule()));
    watch(currentTrackProvider);
    watch(playingProvider);
    watch(shuffleProvider);
    watch(playerGlowProvider);
    watch(playlistsProvider);
    watch(libraryProvider.select((l) => l.tracks.where((t) => t.liked).length));
    watch(settingsProvider.select((s) => (s.widgetStyle, s.widgetOpacity, s.widgetBg, s.widgetAccent, s.widgetPlaylistId, s.skin)));
    // Keep the large widget's progress bar roughly current while playing.
    _ticker = Timer.periodic(const Duration(seconds: 10), (_) {
      if (ref.read(playingProvider).value ?? false) schedule();
    });
    schedule();
  }

  void schedule() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), push);
  }

  Future<void> push() async {
    final s = ref.read(settingsProvider);
    final t = ref.read(currentTrackProvider);
    final lib = ref.read(libraryProvider);
    final art = ref.read(artCacheProvider);
    Future<String> artOf(Track? x) async => x == null ? art.fallbackFile.path : (await art.pathFor(x)) ?? art.fallbackFile.path;

    final favs = lib.tracks.where((x) => x.liked).toList();
    final pl = ref.read(playlistsProvider).where((p) => p.id == s.widgetPlaylistId).firstOrNull;
    final plTracks = pl == null ? const <Track>[] : lib.resolve(pl.trackIds);
    final c = widgetColours(s, ref.read(playerGlowProvider), live: ref.read(skinProvider));
    await WidgetBridge.update({
      'title': t?.title,
      'artist': t?.artist,
      'art': await artOf(t),
      'playing': ref.read(playingProvider).value ?? false,
      'liked': t?.liked ?? false,
      'shuffle': ref.read(shuffleProvider).value ?? false,
      'progress': (ref.read(progressProvider) * 1000).round(),
      'favCount': favs.length,
      'favArt': await artOf(favs.firstOrNull),
      'plName': pl?.name,
      'plCount': plTracks.length,
      'plArt': await artOf(plTracks.firstOrNull),
      'bg': c.bg,
      'fg': c.fg,
      'fg2': c.fg2,
      'accent': c.accent,
      'onAccent': c.onAccent,
      'alpha': c.alpha,
    });
  }

  void dispose() {
    _debounce?.cancel();
    _ticker?.cancel();
    for (final s in _subs) {
      s.close();
    }
  }
}

/// Runs a widget button tap inside the app.
Future<void> runWidgetAction(WidgetRef ref, String action) async {
  final h = ref.read(audioHandlerProvider);
  final player = ref.read(playerProvider);
  final lib = ref.read(libraryProvider);
  List<Track> favourites() => lib.tracks.where((t) => t.liked).toList();
  List<Track> playlist() {
    final id = ref.read(settingsProvider).widgetPlaylistId;
    final pl = ref.read(playlistsProvider).where((p) => p.id == id).firstOrNull;
    return pl == null ? const [] : lib.resolve(pl.trackIds);
  }

  switch (action) {
    case 'play_pause':
      if (h.current == null) {
        // Nothing queued yet: start the favourites, else the whole library.
        final list = favourites().isNotEmpty ? favourites() : lib.tracks;
        if (list.isNotEmpty) await player.playList(list, shuffle: true);
      } else {
        await player.toggle();
      }
    case 'next':
      await player.next();
    case 'prev':
      await player.previous();
    case 'like':
      await player.likeCurrent();
    case 'shuffle':
      await player.toggleShuffle();
    case 'fav_play' || 'fav_shuffle':
      final list = favourites();
      if (list.isNotEmpty) await player.playList(list, shuffle: action == 'fav_shuffle');
    case 'pl_play' || 'pl_shuffle':
      final list = playlist();
      if (list.isNotEmpty) await player.playList(list, shuffle: action == 'pl_shuffle');
  }
}
