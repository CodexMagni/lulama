import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/atmosphere/aura_controller.dart';
import '../../core/skins/skin_config.dart';
import '../../core/theme/motion.dart';

final prefsProvider = Provider<SharedPreferences>((_) => throw UnimplementedError('overridden in bootstrap'));

enum AppIconChoice { person, black, white, cobalt, lime }

class VoiceLogEntry {
  const VoiceLogEntry(this.said, this.result, this.ok);
  final String said;
  final String result;
  final bool ok;
  List<Object> toJson() => [said, result, ok];
  static VoiceLogEntry fromJson(List<dynamic> j) => VoiceLogEntry('${j[0]}', '${j[1]}', j.length > 2 && j[2] == true);
}

/// Everything small the app remembers. Stored as one JSON blob.
class AppSettings {
  const AppSettings({
    this.onboarded = false,
    this.appName = 'LULAMA',
    this.userName = '',
    this.skin = defaultLook,
    this.holdSeekStep = 5,
    this.eqEnabled = false,
    this.eqBands = const [0, 0, 0, 0, 0],
    this.bassDb = 0,
    this.eqVolumeMatch = true,
    this.reduceEffects = false,
    this.reduceEffectsWithSaver = true,
    this.loudnessBoostDb = 0,
    this.eqPreset = 'Normal',
    this.sleepFade = true,
    this.resumeLongTracks = false,
    this.colourFromArtwork = true,
    this.palette = 'ambientGlass',
    this.accentHex = '',
    this.normalise = false,
    this.visualiser = 'off',
    this.lockKeepAwake = true,
    this.lockOnCharge = false,
    this.lockTileButtonsLocked = false,
    this.minSongSeconds = 20,
    this.appIcon = AppIconChoice.person,
    this.headerImagePath,
    this.headerDim = 0.35,
    this.customQuotes = const [],
    this.includedFolders = const [],
    this.excludedFolders = const [],
    this.pinnedQuote,
    this.quoteShownAt = const {},
    this.timeGreeting = false,
    this.recentSearches = const [],
    this.voiceLog = const [],
    this.lastQueue = const [],
    this.lastIndex = 0,
    this.lastPositionMs = 0,
    this.discoveryRecent = const [],
    this.lastScanAtMs,
    this.volume = 1,
    this.displayScale = 1.0,
    this.crossfadeSeconds = 0,
    this.notificationExtra = 'like',
    this.notificationKeepWhenPaused = false,
    this.widgetStyle = 'auto',
    this.widgetOpacity = 0.94,
    this.widgetBg = 0xFF171317,
    this.widgetAccent = 0xFFA7E8D7,
    this.widgetPlaylistId = 0,
    this.gapless = true,
    this.likedAlbums = const [],
    this.motion = const MotionPrefs(),
  });

  final bool onboarded;
  final String appName;
  final String userName;

  /// Design Studio choices. Saved as 'skin2': the Ambient Glass player and
  /// Liquid Dock became the default, so the older saved look is not read.
  final SkinConfig skin;
  final int holdSeekStep;
  final bool eqEnabled;
  final List<double> eqBands;
  final double bassDb;

  /// EQ keeps the music's level (pre-cut + make-up gain) instead of
  /// boosting raw, which can distort loud songs.
  final bool eqVolumeMatch;

  /// No blur and no decorative animation (music unaffected).
  final bool reduceEffects;

  /// Turn effects down automatically while Battery Saver is on.
  final bool reduceEffectsWithSaver;

  /// Extra level after the EQ, 0–6 dB, through the limiter.
  final double loudnessBoostDb;
  final String eqPreset;
  final bool sleepFade;

  /// Start songs of 20 minutes or more where you left them. Off by
  /// default: tapping a song starts it from the beginning. Saved under a
  /// new key ('resumeLong2') so phones that had the old default (on) start
  /// with it off too.
  final bool resumeLongTracks;

  /// Screens take their colours from the playing song's artwork. With the
  /// ambient looks the artwork tints the canvas; with the others it replaces
  /// the palette. Saved as 'artColour2' so every phone starts with it on.
  final bool colourFromArtwork;

  /// The fixed colour set (an [AuraPalette] name) when not following artwork.
  /// Saved as 'palette3': Ambient Glass became the default, so the older
  /// keys ('palette', 'palette2': Monochrome unless changed) are not read.
  final String palette;

  /// The user's own accent colour as '#RRGGBB' on top of the palette;
  /// empty for the palette's own accent.
  final String accentHex;

  /// Even out loudness using ReplayGain tags (turns loud songs down).
  final bool normalise;

  /// Now Playing visualiser style name (see VisualiserStyle); 'off' by default.
  final String visualiser;
  final bool lockKeepAwake;
  final bool lockOnCharge;
  final bool lockTileButtonsLocked;
  final int minSongSeconds;
  final AppIconChoice appIcon;
  final String? headerImagePath;
  final double headerDim;
  final List<String> customQuotes;

  /// Only songs in these folders (empty: all folders).
  final List<String> includedFolders;

  /// Songs in these folders are hidden from the library.
  final List<String> excludedFolders;
  final String? pinnedQuote;
  final Map<String, int> quoteShownAt;
  final bool timeGreeting;
  final List<String> recentSearches;
  final List<VoiceLogEntry> voiceLog;
  final List<int> lastQueue;
  final int lastIndex;
  final int lastPositionMs;
  final List<int> discoveryRecent;
  final int? lastScanAtMs;
  final double volume;

  /// Whole-interface size (1 = the design's original size).
  final double displayScale;

  /// Seconds of overlap between songs; 0 = off (gapless only).
  final int crossfadeSeconds;

  /// Fourth notification button: 'like', 'shuffle', 'repeat' or 'none'.
  final String notificationExtra;

  /// Keep the playback notification (not swipe-able) while paused.
  final bool notificationKeepWhenPaused;

  /// Home-screen widgets: 'auto' (from the artwork), 'dark', 'light',
  /// 'transparent' or 'custom' ([widgetBg] / [widgetAccent]).
  final String widgetStyle;
  final double widgetOpacity;
  final int widgetBg;
  final int widgetAccent;

  /// Playlist shown on the playlist widget (0 = none chosen).
  final int widgetPlaylistId;
  final bool gapless;

  /// Albums marked as favourites (album ids).
  final List<int> likedAlbums;

  /// Motion Studio preferences.
  final MotionPrefs motion;

  String get displayName => userName.trim().isEmpty ? 'there' : userName.trim();

  AppSettings copyWith({
    bool? onboarded,
    String? appName,
    String? userName,
    SkinConfig? skin,
    int? holdSeekStep,
    bool? eqEnabled,
    List<double>? eqBands,
    double? bassDb,
    bool? eqVolumeMatch,
    bool? reduceEffects,
    bool? reduceEffectsWithSaver,
    double? loudnessBoostDb,
    String? eqPreset,
    bool? sleepFade,
    bool? resumeLongTracks,
    bool? colourFromArtwork,
    String? palette,
    String? accentHex,
    bool? normalise,
    String? visualiser,
    bool? lockKeepAwake,
    bool? lockOnCharge,
    bool? lockTileButtonsLocked,
    int? minSongSeconds,
    AppIconChoice? appIcon,
    String? Function()? headerImagePath,
    double? headerDim,
    List<String>? customQuotes,
    List<String>? includedFolders,
    List<String>? excludedFolders,
    String? Function()? pinnedQuote,
    Map<String, int>? quoteShownAt,
    bool? timeGreeting,
    List<String>? recentSearches,
    List<VoiceLogEntry>? voiceLog,
    List<int>? lastQueue,
    int? lastIndex,
    int? lastPositionMs,
    List<int>? discoveryRecent,
    int? lastScanAtMs,
    double? volume,
    double? displayScale,
    int? crossfadeSeconds,
    String? notificationExtra,
    bool? notificationKeepWhenPaused,
    String? widgetStyle,
    double? widgetOpacity,
    int? widgetBg,
    int? widgetAccent,
    int? widgetPlaylistId,
    bool? gapless,
    List<int>? likedAlbums,
    MotionPrefs? motion,
  }) =>
      AppSettings(
        onboarded: onboarded ?? this.onboarded,
        appName: appName ?? this.appName,
        userName: userName ?? this.userName,
        skin: skin ?? this.skin,
        holdSeekStep: holdSeekStep ?? this.holdSeekStep,
        eqEnabled: eqEnabled ?? this.eqEnabled,
        eqBands: eqBands ?? this.eqBands,
        bassDb: bassDb ?? this.bassDb,
        eqVolumeMatch: eqVolumeMatch ?? this.eqVolumeMatch,
        reduceEffects: reduceEffects ?? this.reduceEffects,
        reduceEffectsWithSaver: reduceEffectsWithSaver ?? this.reduceEffectsWithSaver,
        loudnessBoostDb: loudnessBoostDb ?? this.loudnessBoostDb,
        eqPreset: eqPreset ?? this.eqPreset,
        sleepFade: sleepFade ?? this.sleepFade,
        resumeLongTracks: resumeLongTracks ?? this.resumeLongTracks,
        colourFromArtwork: colourFromArtwork ?? this.colourFromArtwork,
        palette: palette ?? this.palette,
        accentHex: accentHex ?? this.accentHex,
        normalise: normalise ?? this.normalise,
        visualiser: visualiser ?? this.visualiser,
        lockKeepAwake: lockKeepAwake ?? this.lockKeepAwake,
        lockOnCharge: lockOnCharge ?? this.lockOnCharge,
        lockTileButtonsLocked: lockTileButtonsLocked ?? this.lockTileButtonsLocked,
        minSongSeconds: minSongSeconds ?? this.minSongSeconds,
        appIcon: appIcon ?? this.appIcon,
        headerImagePath: headerImagePath != null ? headerImagePath() : this.headerImagePath,
        headerDim: headerDim ?? this.headerDim,
        customQuotes: customQuotes ?? this.customQuotes,
        includedFolders: includedFolders ?? this.includedFolders,
        excludedFolders: excludedFolders ?? this.excludedFolders,
        pinnedQuote: pinnedQuote != null ? pinnedQuote() : this.pinnedQuote,
        quoteShownAt: quoteShownAt ?? this.quoteShownAt,
        timeGreeting: timeGreeting ?? this.timeGreeting,
        recentSearches: recentSearches ?? this.recentSearches,
        voiceLog: voiceLog ?? this.voiceLog,
        lastQueue: lastQueue ?? this.lastQueue,
        lastIndex: lastIndex ?? this.lastIndex,
        lastPositionMs: lastPositionMs ?? this.lastPositionMs,
        discoveryRecent: discoveryRecent ?? this.discoveryRecent,
        lastScanAtMs: lastScanAtMs ?? this.lastScanAtMs,
        volume: volume ?? this.volume,
        displayScale: displayScale ?? this.displayScale,
        crossfadeSeconds: crossfadeSeconds ?? this.crossfadeSeconds,
        notificationExtra: notificationExtra ?? this.notificationExtra,
        notificationKeepWhenPaused: notificationKeepWhenPaused ?? this.notificationKeepWhenPaused,
        widgetStyle: widgetStyle ?? this.widgetStyle,
        widgetOpacity: widgetOpacity ?? this.widgetOpacity,
        widgetBg: widgetBg ?? this.widgetBg,
        widgetAccent: widgetAccent ?? this.widgetAccent,
        widgetPlaylistId: widgetPlaylistId ?? this.widgetPlaylistId,
        gapless: gapless ?? this.gapless,
        likedAlbums: likedAlbums ?? this.likedAlbums,
        motion: motion ?? this.motion,
      );

  Map<String, Object?> toJson() => {
        'onboarded': onboarded,
        'appName': appName,
        'userName': userName,
        'skin2': skin.toJson(),
        'holdSeekStep': holdSeekStep,
        'eqEnabled': eqEnabled,
        'eqBands': eqBands,
        'bassDb': bassDb,
        'eqVolumeMatch': eqVolumeMatch,
        'reduceEffects': reduceEffects,
        'reduceEffectsWithSaver': reduceEffectsWithSaver,
        'loudnessBoostDb': loudnessBoostDb,
        'eqPreset': eqPreset,
        'sleepFade': sleepFade,
        'resumeLong2': resumeLongTracks,
        'artColour2': colourFromArtwork,
        'palette3': palette,
        'accentHex': accentHex,
        'normalise': normalise,
        'visualiser': visualiser,
        'lockKeepAwake': lockKeepAwake,
        'lockOnCharge': lockOnCharge,
        'lockTileButtonsLocked': lockTileButtonsLocked,
        'minSongSeconds': minSongSeconds,
        'appIcon': appIcon.name,
        'headerImagePath': headerImagePath,
        'headerDim': headerDim,
        'customQuotes': customQuotes,
        'includedFolders': includedFolders,
        'excludedFolders': excludedFolders,
        'pinnedQuote': pinnedQuote,
        'quoteShownAt': quoteShownAt,
        'timeGreeting': timeGreeting,
        'recentSearches': recentSearches,
        'voiceLog': voiceLog.map((e) => e.toJson()).toList(),
        'lastQueue': lastQueue,
        'lastIndex': lastIndex,
        'lastPositionMs': lastPositionMs,
        'discoveryRecent': discoveryRecent,
        'lastScanAtMs': lastScanAtMs,
        'volume': volume,
        'displayScale': displayScale,
        'crossfadeSeconds': crossfadeSeconds,
        'notificationExtra': notificationExtra,
        'notificationKeepWhenPaused': notificationKeepWhenPaused,
        'widgetStyle': widgetStyle,
        'widgetOpacity': widgetOpacity,
        'widgetBg': widgetBg,
        'widgetAccent': widgetAccent,
        'widgetPlaylistId': widgetPlaylistId,
        'gapless': gapless,
        'likedAlbums': likedAlbums,
        'motion': motion.toJson(),
      };

  static AppSettings fromJson(Map<String, dynamic> j) {
    const d = AppSettings();
    List<T> list<T>(Object? v, T Function(dynamic) f) => v is List ? v.map(f).toList() : <T>[];
    SkinConfig? skin(Object? v) => v is Map<String, dynamic> ? SkinConfig.fromJson(v) : null;
    return AppSettings(
      onboarded: j['onboarded'] as bool? ?? d.onboarded,
      appName: j['appName'] as String? ?? d.appName,
      userName: j['userName'] as String? ?? d.userName,
      skin: skin(j['skin2']) ?? d.skin,
      holdSeekStep: j['holdSeekStep'] as int? ?? d.holdSeekStep,
      eqEnabled: j['eqEnabled'] as bool? ?? d.eqEnabled,
      eqBands: j['eqBands'] is List ? list(j['eqBands'], (e) => (e as num).toDouble()) : d.eqBands,
      bassDb: (j['bassDb'] as num?)?.toDouble() ?? d.bassDb,
      eqVolumeMatch: j['eqVolumeMatch'] as bool? ?? d.eqVolumeMatch,
      reduceEffects: j['reduceEffects'] as bool? ?? d.reduceEffects,
      reduceEffectsWithSaver: j['reduceEffectsWithSaver'] as bool? ?? d.reduceEffectsWithSaver,
      loudnessBoostDb: ((j['loudnessBoostDb'] as num?)?.toDouble() ?? d.loudnessBoostDb).clamp(0.0, 6.0),
      eqPreset: j['eqPreset'] as String? ?? d.eqPreset,
      sleepFade: j['sleepFade'] as bool? ?? d.sleepFade,
      resumeLongTracks: j['resumeLong2'] as bool? ?? d.resumeLongTracks,
      colourFromArtwork: j['artColour2'] as bool? ?? d.colourFromArtwork,
      palette: j['palette3'] as String? ?? d.palette,
      accentHex: j['accentHex'] as String? ?? d.accentHex,
      normalise: j['normalise'] as bool? ?? d.normalise,
      visualiser: j['visualiser'] as String? ?? d.visualiser,
      lockKeepAwake: j['lockKeepAwake'] as bool? ?? d.lockKeepAwake,
      lockOnCharge: j['lockOnCharge'] as bool? ?? d.lockOnCharge,
      lockTileButtonsLocked: j['lockTileButtonsLocked'] as bool? ?? d.lockTileButtonsLocked,
      minSongSeconds: j['minSongSeconds'] as int? ?? d.minSongSeconds,
      appIcon: AppIconChoice.values.firstWhere((e) => e.name == j['appIcon'], orElse: () => d.appIcon),
      headerImagePath: j['headerImagePath'] as String?,
      headerDim: (j['headerDim'] as num?)?.toDouble() ?? d.headerDim,
      customQuotes: list(j['customQuotes'], (e) => '$e'),
      includedFolders: list(j['includedFolders'], (e) => '$e'),
      excludedFolders: list(j['excludedFolders'], (e) => '$e'),
      pinnedQuote: j['pinnedQuote'] as String?,
      quoteShownAt: (j['quoteShownAt'] as Map?)?.map((k, v) => MapEntry('$k', (v as num).toInt())) ?? const {},
      timeGreeting: j['timeGreeting'] as bool? ?? d.timeGreeting,
      recentSearches: list(j['recentSearches'], (e) => '$e'),
      voiceLog: list(j['voiceLog'], (e) => VoiceLogEntry.fromJson(e as List)),
      lastQueue: list(j['lastQueue'], (e) => (e as num).toInt()),
      lastIndex: j['lastIndex'] as int? ?? 0,
      lastPositionMs: j['lastPositionMs'] as int? ?? 0,
      discoveryRecent: list(j['discoveryRecent'], (e) => (e as num).toInt()),
      lastScanAtMs: j['lastScanAtMs'] as int?,
      volume: (j['volume'] as num?)?.toDouble() ?? 1,
      displayScale: ((j['displayScale'] as num?)?.toDouble() ?? d.displayScale).clamp(0.8, 1.15),
      crossfadeSeconds: ((j['crossfadeSeconds'] as num?)?.toInt() ?? d.crossfadeSeconds).clamp(0, 12),
      notificationExtra: j['notificationExtra'] as String? ?? d.notificationExtra,
      notificationKeepWhenPaused: j['notificationKeepWhenPaused'] as bool? ?? d.notificationKeepWhenPaused,
      widgetStyle: j['widgetStyle'] as String? ?? d.widgetStyle,
      widgetOpacity: ((j['widgetOpacity'] as num?)?.toDouble() ?? d.widgetOpacity).clamp(0.0, 1.0),
      widgetBg: (j['widgetBg'] as num?)?.toInt() ?? d.widgetBg,
      widgetAccent: (j['widgetAccent'] as num?)?.toInt() ?? d.widgetAccent,
      widgetPlaylistId: (j['widgetPlaylistId'] as num?)?.toInt() ?? d.widgetPlaylistId,
      gapless: j['gapless'] as bool? ?? true,
      likedAlbums: list(j['likedAlbums'], (e) => (e as num).toInt()),
      motion: MotionPrefs.fromJson(j['motion']),
    );
  }
}

const _key = 'lulama_settings_v1';
class SettingsNotifier extends Notifier<AppSettings> {
  @override
  AppSettings build() {
    final prefs = ref.read(prefsProvider);
    final raw = prefs.getString(_key);
    if (raw == null) return const AppSettings();
    try {
      return AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const AppSettings();
    }
  }

  void update(AppSettings Function(AppSettings s) f) {
    state = f(state);
    ref.read(prefsProvider).setString(_key, jsonEncode(state.toJson()));
  }

  /// Replaces everything (backup import).
  void replace(AppSettings s) => update((_) => s);
}

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(SettingsNotifier.new);

/// Narrow selectors so widgets rebuild only when their slice changes.
/// The look in use: the layout choices from Design Studio, coloured by Aura
/// (the playing song's artwork).
final skinProvider = Provider<SkinConfig>((ref) {
  final layout = ref.watch(settingsProvider.select((s) => s.skin));
  final a = ref.watch(auraColorsProvider);
  return layout.copyWith(tone: a.background, glow: a.tint, accent: a.accent, warm: a.warm, atmosphereIntensity: 1, cornerScale: 1);
});
final appNameProvider = Provider<String>((ref) => ref.watch(settingsProvider.select((s) => s.appName)));

final motionPrefsProvider = Provider<MotionPrefs>((ref) => ref.watch(settingsProvider.select((s) => s.motion)));

/// Favourite albums (ids), and toggling one.
final likedAlbumsProvider = Provider<Set<int>>((ref) => ref.watch(settingsProvider.select((s) => s.likedAlbums)).toSet());

extension AlbumLikes on SettingsNotifier {
  void toggleAlbumLike(int albumId) => update((s) => s.copyWith(
        likedAlbums: s.likedAlbums.contains(albumId)
            ? [for (final id in s.likedAlbums) if (id != albumId) id]
            : [...s.likedAlbums, albumId],
      ));
}
