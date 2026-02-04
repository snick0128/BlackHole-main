import 'dart:math';

class FuzzySearchHelper {
  /// Normalizes string: lowercase, trims, removes special characters
  static String normalize(String input) {
    if (input.isEmpty) return '';
    String normalized = input.toLowerCase().trim();

    // Hinglish/Phonetic normalization (basic)
    // Replace common vowel variations to improve phonetic matching
    normalized = normalized
        .replaceAll('aa', 'a')
        .replaceAll('ee', 'i')
        .replaceAll('oo', 'u')
        .replaceAll('y', 'i')
        .replaceAll('z', 'j');

    return normalized
        .replaceAll(RegExp(r'[^\w\s]'), '') // Remove symbols
        .replaceAll(RegExp(r'\s+'), ' '); // Normalize whitespace
  }

  /// Tokenizes a string into individual words after normalization
  static List<String> tokenize(String input) {
    return normalize(input).split(' ').where((s) => s.isNotEmpty).toList();
  }

  /// Calculates Levenshtein Distance between two strings
  static int levenshteinDistance(String s, String t) {
    if (s == t) return 0;
    if (s.isEmpty) return t.length;
    if (t.isEmpty) return s.length;

    List<int> v0 = List<int>.generate(t.length + 1, (i) => i);
    List<int> v1 = List<int>.filled(t.length + 1, 0);

    for (int i = 0; i < s.length; i++) {
      v1[0] = i + 1;
      for (int j = 0; j < t.length; j++) {
        int cost = (s[i] == t[j]) ? 0 : 1;
        v1[j + 1] = min(v1[j] + 1, min(v0[j + 1] + 1, v0[j] + cost));
      }
      for (int j = 0; j < t.length + 1; j++) {
        v0[j] = v1[j];
      }
    }
    return v0[t.length];
  }

  /// Calculates a similarity score between 0.0 and 1.0
  static double similarityScore(String s, String t) {
    if (s.isEmpty || t.isEmpty) return 0.0;
    int dist = levenshteinDistance(s, t);
    int maxLen = max(s.length, t.length);
    return 1.0 - (dist / maxLen);
  }

  /// Fuzzy Match with multiple tokens and relevance ranking
  /// Handles partial matches, reordered terms, and typos
  static double calculateMatchScore(String query, String target) {
    String normQuery = normalize(query);
    String normTarget = normalize(target);

    if (normTarget.contains(normQuery)) {
      // Direct substring match is high priority
      return 0.9 + (normQuery.length / normTarget.length * 0.1);
    }

    List<String> queryTokens = tokenize(query);
    List<String> targetTokens = tokenize(target);

    if (queryTokens.isEmpty || targetTokens.isEmpty) return 0.0;

    double totalScore = 0.0;
    int matchedTokens = 0;

    for (var qToken in queryTokens) {
      double bestTokenScore = 0.0;
      for (var tToken in targetTokens) {
        // Exact token match
        if (qToken == tToken) {
          bestTokenScore = max(bestTokenScore, 1.0);
        } 
        // Partial token match (starts with)
        else if (tToken.startsWith(qToken)) {
          bestTokenScore = max(bestTokenScore, 0.8);
        }
        // Fuzzy token match
        else {
          double fuzzy = similarityScore(qToken, tToken);
          if (fuzzy > 0.7) { // Threshold for typos
            bestTokenScore = max(bestTokenScore, fuzzy * 0.7);
          }
        }
      }
      
      if (bestTokenScore > 0) {
        totalScore += bestTokenScore;
        matchedTokens++;
      }
    }

    if (matchedTokens == 0) return 0.0;

    // Normalize by number of query tokens
    double finalScore = totalScore / queryTokens.length;
    
    // Penalty for missing tokens
    finalScore *= (matchedTokens / queryTokens.length);

    return finalScore;
  }

  /// Ranks search results based on the query across title, artist, and album
  static List<Map> rankResults(String query, List results) {
    if (query.isEmpty) return List<Map>.from(results);

    List<Map> ranked = [];
    for (var item in results) {
      Map mapItem = Map.from(item);
      String title = (mapItem['title'] ?? mapItem['name'] ?? '').toString();
      String artist = (mapItem['artist'] ?? mapItem['subtitle'] ?? '').toString();
      String album = (mapItem['album'] ?? '').toString();

      double titleScore = calculateMatchScore(query, title);
      double artistScore = calculateMatchScore(query, artist);
      double albumScore = calculateMatchScore(query, album);

      // Ranking weightage: Exact Title > Fuzzy Title > Artist > Album
      double finalScore = (titleScore * 1.0) + (artistScore * 0.6) + (albumScore * 0.4);
      
      if (finalScore > 0.15) { // Minimum threshold to keep relevant
        mapItem['_searchScore'] = finalScore;
        ranked.add(mapItem);
      }
    }

    // Sort by score descending
    ranked.sort((a, b) => (b['_searchScore'] as double).compareTo(a['_searchScore'] as double));
    return ranked;
  }
}
