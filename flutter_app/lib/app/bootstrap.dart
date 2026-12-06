import 'package:audio_service/audio_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../audio/audio_handler.dart';
import '../audio/player_controller.dart';
import '../core/logic/queue_model.dart';
import '../core/theme/tokens.dart';
import '../data/db/database.dart';
import '../data/repositories/library_repository.dart';
import '../data/repositories/resume_store.dart';
import '../data/repositories/settings_repository.dart';
import '../data/sources/art_cache.dart';
import '../data/sources/media_scanner.dart';

/// Opens storage and the audio service before the first frame. Everything
/// here is local and quick (no rescan) to keep cold start < 1.5 s.
Future<List<Override>> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  final scanner = MediaScanner();
  final art = ArtCache(scanner);
  final results = await Future.wait([
    SharedPreferences.getInstance(),
    LulamaDb.open(),
    art.init(),
  ]);
  final prefs = results[0] as SharedPreferences;
  final db = results[1] as LulamaDb;

  final settingsRaw = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs)]);
  final s = settingsRaw.read(settingsProvider);
  settingsRaw.dispose();

  final handler = await AudioService.init(
    builder: () => LulamaAudioHandler(art),
    config: AudioServiceConfig(
      androidNotificationChannelId: 'com.lulama.lulama.playback',
      androidNotificationChannelName: 'Music playback',
      androidNotificationIcon: 'drawable/ic_stat_lulama',
      androidNotificationOngoing: false,
      // Settings → Notification: keep it while paused (not swipe-able), or
      // let it be dismissed once paused. Read at start-up.
      androidStopForegroundOnPause: !s.notificationKeepWhenPaused,
      notificationColor: LulamaTokens.orchidInk,
    ),
  );
  await handler.init();
  handler
    ..crossfadeSeconds = s.crossfadeSeconds
    ..notificationExtra = s.notificationExtra
    ..normalise = s.normalise;

  // Resume the last queue and position (paused).
  final resume = ResumeStore(prefs)..migrateFrom(s);
  final lastQueue = resume.queue;
  if (lastQueue.isNotEmpty) {
    // Load just the saved songs, not the whole library (faster cold start).
    final found = {for (final t in await db.tracksByIds(lastQueue)) t.id: t};
    // Songs deleted since are dropped; the same song still comes back.
    final r = restoreQueue(lastQueue, resume.manual, resume.index, found.keys.toSet());
    if (!r.queue.isEmpty) {
      await handler.playTracks([for (final id in r.queue.ids) found[id]!],
          startIndex: r.queue.index,
          autoplay: false,
          position: r.sameSong ? Duration(milliseconds: resume.positionMs) : Duration.zero,
          source: resume.source,
          manual: r.queue.manual);
    }
  }

  return [
    prefsProvider.overrideWithValue(prefs),
    dbProvider.overrideWithValue(db),
    scannerProvider.overrideWithValue(scanner),
    artCacheProvider.overrideWithValue(art),
    resumeStoreProvider.overrideWithValue(resume),
    audioHandlerProvider.overrideWithValue(handler),
  ];
}
