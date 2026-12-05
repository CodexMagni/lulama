import 'dart:math' as math;

import '../../data/models/track.dart';
import 'search_text.dart';

// LULAMA's search engine: an index built once per library, scored per query.
//
// Ranking (highest first), as tiers plus a 0–1 quality inside each tier:
//   6 exact song title · 5 exact artist · 4 exact album (or playlist / genre)
//   3 strong partial (every word found: whole, start of word, or inside a
//     run-together word) · 2 typo / sound-alike · 1 related details (genre,
//     folder, file name, year, track number).

enum _Kind { title, artist, album, playlist, genre, related }

class _Field {
  _Field(this.kind, String raw) : n = normalizeText(raw);
  final _Kind kind;
  final NormText n;
}

class _Doc<T> {
  _Doc(this.item, this.fields, {this.boost = 0});
  final T item;
  final List<_Field> fields;

  /// Tiny tie-breaker (favourites, plays) inside the same quality.
  final double boost;
}

/// A genre as found in the library, with its songs.
class GenreHit {
  const GenreHit(this.name, this.count);
  final String name;
  final int count;
}

class SearchResults {
  const SearchResults({
    this.songs = const [],
    this.artists = const [],
    this.albums = const [],
    this.playlists = const [],
    this.genres = const [],
    this.order = const [],
    this.didYouMean,
    this.alternatives = const [],
    this.closest = false,
  });

  final List<Track> songs;
  final List<Artist> artists;
  final List<Album> albums;
  final List<Playlist> playlists;
  final List<GenreHit> genres;

  /// Section names ('songs', 'artists', …) with the strongest match first.
  final List<String> order;

  /// A corrected search worth offering ("Did you mean …?").
  final String? didYouMean;

  /// Other names close to what was typed.
  final List<String> alternatives;

  /// True when nothing matched properly and these are the closest items.
  final bool closest;

  bool get isEmpty => songs.isEmpty && artists.isEmpty && albums.isEmpty && playlists.isEmpty && genres.isEmpty;

  static const empty = SearchResults();
}

class _Scored<T> {
  _Scored(this.item, this.score);
  final T item;
  final double score;
}

class SearchIndex {
  SearchIndex._(this._songs, this._artists, this._albums, this._playlists, this._genres, this._vocab);

  final List<_Doc<Track>> _songs;
  final List<_Doc<Artist>> _artists;
  final List<_Doc<Album>> _albums;
  final List<_Doc<Playlist>> _playlists;
  final List<_Doc<GenreHit>> _genres;

  /// Every distinct library word → (how often it appears, its sound key).
  final Map<String, (int, String)> _vocab;

  /// Builds the index. Runs once per library change, never per keystroke.
  factory SearchIndex.build({
    required List<Track> tracks,
    required List<Artist> artists,
    required List<Album> albums,
    List<Playlist> playlists = const [],
  }) {
    final songs = <_Doc<Track>>[];
    for (final t in tracks) {
      final path = t.path ?? '';
      final slash = path.lastIndexOf('/');
      final file = slash >= 0 ? path.substring(slash + 1) : path;
      final dot = file.lastIndexOf('.');
      final folderPath = slash > 0 ? path.substring(0, slash) : '';
      final folder = folderPath.substring(folderPath.lastIndexOf('/') + 1);
      songs.add(_Doc(
        t,
        [
          _Field(_Kind.title, t.title),
          _Field(_Kind.artist, t.artist),
          _Field(_Kind.album, t.album),
          if (t.genre != null && t.genre!.isNotEmpty) _Field(_Kind.related, t.genre!),
          if (folder.isNotEmpty) _Field(_Kind.related, folder),
          if (file.isNotEmpty) _Field(_Kind.related, dot > 0 ? file.substring(0, dot) : file),
          if (t.year > 0) _Field(_Kind.related, '${t.year}'),
          if (t.number > 0) _Field(_Kind.related, 'track ${t.number}'),
        ],
        boost: (t.liked ? 0.004 : 0) + math.min(t.playCount, 100) / 50000,
      ));
    }

    // Genres: one entry per spelling family ("Hip-Hop" = "Hip Hop").
    final genreCount = <String, Map<String, int>>{};
    for (final t in tracks) {
      final g = t.genre?.trim();
      if (g == null || g.isEmpty) continue;
      final key = normalizeText(g).compact;
      if (key.isEmpty) continue;
      final spellings = genreCount.putIfAbsent(key, () => {});
      spellings[g] = (spellings[g] ?? 0) + 1;
    }
    final genres = <_Doc<GenreHit>>[
      for (final spellings in genreCount.values)
        () {
          final best = spellings.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
          final total = spellings.values.fold(0, (a, b) => a + b);
          return _Doc(GenreHit(best, total), [_Field(_Kind.genre, best)]);
        }(),
    ];

    final index = SearchIndex._(
      songs,
      [for (final a in artists) _Doc(a, [_Field(_Kind.artist, a.name)], boost: math.min(a.plays, 200) / 100000)],
      [
        for (final a in albums)
          _Doc(a, [
            _Field(_Kind.album, a.title),
            _Field(_Kind.related, a.artist),
            if (a.year > 0) _Field(_Kind.related, '${a.year}'),
          ]),
      ],
      [for (final p in playlists) _Doc(p, [_Field(_Kind.playlist, p.name)])],
      genres,
      {},
    );
    for (final doc in [...index._songs, ...index._artists, ...index._albums, ...index._playlists, ...index._genres]) {
      for (final f in doc.fields) {
        for (final w in f.n.tokens) {
          final e = index._vocab[w];
          index._vocab[w] = (e == null ? 1 : e.$1 + 1, e?.$2 ?? soundKey(w));
        }
      }
    }
    return index;
  }

  /// Searches everything. [limits]: songs, artists, albums, playlists, genres.
  SearchResults search(String raw, {int songs = 60, int others = 12}) {
    final q = normalizeText(raw);
    if (q.isEmpty) return SearchResults.empty;
    final r = _run(q, songs: songs, others: others);
    final best = r.$2;

    // Typos: offer the corrected search when the match is weak or missing.
    String? didYouMean;
    final alternatives = <String>[];
    if (best < 3) {
      final corrected = _correct(q);
      if (corrected != null) {
        final fixed = _run(corrected, songs: songs, others: others);
        if (!fixed.$1.isEmpty && fixed.$2 > best) {
          didYouMean = _topName(fixed.$1, corrected);
          if (r.$1.isEmpty) {
            return _withHints(fixed.$1, didYouMean: didYouMean, alternatives: _names(fixed.$1, except: didYouMean));
          }
        }
      }
    }
    if (!r.$1.isEmpty) {
      if (best < 3) alternatives.addAll(_names(r.$1, except: didYouMean));
      return _withHints(r.$1, didYouMean: didYouMean, alternatives: alternatives);
    }

    // Nothing at all: the closest titles, artists and albums, if any are
    // reasonably close (never unrelated filler).
    return _closest(q, songs: math.min(songs, 10));
  }

  SearchResults _withHints(SearchResults r, {String? didYouMean, List<String> alternatives = const []}) => SearchResults(
        songs: r.songs,
        artists: r.artists,
        albums: r.albums,
        playlists: r.playlists,
        genres: r.genres,
        order: r.order,
        didYouMean: didYouMean,
        alternatives: alternatives.take(4).toList(),
        closest: r.closest,
      );

  /// Scores every entity; returns results and the best score seen.
  (SearchResults, double) _run(NormText q, {required int songs, required int others}) {
    final scores = _wordScores(q);
    List<_Scored<T>> rank<T>(List<_Doc<T>> docs, int limit) {
      final out = <_Scored<T>>[];
      for (final d in docs) {
        final s = _scoreDoc(q, d, scores);
        if (s > 0) out.add(_Scored(d.item, s + d.boost));
      }
      out.sort((a, b) => b.score.compareTo(a.score));
      return out.length > limit ? out.sublist(0, limit) : out;
    }

    final s = rank(_songs, songs);
    final ar = rank(_artists, others);
    final al = rank(_albums, others);
    final pl = rank(_playlists, others);
    final ge = rank(_genres, others);

    // Sections in order of their best match. A song can match on its artist
    // or album name too; when that ties, the artist or album itself leads
    // (exact title > exact artist > exact album).
    final sections = <(String, double)>[
      if (s.isNotEmpty) ('songs', s.first.score),
      if (ar.isNotEmpty) ('artists', ar.first.score + 0.02),
      if (al.isNotEmpty) ('albums', al.first.score + 0.015),
      if (pl.isNotEmpty) ('playlists', pl.first.score + 0.01),
      if (ge.isNotEmpty) ('genres', ge.first.score + 0.01),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    final best = sections.isEmpty ? 0.0 : sections.first.$2;
    return (
      SearchResults(
        songs: [for (final x in s) x.item],
        artists: [for (final x in ar) x.item],
        albums: [for (final x in al) x.item],
        playlists: [for (final x in pl) x.item],
        genres: [for (final x in ge) x.item],
        order: [for (final x in sections) x.$1],
      ),
      best,
    );
  }

  /// For each typed word, every library word it matches and how well.
  /// Runs over the vocabulary once per query, not once per song.
  List<Map<String, double>> _wordScores(NormText q) {
    final out = <Map<String, double>>[];
    for (var i = 0; i < q.tokens.length; i++) {
      final qt = q.tokens[i];
      final typing = i == q.tokens.length - 1;
      final m = <String, double>{};
      if (isNumeric(qt)) {
        if (_vocab.containsKey(qt)) m[qt] = 1;
      } else {
        // A word that exists in the library was meant as written: only
        // exact and start-of-word matches ("star" shouldn't find "stat").
        // Typos and sound-alikes are for words the library doesn't have.
        final real = _vocab.containsKey(qt);
        for (final e in _vocab.entries) {
          final s = wordScore(qt, e.key, typing: typing, wordSound: e.value.$2);
          if (s <= 0) continue;
          if (real && s < 0.86) continue;
          m[e.key] = s;
        }
      }
      out.add(m);
    }
    return out;
  }

  double _scoreDoc<T>(NormText q, _Doc<T> d, List<Map<String, double>> scores) {
    var best = 0.0;
    // Words spread over several fields ("kabza amapiano", "love 2023").
    final pooled = List<double>.filled(q.tokens.length, 0);
    var primaryHit = false;
    for (final f in d.fields) {
      final m = _matchField(q, f.n, scores);
      if (m == null) {
        _pool(q, f, scores, pooled);
        continue;
      }
      final (strength, quality) = m;
      final tier = switch (f.kind) {
        _Kind.related => 1,
        _ when strength == 2 => switch (f.kind) {
            _Kind.title => 6,
            _Kind.artist => 5,
            _ => 4,
          },
        _ when strength == 1 => 3,
        _ => 2,
      };
      final s = tier + quality * 0.99;
      if (s > best) best = s;
      if (f.kind != _Kind.related) primaryHit = true;
      _pool(q, f, scores, pooled);
    }
    if (q.tokens.length > 1 && pooled.every((p) => p > 0)) {
      final strong = pooled.every((p) => p >= 0.85);
      final mean = pooled.reduce((a, b) => a + b) / pooled.length;
      final s = (strong && (primaryHit || _poolPrimary(q, d, scores)) ? 3 : 2) + mean * 0.9;
      if (s > best) best = s;
    }
    return best;
  }

  bool _poolPrimary<T>(NormText q, _Doc<T> d, List<Map<String, double>> scores) {
    for (final f in d.fields) {
      if (f.kind == _Kind.related) continue;
      for (var i = 0; i < q.tokens.length; i++) {
        if (_tokenScore(q.tokens[i], f.n, scores[i]) > 0) return true;
      }
    }
    return false;
  }

  void _pool(NormText q, _Field f, List<Map<String, double>> scores, List<double> pooled) {
    for (var i = 0; i < q.tokens.length; i++) {
      final s = _tokenScore(q.tokens[i], f.n, scores[i]);
      if (s > pooled[i]) pooled[i] = s;
    }
  }

  /// Best score for one typed word inside a field: any of its words, or
  /// inside the field written without spaces ("lovesong" in "Love-Song").
  double _tokenScore(String qt, NormText field, Map<String, double> wordScores) {
    var best = 0.0;
    for (final w in field.tokens) {
      final s = wordScores[w];
      if (s != null && s > best) best = s;
    }
    if (best < 0.85 && qt.length >= 3 && !isNumeric(qt) && field.compact.contains(qt)) {
      best = qt == field.compact ? 1 : 0.85;
    }
    return best;
  }

  /// (strength, quality): strength 2 = exact, 1 = strong partial, 0 = typo.
  (int, double)? _matchField(NormText q, NormText f, List<Map<String, double>> scores) {
    if (f.isEmpty) return null;
    if (q.compact == f.compact) return (2, 1.0);
    final per = <double>[];
    for (var i = 0; i < q.tokens.length; i++) {
      final s = _tokenScore(q.tokens[i], f, scores[i]);
      if (s <= 0) break;
      per.add(s);
    }
    if (per.length == q.tokens.length) {
      final mean = per.reduce((a, b) => a + b) / per.length;
      // Prefer fields that the query mostly covers, in the same order.
      final coverage = math.min(1.0, q.compact.length / f.compact.length);
      var quality = mean * (0.8 + 0.2 * coverage);
      if (f.text.contains(q.text)) quality = math.min(1, quality + 0.04);
      if (f.compact.startsWith(q.compact)) quality = math.min(1, quality + 0.04);
      return (per.every((s) => s >= 0.85) ? 1 : 0, quality);
    }
    // The whole query run together inside the field ("maphoris" in "djmaphorisa").
    if (q.compact.length >= 4 && f.compact.contains(q.compact) && !q.tokens.any(isNumeric)) {
      return (1, 0.75);
    }
    // A typo in a several-word query, judged on the whole phrase.
    if (q.tokens.length > 1 && !q.tokens.any(isNumeric)) {
      final typos = allowedTypos(q.compact.length);
      if (editDistance(q.compact, f.compact, typos) <= typos) return (0, 0.62);
    }
    return null;
  }

  /// The query with misspelt words swapped for the closest library word.
  NormText? _correct(NormText q) {
    var changed = false;
    final out = <String>[];
    for (final qt in q.tokens) {
      if (isNumeric(qt) || qt.length < 3 || _vocab.containsKey(qt)) {
        out.add(qt);
        continue;
      }
      final limit = allowedTypos(qt.length) + 1;
      String? pick;
      var pickD = limit + 1;
      var pickN = 0;
      for (final e in _vocab.entries) {
        final w = e.key;
        if (isNumeric(w) || (w.length - qt.length).abs() > limit) continue;
        final d = editDistance(qt, w, limit);
        if (d < pickD || (d == pickD && e.value.$1 > pickN)) {
          pick = w;
          pickD = d;
          pickN = e.value.$1;
        }
      }
      if (pick != null && pickD <= limit) {
        out.add(pick);
        changed = true;
      } else {
        out.add(qt);
      }
    }
    return changed ? NormText(out) : null;
  }

  /// The display name of the strongest result.
  String _topName(SearchResults r, NormText fallback) {
    for (final section in r.order) {
      switch (section) {
        case 'songs':
          return r.songs.first.title;
        case 'artists':
          return r.artists.first.name;
        case 'albums':
          return r.albums.first.title;
        case 'playlists':
          return r.playlists.first.name;
        case 'genres':
          return r.genres.first.name;
      }
    }
    return fallback.text;
  }

  List<String> _names(SearchResults r, {String? except}) {
    final seen = <String>{if (except != null) normalizeText(except).compact};
    final out = <String>[];
    void add(String name) {
      if (out.length < 4 && seen.add(normalizeText(name).compact)) out.add(name);
    }

    for (final a in r.artists.take(2)) {
      add(a.name);
    }
    for (final a in r.albums.take(2)) {
      add(a.title);
    }
    for (final t in r.songs.take(3)) {
      add(t.title);
    }
    return out;
  }

  /// Last resort: items whose title, artist or album is spelt close to the
  /// query as a whole. Only reasonably close ones (≥ 55 % similar).
  SearchResults _closest(NormText q, {required int songs}) {
    const minSimilarity = 0.55;
    double near(_Field f) {
      if (f.n.isEmpty) return 0;
      final whole = similarity(q.compact, f.n.compact);
      // Also compare with the start of long names ("kbza" vs "kabzadesmall").
      final head = f.n.compact.length > q.compact.length + 2
          ? similarity(q.compact, f.n.compact.substring(0, q.compact.length))
          : 0.0;
      return math.max(whole, head * 0.95);
    }

    List<T> pick<T>(List<_Doc<T>> docs, int limit) {
      final out = <_Scored<T>>[];
      for (final d in docs) {
        var best = 0.0;
        for (final f in d.fields) {
          if (f.kind == _Kind.related) continue;
          best = math.max(best, near(f));
        }
        if (best >= minSimilarity) out.add(_Scored(d.item, best));
      }
      out.sort((a, b) => b.score.compareTo(a.score));
      return [for (final x in out.take(limit)) x.item];
    }

    final r = SearchResults(
      songs: pick(_songs, songs),
      artists: pick(_artists, 4),
      albums: pick(_albums, 4),
      playlists: pick(_playlists, 4),
      genres: const [],
      order: const ['artists', 'albums', 'songs', 'playlists'],
      closest: true,
    );
    if (r.isEmpty) return SearchResults.empty;
    final names = _names(r);
    return SearchResults(
      songs: r.songs,
      artists: r.artists,
      albums: r.albums,
      playlists: r.playlists,
      order: r.order,
      closest: true,
      didYouMean: names.isEmpty ? null : names.first,
      alternatives: names.skip(1).toList(),
    );
  }
}
