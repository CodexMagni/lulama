import '../../data/models/track.dart';

/// Folder rules and browsing. Paths come from the phone's media index;
/// nothing on the phone is moved or deleted, songs are only shown or hidden.

/// The folder a song's file is in, or null when the phone gives no path.
String? folderOf(Track t) {
  final p = t.path ?? (t.uri.startsWith('/') ? t.uri : null);
  if (p == null) return null;
  final i = p.lastIndexOf('/');
  return i <= 0 ? null : p.substring(0, i);
}

/// True when [path] is [folder] or inside it ("/a/b" is in "/a", "/ab" isn't).
bool isWithin(String path, String folder) {
  final f = folder.endsWith('/') ? folder.substring(0, folder.length - 1) : folder;
  return path == f || path.startsWith('$f/');
}

class FolderRules {
  const FolderRules({this.include = const [], this.exclude = const []});

  /// When not empty, only songs in these folders are shown.
  final List<String> include;

  /// Songs in these folders are hidden (wins over [include]).
  final List<String> exclude;

  bool get isEmpty => include.isEmpty && exclude.isEmpty;

  /// Songs without a known folder are always shown.
  bool allows(Track t) {
    final f = folderOf(t);
    if (f == null) return true;
    if (exclude.any((e) => isWithin(f, e))) return false;
    return include.isEmpty || include.any((i) => isWithin(f, i));
  }

  List<Track> apply(List<Track> tracks) => isEmpty ? tracks : [for (final t in tracks) if (allows(t)) t];
}

/// One row in the folder browser: a subfolder and how many songs are in it
/// (at any depth).
class FolderEntry {
  const FolderEntry(this.path, this.songs);
  final String path;
  final int songs;
  String get name => path.substring(path.lastIndexOf('/') + 1);
}

/// What's in [dir]: its subfolders that hold music (at any depth), and the
/// songs directly inside it. With [dir] null, starts at the deepest folder
/// that holds everything (e.g. /storage/emulated/0).
({String dir, List<FolderEntry> folders, List<Track> songs}) browseFolder(List<Track> tracks, [String? dir]) {
  final withFolder = [for (final t in tracks) if (folderOf(t) case final f?) (f, t)];
  final root = dir ?? commonRoot([for (final (f, _) in withFolder) f]);
  final counts = <String, int>{};
  final songs = <Track>[];
  for (final (f, t) in withFolder) {
    if (f == root) {
      songs.add(t);
    } else if (isWithin(f, root)) {
      final rest = f.substring(root.length + 1);
      final child = '$root/${rest.split('/').first}';
      counts[child] = (counts[child] ?? 0) + 1;
    }
  }
  final folders = [for (final MapEntry(:key, :value) in counts.entries) FolderEntry(key, value)]
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  songs.sort((a, b) => a.trackNo != b.trackNo && a.trackNo > 0 && b.trackNo > 0 ? a.trackNo.compareTo(b.trackNo) : a.title.toLowerCase().compareTo(b.title.toLowerCase()));
  return (dir: root, folders: folders, songs: songs);
}

/// The deepest folder that contains all of [folders] ('' when none).
String commonRoot(List<String> folders) {
  if (folders.isEmpty) return '';
  var parts = folders.first.split('/');
  for (final f in folders.skip(1)) {
    final p = f.split('/');
    var n = 0;
    while (n < parts.length && n < p.length && parts[n] == p[n]) {
      n++;
    }
    parts = parts.sublist(0, n);
  }
  // If every song sits in one folder, show that folder's parent so the
  // folder itself appears as a row.
  final root = parts.join('/');
  if (folders.every((f) => f == root)) {
    final i = root.lastIndexOf('/');
    return i <= 0 ? root : root.substring(0, i);
  }
  return root;
}
