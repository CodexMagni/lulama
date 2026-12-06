import 'dart:io';
import 'dart:isolate';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/widgets/reduce_effects.dart';
import '../db/database.dart';
import '../../core/logic/folders.dart';
import '../models/track.dart';
import '../sources/art_cache.dart';
import '../sources/media_scanner.dart';
import 'scan_diff.dart';
import 'settings_repository.dart';

final dbProvider = Provider<LulamaDb>((_) => throw UnimplementedError('overridden in bootstrap'));
final scannerProvider = Provider<MediaScanner>((_) => MediaScanner());

/// Battery Saver, battery level and charging (Android), live.
final powerStateProvider = StreamProvider<PowerState>((ref) => ref.watch(scannerProvider).powerState());

/// Effects off: by hand, or with Battery Saver when that option is on.
final reduceEffectsProvider = Provider<bool>((ref) {
  final (setting, withSaver) = ref.watch(settingsProvider.select((s) => (s.reduceEffects, s.reduceEffectsWithSaver)));
  final saverOn = ref.watch(powerStateProvider.select((p) => p.value?.saver ?? false));
  return ReduceEffects.decide(setting: setting, withSaver: withSaver, saverOn: saverOn);
});
final artCacheProvider = Provider<ArtCache>((_) => throw UnimplementedError('overridden in bootstrap'));

enum SortMode { name, artist, dateAdded, mostPlayed, shortest, longest }

extension SortModeLabel on SortMode {
  String get label => switch (this) {
        SortMode.name => 'Name',
        SortMode.artist => 'Artist',
        SortMode.dateAdded => 'Date added',
        SortMode.mostPlayed => 'Most played',
        SortMode.shortest => 'Shortest first',
        SortMode.longest => 'Longest first',
      };
}

/// Song-length filter for lists.
enum DurationFilter { any, under3, from3to5, from5to10, over10 }

extension DurationFilterLabel on DurationFilter {
  String get label => switch (this) {
        DurationFilter.any => 'Any length',
        DurationFilter.under3 => 'Under 3 min',
        DurationFilter.from3to5 => '3–5 min',
        DurationFilter.from5to10 => '5–10 min',
        DurationFilter.over10 => 'Over 10 min',
      };

  /// Whether a song of [ms] milliseconds fits. Ranges include their lower
  /// bound and exclude the upper, so every song lands in exactly one range.
  bool matches(int ms) {
    const min = 60000;
    return switch (this) {
      DurationFilter.any => true,
      DurationFilter.under3 => ms < 3 * min,
      DurationFilter.from3to5 => ms >= 3 * min && ms < 5 * min,
      DurationFilter.from5to10 => ms >= 5 * min && ms < 10 * min,
      DurationFilter.over10 => ms >= 10 * min,
    };
  }
}

List<Track> filterByDuration(List<Track> ts, DurationFilter f) =>
    f == DurationFilter.any ? ts : ts.where((t) => f.matches(t.durationMs)).toList();

@immutable
class LibraryState {
  const LibraryState({
    this.tracks = const [],
    this.byId = const {},
    this.albums = const [],
    this.artists = const [],
    this.albumById = const {},
    this.artistByName = const {},
    this.loaded = false,
    this.scanning = false,
    this.lastNewCount,
  });

  /// All songs, sorted by title.
  final List<Track> tracks;
  final Map<int, Track> byId;
  final List<Album> albums;
  final List<Artist> artists;

  /// O(1) lookups (album and artist pages, voice, home).
  final Map<int, Album> albumById;
  final Map<String, Artist> artistByName;
  final bool loaded;
  final bool scanning;
  final int? lastNewCount;

  bool get isEmpty => tracks.isEmpty;
  Album? album(int id) => albumById[id];
  Artist? artist(String name) => artistByName[name];

  List<Track> resolve(Iterable<int> ids) => [for (final id in ids) ?byId[id]];

  LibraryState copyWith({bool? scanning, int? lastNewCount}) => LibraryState(
        tracks: tracks,
        byId: byId,
        albums: albums,
        artists: artists,
        albumById: albumById,
        artistByName: artistByName,
        loaded: loaded,
        scanning: scanning ?? this.scanning,
        lastNewCount: lastNewCount ?? this.lastNewCount,
      );

  static LibraryState from(List<Track> raw, {bool scanning = false, int? lastNewCount}) {
    final tracks = _sortedBy(raw, (t) => t.title);
    final byAlbum = <int, List<Track>>{};
    final byArtist = <String, List<Track>>{};
    for (final t in tracks) {
      (byAlbum[t.albumId] ??= []).add(t);
      (byArtist[t.artist] ??= []).add(t);
    }
    final albums = [
      for (final e in byAlbum.entries)
        Album(
          id: e.key,
          title: e.value.first.album,
          artist: _albumArtist(e.value),
          tracks: e.value..sort((a, b) => a.trackNo != b.trackNo ? a.trackNo.compareTo(b.trackNo) : a.title.compareTo(b.title)),
        ),
    ];
    final sortedAlbums = _sortedBy(albums, (a) => a.title);
    final artists = _sortedBy([for (final e in byArtist.entries) Artist(name: e.key, tracks: e.value)], (a) => a.name);
    return LibraryState(
      tracks: tracks,
      byId: {for (final t in tracks) t.id: t},
      albums: sortedAlbums,
      artists: artists,
      albumById: {for (final a in sortedAlbums) a.id: a},
      artistByName: {for (final a in artists) a.name: a},
      loaded: true,
      scanning: scanning,
      lastNewCount: lastNewCount,
    );
  }

  /// Below this many songs, grouping is quicker than starting a worker.
  static const isolateThreshold = 500;

  /// [from], off the UI thread for real libraries: grouping and sorting
  /// thousands of songs runs in a short-lived isolate, so scrolling and
  /// animations never stall while the library rebuilds.
  static Future<LibraryState> build(List<Track> raw, {bool scanning = false, int? lastNewCount}) {
    if (raw.length < isolateThreshold) return Future.value(from(raw, scanning: scanning, lastNewCount: lastNewCount));
    return Isolate.run(() => from(raw, scanning: scanning, lastNewCount: lastNewCount), debugName: 'library-build');
  }

  /// Replaces songs whose sort keys (title, artist, album, track no.) are
  /// unchanged — likes and play counts. Keeps every order as is, rebuilds
  /// only the affected album and artist, and skips the full re-sort.
  LibraryState patched(Map<int, Track> changed) {
    if (changed.isEmpty) return this;
    Track sub(Track t) => changed[t.id] ?? t;
    final albumIds = {for (final t in changed.values) t.albumId};
    final artistNames = {for (final t in changed.values) t.artist};
    final newAlbums = [
      for (final a in albums)
        albumIds.contains(a.id) ? Album(id: a.id, title: a.title, artist: a.artist, tracks: a.tracks.map(sub).toList()) : a,
    ];
    final newArtists = [
      for (final a in artists)
        artistNames.contains(a.name) ? Artist(name: a.name, tracks: a.tracks.map(sub).toList()) : a,
    ];
    return LibraryState(
      tracks: tracks.map(sub).toList(),
      byId: {...byId, ...changed},
      albums: newAlbums,
      artists: newArtists,
      albumById: {for (final a in newAlbums) a.id: a},
      artistByName: {for (final a in newArtists) a.name: a},
      loaded: loaded,
      scanning: scanning,
      lastNewCount: lastNewCount,
    );
  }

  static String _albumArtist(List<Track> ts) {
    final counts = <String, int>{};
    for (final t in ts) {
      counts[t.artist] = (counts[t.artist] ?? 0) + 1;
    }
    if (counts.length > 2) return 'Various artists';
    return counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
  }
}

/// Case-insensitive sort that lowercases each key once (not per compare).
/// Ties keep input order, so pre-sorted input acts as a secondary key.
List<E> _sortedBy<E>(List<E> items, String Function(E) key) {
  final keyed = [for (var i = 0; i < items.length; i++) (key(items[i]).toLowerCase(), i, items[i])];
  keyed.sort((a, b) {
    final c = a.$1.compareTo(b.$1);
    return c != 0 ? c : a.$2.compareTo(b.$2);
  });
  return [for (final k in keyed) k.$3];
}

List<Track> sortTracks(List<Track> ts, SortMode mode) {
  final out = [...ts];
  switch (mode) {
    case SortMode.name:
      break; // already by title
    case SortMode.artist:
      // Input is already title-ordered and the sort is stable-by-key.
      return _sortedBy(out, (t) => t.artist);
    case SortMode.dateAdded:
      out.sort((a, b) => b.dateAddedSec.compareTo(a.dateAddedSec));
    case SortMode.mostPlayed:
      out.sort((a, b) => b.playCount.compareTo(a.playCount));
    case SortMode.shortest:
      out.sort((a, b) => a.durationMs.compareTo(b.durationMs));
    case SortMode.longest:
      out.sort((a, b) => b.durationMs.compareTo(a.durationMs));
  }
  return out;
}

enum ScanPermission { granted, denied, permanentlyDenied }

class LibraryNotifier extends Notifier<LibraryState> {
  LulamaDb get _db => ref.read(dbProvider);

  @override
  LibraryState build() {
    Future.microtask(load);
    // Changing which folders to show reloads the library (nothing on the
    // phone or in the database changes).
    ref.listen(settingsProvider.select((s) => (s.includedFolders, s.excludedFolders)), (_, _) => load());
    return const LibraryState();
  }

  FolderRules get _rules {
    final s = ref.read(settingsProvider);
    return FolderRules(include: s.includedFolders, exclude: s.excludedFolders);
  }

  /// Counts library rebuilds so a slower, older one never overwrites a
  /// newer result.
  int _generation = 0;

  /// Rebuilds groups and sorting from [tracks] off the UI thread, keeping
  /// the scanning flag and new-song count unless given.
  Future<void> _rebuild(List<Track> tracks, {int? lastNewCount}) async {
    final gen = ++_generation;
    final next = await LibraryState.build(_rules.apply(tracks), scanning: state.scanning, lastNewCount: lastNewCount ?? state.lastNewCount);
    if (gen == _generation) state = next.copyWith(scanning: state.scanning);
  }

  Future<void> load() async => _rebuild(await _db.allTracks());

  /// Swaps out a few songs without reloading the whole library: drops
  /// [removed] ids, then reads just the [fresh] ids back (with their likes,
  /// plays and tag edits) and regroups off the UI thread.
  Future<void> _replace({Set<int> removed = const {}, List<int> fresh = const [], int? lastNewCount}) async {
    final drop = {...removed, ...fresh};
    final kept = [for (final t in state.tracks) if (!drop.contains(t.id)) t];
    final added = await _db.tracksByIds(fresh);
    await _rebuild([...kept, ...added], lastNewCount: lastNewCount);
  }

  static Future<ScanPermission> requestPermission() async {
    if (!Platform.isAndroid && !Platform.isIOS) return ScanPermission.granted;
    final List<Permission> perms;
    if (Platform.isIOS) {
      perms = [Permission.mediaLibrary];
    } else {
      // Android 13+ uses READ_MEDIA_AUDIO; older versions use storage.
      perms = [Permission.audio, Permission.storage];
    }
    final results = await perms.request();
    if (results.values.any((s) => s.isGranted || s.isLimited)) return ScanPermission.granted;
    if (results.values.any((s) => s.isPermanentlyDenied)) return ScanPermission.permanentlyDenied;
    return ScanPermission.denied;
  }

  static Future<bool> hasPermission() async {
    if (Platform.isIOS) return Permission.mediaLibrary.isGranted;
    if (!Platform.isAndroid) return true;
    return await Permission.audio.isGranted || await Permission.storage.isGranted;
  }

  /// Scans the phone. Returns the number of songs found, or null when
  /// permission is missing.
  Future<int?> scan() async {
    if (state.scanning) return state.tracks.length;
    if (!await hasPermission()) return null;
    state = state.copyWith(scanning: true);
    try {
      final settings = ref.read(settingsProvider);
      final found = await ref.read(scannerProvider).scan(minDurationMs: settings.minSongSeconds * 1000);
      // Only what changed is written and re-read; an unchanged phone means
      // no database writes and no library rebuild at all.
      final diff = diffScan(stored: await _db.storedScan(), found: found);
      ref.read(settingsProvider.notifier).update((s) => s.copyWith(lastScanAtMs: DateTime.now().millisecondsSinceEpoch));
      if (diff.isEmpty) {
        state = state.copyWith(lastNewCount: 0);
        return found.length;
      }
      await _db.applyScan(upserts: [...diff.added, ...diff.changed], removedIds: diff.removedIds);
      await ref.read(artCacheProvider).forgetAlbums(diff.touchedAlbums);
      await _replace(
        removed: {...diff.removedIds, for (final t in diff.changed) t.id},
        fresh: [for (final t in [...diff.added, ...diff.changed]) t.id],
        lastNewCount: diff.added.length,
      );
      return found.length;
    } finally {
      if (state.scanning) state = state.copyWith(scanning: false);
    }
  }

  /// "Import files": copies audio into the app and reads its tags natively.
  Future<int> importFiles() async {
    final res = await FilePicker.pickFiles(type: FileType.audio);
    if (res.isEmpty) return 0;
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'music'));
    await dir.create(recursive: true);
    final imported = <Track>[];
    for (final f in res) {
      final src = f.path;
      if (src == null) continue;
      final dest = p.join(dir.path, p.basename(src));
      if (!await File(dest).exists()) await File(src).copy(dest);
      final tags = await ref.read(scannerProvider).readTags(dest) ?? const {};
      final title = (tags['title'] as String?)?.trim();
      final artist = (tags['artist'] as String?)?.trim();
      final album = (tags['album'] as String?)?.trim();
      final albumName = (album == null || album.isEmpty) ? 'Imported' : album;
      final artistName = (artist == null || artist.isEmpty) ? 'Unknown artist' : artist;
      imported.add(Track(
        id: -((dest.hashCode & 0x3fffffff) + 1),
        uri: Uri.file(dest).toString(),
        path: dest,
        title: (title == null || title.isEmpty) ? p.basenameWithoutExtension(dest) : title,
        artist: artistName,
        album: albumName,
        albumId: -(('$albumName|$artistName'.hashCode & 0x3fffffff) + 1),
        durationMs: (tags['duration'] as num?)?.toInt() ?? 0,
        dateAddedSec: DateTime.now().millisecondsSinceEpoch ~/ 1000,
        mime: p.extension(dest).replaceFirst('.', 'audio/'),
        sizeBytes: await File(dest).length(),
      ));
    }
    await _db.insertImportedAll(imported);
    await _replace(fresh: [for (final t in imported) t.id]);
    return imported.length;
  }

  void _patch(int id, Track Function(Track) f) {
    final t = state.byId[id];
    if (t == null) return;
    state = state.patched({id: f(t)});
  }

  Future<void> setLiked(int id, bool liked) async {
    _patch(id, (t) => t.copyWith(liked: liked));
    await _db.setLiked(id, liked);
  }

  Future<void> toggleLike(int id) => setLiked(id, !(state.byId[id]?.liked ?? false));

  Future<void> recordPlay(int id) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    _patch(id, (t) => t.copyWith(playCount: t.playCount + 1, lastPlayedMs: now));
    await _db.recordPlay(id, now);
  }

  Future<void> editTags(int id, {required String title, required String artist, required String album}) async {
    await _db.saveTagEdit(id, title: title, artist: artist, album: album);
    await _replace(fresh: [id]);
  }
}

final libraryProvider = NotifierProvider<LibraryNotifier, LibraryState>(LibraryNotifier.new);

// ── Playlists ──────────────────────────────────────────────────────────────

class PlaylistsNotifier extends Notifier<List<Playlist>> {
  LulamaDb get _db => ref.read(dbProvider);

  @override
  List<Playlist> build() {
    Future.microtask(reload);
    return const [];
  }

  Future<void> reload() async => state = await _db.playlists();

  Future<int> create(String name, [List<int> ids = const []]) async {
    final id = await _db.createPlaylist(name.trim().isEmpty ? 'New playlist' : name.trim(), ids);
    await reload();
    return id;
  }

  Future<void> rename(int id, String name) async {
    if (name.trim().isEmpty) return;
    await _db.renamePlaylist(id, name.trim());
    await reload();
  }

  Future<void> delete(int id) async {
    await _db.deletePlaylist(id);
    await reload();
  }

  Future<void> toggleLike(int id) async {
    final pl = state.firstWhere((p) => p.id == id);
    await _db.likePlaylist(id, !pl.liked);
    await reload();
  }

  Future<void> setTracks(int id, List<int> ids) async {
    state = [for (final p in state) p.id == id ? p.copyWith(trackIds: ids) : p];
    await _db.setPlaylistTracks(id, ids);
  }

  Future<void> add(int id, Iterable<int> trackIds) async {
    final pl = state.firstWhere((p) => p.id == id);
    await setTracks(id, [...pl.trackIds, ...trackIds.where((t) => !pl.trackIds.contains(t))]);
  }

  Future<void> reorder(int oldIndex, int newIndex) async {
    final list = [...state];
    final item = list.removeAt(oldIndex);
    list.insert(newIndex, item);
    state = list;
    await _db.reorderPlaylists(list.map((p) => p.id).toList());
  }
}

final playlistsProvider = NotifierProvider<PlaylistsNotifier, List<Playlist>>(PlaylistsNotifier.new);
