/// What the player does when a song can't be played (deleted, moved, on a
/// removed SD card, corrupt or unsupported).
enum BrokenSongAction { skip, stop }

/// Skip to the next song while there is one, but stop once every song in
/// the queue has failed in a row. Without that limit, Repeat all (where
/// there is always a "next") would skip round a queue of missing files for
/// ever.
BrokenSongAction onBrokenSong({required bool hasNext, required int failedInARow, required int queueLength}) =>
    hasNext && failedInARow < queueLength ? BrokenSongAction.skip : BrokenSongAction.stop;

/// The message shown for a broken song. Names the song (shown only on this
/// phone) but never its file path.
String brokenSongMessage(String? title, BrokenSongAction action, {bool allFailed = false}) {
  if (allFailed) return "None of the songs in this queue can be played. They may have been moved, deleted or be on a removed SD card.";
  final what = title == null ? 'this song' : '"$title"';
  return action == BrokenSongAction.skip ? "Couldn't play $what · skipped" : "Couldn't play $what";
}
