import 'dart:math';
import 'package:soul/Helpers/fuzzy_search.dart';

class MusicSearchEngine {
  /* ==============================
     Normalization
     ============================== */

  static String normalize(String query) {
    return query
        .toLowerCase()
        .trim()
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(RegExp(r'[^\w\s]'), '');
  }

  /* ==============================
     Query Expansion
     ============================== */

  static List<String> expandQuery(String query) {
    final base = normalize(query);
    if (base.isEmpty) return [];

    final variants = <String>{base};

    // Hinglish / phonetic variants
    final phoneticMap = {
      'lamhe': ['lamhein', 'lamhey'],
      'hai': ['hay', 'he'],
      'aa': ['a'],
      'ee': ['i'],
      'oo': ['u'],
      'v': ['w'],
      'z': ['j'],
    };

    phoneticMap.forEach((key, values) {
      if (base.contains(key)) {
        for (final v in values) {
          variants.add(base.replaceAll(key, v));
        }
      }
    });

    // Intent expansion (only for short queries)
    final intents = ['lofi', 'remix', 'slowed', 'reverb', 'unplugged'];
    if (base.split(' ').length <= 3) {
      for (final intent in intents) {
        variants.add('$base $intent');
      }
    }

    return variants.toList();
  }

  /* ==============================
     Song Scoring
     ============================== */

  static int scoreSong(Map song, String query) {
    int score = 0;

    final title = normalize(song['title']?.toString() ?? '');
    final artist = normalize(song['subtitle']?.toString() ?? '');
    final album = normalize(song['album']?.toString() ?? '');
    final q = normalize(query);

    if (q.isEmpty) return 0;

    // 1. Title relevance (dominant)
    if (title == q) {
      score += 150;
    } else if (title.startsWith(q)) {
      score += 110;
    } else if (title.contains(q)) {
      score += 80;
    } else {
      score += (FuzzySearchHelper
                  .calculateMatchScore(q, title) * 60)
              .toInt();
    }

    // 2. Artist relevance (generic, no bias)
    if (artist.contains(q)) {
      score += 40;
    }

    // 3. Album relevance (minor)
    if (album == q) {
      score += 15;
    }

    // 4. Popularity (tie-breaker only)
    final playCount =
        int.tryParse(song['playCount']?.toString() ?? '0') ?? 0;
    if (playCount > 0) {
      score += (log(playCount + 1) / log(10)).toInt();
    }

    return score;
  }

  /* ==============================
     Metadata Scoring
     ============================== */

  static int scoreMetadata(Map item, String query, String type) {
    int score = 0;

    final title = normalize(
      item['title']?.toString() ??
      item['name']?.toString() ?? ''
    );
    final q = normalize(query);

    if (title == q) {
      score += 90;
    } else if (title.startsWith(q)) {
      score += 70;
    } else if (title.contains(q)) {
      score += 50;
    } else {
      score += (FuzzySearchHelper
                  .calculateMatchScore(q, title) * 40)
              .toInt();
    }

    // Slight preference (never dominant)
    if (type == 'artist') score += 10;
    if (type == 'album') score += 5;

    return score;
  }

  /* ==============================
     Rank Results (CORE LOGIC)
     ============================== */

  static Map rankResults(Map rawResults, String query) {
    final Map<String, List> ranked = {};

    /* ---------- SONGS ---------- */

    List<Map> rankedSongs = [];

    if (rawResults.containsKey('Songs')) {
      final Map<String, Map> unique = {};

      for (final song in rawResults['Songs']) {
        final title = normalize(song['title']?.toString() ?? '');
        final artist =
            normalize(song['subtitle']?.toString() ?? '')
                .split(',')
                .first;

        final key = '$title-$artist';

        if (!unique.containsKey(key)) {
          unique[key] = song;
        } else {
          final oldPlay =
              int.tryParse(unique[key]!['playCount']?.toString() ?? '0') ?? 0;
          final newPlay =
              int.tryParse(song['playCount']?.toString() ?? '0') ?? 0;
          if (newPlay > oldPlay) {
            unique[key] = song;
          }
        }
      }

      rankedSongs = unique.values.toList()
        ..sort((a, b) =>
          scoreSong(b, query).compareTo(scoreSong(a, query))
        );

      ranked['Songs'] = rankedSongs.take(15).toList();
    }

    /* ---------- STRONG SONG INTENT ---------- */

    bool strongSongIntent = false;
    if (rankedSongs.isNotEmpty) {
      final topScore = scoreSong(rankedSongs.first, query);
      strongSongIntent = topScore >= 120;
    }

    /* ---------- DISCOVERY (CONDITIONAL) ---------- */

    final categories = ['Artists', 'Albums', 'Playlists'];

    for (final cat in categories) {
      if (!rawResults.containsKey(cat)) continue;

      // 🔥 Intent-based exclusion (NO HARDCODING)
      if (strongSongIntent && (cat == 'Artists' || cat == 'Albums')) {
        continue;
      }

      final items = List<Map>.from(rawResults[cat])
        ..sort((a, b) =>
          scoreMetadata(
            b, query, cat.toLowerCase()
          ).compareTo(
            scoreMetadata(a, query, cat.toLowerCase())
          )
        );

      if (items.isNotEmpty) {
        ranked[cat] = items;
      }
    }

    /* ---------- TOP RESULT ---------- */

    if (rankedSongs.isNotEmpty &&
        scoreSong(rankedSongs.first, query) >= 130) {
      ranked['Top Result'] = [rankedSongs.first];
    }

    return ranked;
  }
}
