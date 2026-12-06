import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/library_repository.dart';

/// Saved lyrics by song, read once while Search is open. Tests replace it.
final lyricsIndexProvider = FutureProvider.autoDispose<Map<int, String>>((ref) => ref.watch(dbProvider).allLyrics());
