import 'dart:math';

import 'package:soul/Helpers/search_engine.dart';

class SearchAdapter {
  static Map<String, List<Map>> buildSections({
    required List<Map> songs,
    required Map genericResult,
    required String query,
  }) {
    final Map<String, List<Map>> sections = {};

    final rankedSongs = _rankSongs(songs, query);
    if (rankedSongs.isNotEmpty) {
      sections['Songs'] = rankedSongs;
    }

    final artists = (genericResult['Artists'] as List?)?.cast<Map>() ?? [];
    final albums = (genericResult['Albums'] as List?)?.cast<Map>() ?? [];
    final playlists = (genericResult['Playlists'] as List?)?.cast<Map>() ?? [];

    final rankedArtists = _rankMetadata(artists, query);
    final rankedAlbums = _rankMetadata(albums, query);
    final rankedPlaylists = _rankMetadata(playlists, query);

    if (rankedArtists.isNotEmpty) sections['Artists'] = rankedArtists;
    if (rankedAlbums.isNotEmpty) sections['Albums'] = rankedAlbums;
    if (rankedPlaylists.isNotEmpty) sections['Playlists'] = rankedPlaylists;

    if (rankedSongs.isNotEmpty) {
      Map top = rankedSongs.first;
      int topScore = _songScore(top, query);
      for (final song in rankedSongs) {
        final score = _songScore(song, query);
        if (score > topScore) {
          topScore = score;
          top = song;
        }
      }
      if (topScore >= 140) {
        sections['Top Result'] = [top];
      }
    }

    return sections;
  }

  static List<Map> _rankSongs(List<Map> songs, String query) {
    final Map<String, Map> unique = {};
    for (final song in songs) {
      final title = _normalize(song['title']?.toString() ?? '');
      final artist = _normalize(song['subtitle']?.toString() ?? '');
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

    final ranked = unique.values.toList();
    ranked.sort((a, b) {
      final rb = _releaseScore(b);
      final ra = _releaseScore(a);
      if (rb != ra) return rb.compareTo(ra);
      final sb = _songScore(b, query);
      final sa = _songScore(a, query);
      return sb.compareTo(sa);
    });
    return ranked;
  }

  static List<Map> _rankMetadata(List<Map> items, String query) {
    if (items.isEmpty) return items;
    items.sort((a, b) => _metadataScore(b, query).compareTo(
          _metadataScore(a, query),
        ));
    return items;
  }

  static int _songScore(Map song, String query) {
    final q = _normalize(query);
    if (q.isEmpty) return 0;
    final title = _normalize(song['title']?.toString() ?? '');
    final artist = _normalize(song['subtitle']?.toString() ?? '');

    int score = 0;
    if (title == q) {
      score += 100;
    } else if (title.startsWith(q)) {
      score += 80;
    } else if (title.contains(q)) {
      score += 50;
    } else {
      score += (MusicSearchEngine.scoreSong(song, q) / 2).round();
    }

    if (artist.contains(q)) score += 20;

    score += _popularityScore(song);
    score += _recencyBoost(song);
    return score;
  }

  static int _metadataScore(Map item, String query) {
    final q = _normalize(query);
    if (q.isEmpty) return 0;
    final title = _normalize(item['title']?.toString() ?? '');
    int score = 0;
    if (title == q) {
      score += 100;
    } else if (title.startsWith(q)) {
      score += 70;
    } else if (title.contains(q)) {
      score += 40;
    } else {
      score += (MusicSearchEngine.scoreMetadata(item, q, item['type'] ?? '')
              .clamp(0, 120) as num)
          .round();
    }
    return score;
  }

  static int _popularityScore(Map song) {
    final rawPlay = song['playCount']?.toString().toUpperCase() ?? '0';
    double playValue = 0;

    if (rawPlay.endsWith('B')) {
      playValue =
          (double.tryParse(rawPlay.replaceAll('B', '').replaceAll(',', '')) ??
                  0) *
              1000000000;
    } else if (rawPlay.endsWith('M')) {
      playValue =
          (double.tryParse(rawPlay.replaceAll('M', '').replaceAll(',', '')) ??
                  0) *
              1000000;
    } else if (rawPlay.endsWith('K')) {
      playValue =
          (double.tryParse(rawPlay.replaceAll('K', '').replaceAll(',', '')) ??
                  0) *
              1000;
    } else {
      playValue = double.tryParse(rawPlay.replaceAll(',', '')) ?? 0;
    }

    if (playValue <= 0) return 0;
    return (log(playValue + 1) / log(10) * 6).round();
  }

  static int _recencyBoost(Map song) {
    final release = song['release_date']?.toString();
    DateTime? dt;
    if (release != null && release != 'null' && release.isNotEmpty) {
      dt = DateTime.tryParse(release);
      if (dt == null) {
        final asInt = int.tryParse(release);
        if (asInt != null) {
          dt = DateTime.fromMillisecondsSinceEpoch(
              asInt < 10000000000 ? asInt * 1000 : asInt);
        }
      }
    }
    if (dt == null) {
      final year = int.tryParse(song['year']?.toString() ?? '');
      if (year != null && year > 0) {
        dt = DateTime(year);
      }
    }
    if (dt == null) return 0;
    final ageDays = DateTime.now().difference(dt).inDays;
    if (ageDays <= 90) return 20;
    if (ageDays <= 180) return 14;
    if (ageDays <= 365) return 10;
    if (ageDays <= 730) return 6;
    return 0;
  }

  static int _releaseScore(Map song) {
    final release = song['release_date']?.toString();
    if (release != null && release != 'null' && release.isNotEmpty) {
      final parsed = DateTime.tryParse(release);
      if (parsed != null) return parsed.millisecondsSinceEpoch;
      final asInt = int.tryParse(release);
      if (asInt != null) {
        return asInt < 10000000000 ? asInt * 1000 : asInt;
      }
    }
    final year = int.tryParse(song['year']?.toString() ?? '');
    if (year != null && year > 0) {
      return DateTime(year).millisecondsSinceEpoch;
    }
    return 0;
  }

  static String _normalize(String query) {
    return MusicSearchEngine.normalize(query);
  }
}
