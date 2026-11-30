import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/logic/discovery.dart';
import '../../core/logic/quotes.dart';
import '../../data/models/track.dart';
import '../../data/repositories/library_repository.dart';
import '../../data/repositories/settings_repository.dart';

// ── Discovery box (section 9) ─────────────────────────────────────────────

class DiscoveryState {
  const DiscoveryState(this.pick, this.nextAt, this.labelIndex);
  final DiscoveryPick pick;
  final DateTime nextAt;
  final int labelIndex;
}

class DiscoveryNotifier extends Notifier<DiscoveryState?> {
  Timer? _timer;

  @override
  DiscoveryState? build() {
    ref.onDispose(() => _timer?.cancel());
    // Re-pick when the library first loads or changes size (scan/import).
    ref.listen(libraryProvider.select((l) => (l.loaded, l.tracks.length)), (prev, next) {
      if (next.$1 && (prev == null || prev.$2 != next.$2)) Future.microtask(pickNow);
    }, fireImmediately: true);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final s = state;
      if (s != null && DateTime.now().isAfter(s.nextAt)) pickNow();
    });
    return null;
  }

  /// "Skip" / tapping the peek card / the 3-minute timer.
  void pickNow() {
    final lib = ref.read(libraryProvider);
    if (!lib.loaded) return;
    final settings = ref.read(settingsProvider);
    final prev = state;
    final pick = pickDiscovery(
      tracks: lib.tracks,
      recentIds: settings.discoveryRecent,
      lastKind: prev?.pick.kind ?? DiscoveryKind.album,
      labelIndex: (prev?.labelIndex ?? -1) + 1,
    );
    ref.read(settingsProvider.notifier).update((s) => s.copyWith(discoveryRecent: pick.recentIds));
    state = DiscoveryState(pick, DateTime.now().add(discoveryInterval), (prev?.labelIndex ?? -1) + 1);
  }
}

final discoveryProvider = NotifierProvider<DiscoveryNotifier, DiscoveryState?>(DiscoveryNotifier.new);

/// Cards for each Home tab.
enum HomeTab { recent, unplayed, top }

final homeCardsProvider = Provider.family<List<Track>, HomeTab>((ref, tab) {
  final lib = ref.watch(libraryProvider);
  switch (tab) {
    case HomeTab.unplayed:
      final pick = ref.watch(discoveryProvider)?.pick.track;
      final others = lib.tracks.where((t) => t.playCount == 0 && t.id != pick?.id);
      // One card per album keeps the carousel varied.
      final seen = <int>{if (pick != null) pick.albumId};
      final varied = <Track>[];
      for (final t in others) {
        if (seen.add(t.albumId)) varied.add(t);
        if (varied.length >= 11) break;
      }
      return [?pick, ...varied];
    case HomeTab.recent:
      final played = lib.tracks.where((t) => t.lastPlayedMs != null).toList()
        ..sort((a, b) => b.lastPlayedMs!.compareTo(a.lastPlayedMs!));
      if (played.isNotEmpty) return played.take(20).toList();
      return (lib.tracks.toList()..sort((a, b) => b.dateAddedSec.compareTo(a.dateAddedSec))).take(20).toList();
    case HomeTab.top:
      return (lib.tracks.where((t) => t.playCount > 0).toList()..sort((a, b) => b.playCount.compareTo(a.playCount)))
          .take(20)
          .toList();
  }
});

// ── Greeting line (section 11) ────────────────────────────────────────────

final bundledQuotesProvider = FutureProvider<List<String>>((ref) async {
  final raw = await rootBundle.loadString('assets/quotes/motivation_en.json');
  return (jsonDecode(raw) as List).cast<String>();
});

class QuoteNotifier extends Notifier<String?> {
  @override
  String? build() {
    final bundled = ref.watch(bundledQuotesProvider).value;
    if (bundled == null) return null;
    return _pick(bundled);
  }

  String _pick(List<String> bundled) {
    final s = ref.read(settingsProvider);
    final q = pickQuote(bundled: bundled, custom: s.customQuotes, shownAt: s.quoteShownAt, pinned: s.pinnedQuote);
    Future.microtask(() => ref.read(settingsProvider.notifier).update((x) => x.copyWith(quoteShownAt: q.shownAt)));
    return q.text;
  }

  /// Pull-to-refresh / after editing lines.
  void refresh() {
    final bundled = ref.read(bundledQuotesProvider).value;
    if (bundled != null) state = _pick(bundled);
  }
}

final quoteProvider = NotifierProvider<QuoteNotifier, String?>(QuoteNotifier.new);
