import 'dart:async';

import 'package:hive/hive.dart';
import 'package:soul/APIs/api_selector.dart';
import 'package:soul/Helpers/search_adapter.dart';
import 'package:soul/Helpers/search_engine.dart';

class SearchData {
  final Map<String, List<Map>> sections;
  final bool fromCache;
  SearchData(this.sections, {this.fromCache = false});

  bool get isEmpty =>
      sections.values.every((list) => list.isEmpty);

  Map<String, dynamic> toJson() {
    return {
      'sections': sections,
    };
  }

  static SearchData fromJson(Map json, {bool fromCache = false}) {
    final Map<String, List<Map>> sections = {};
    final Map raw = json['sections'] as Map? ?? {};
    raw.forEach((key, value) {
      if (value is List) {
        sections[key.toString()] = value.cast<Map>();
      }
    });
    return SearchData(sections, fromCache: fromCache);
  }
}

class SearchRepository {
  static const _cacheKey = 'search_cache_v1';
  final Duration memoryTtl;
  final Duration diskTtl;
  final Duration timeout;
  final SaavnAPI _api;
  final Map<String, _CacheEntry> _memory = {};
  final Box _cacheBox = Hive.box('cache');

  SearchRepository({
    SaavnAPI? api,
    this.memoryTtl = const Duration(minutes: 10),
    this.diskTtl = const Duration(hours: 24),
    this.timeout = const Duration(seconds: 6),
  }) : _api = api ?? SaavnAPI();

  String normalizeQuery(String q) => MusicSearchEngine.normalize(q);

  SearchData? getCached(String query) {
    final normalized = normalizeQuery(query);
    if (normalized.isEmpty) return null;

    final memory = _memory[normalized];
    if (memory != null && !memory.isExpired(memoryTtl)) {
      return SearchData(memory.data.sections, fromCache: true);
    }

    final Map cachedAll =
        _cacheBox.get(_cacheKey, defaultValue: {}) as Map;
    final Map? entry = cachedAll[normalized] as Map?;
    if (entry == null) return null;

    final int ts = entry['ts'] as int? ?? 0;
    if (DateTime.now().millisecondsSinceEpoch - ts >
        diskTtl.inMilliseconds) {
      cachedAll.remove(normalized);
      _cacheBox.put(_cacheKey, cachedAll);
      return null;
    }

    final Map data = entry['data'] as Map? ?? {};
    final SearchData cached = SearchData.fromJson(data, fromCache: true);
    _memory[normalized] = _CacheEntry(cached, DateTime.now());
    return cached;
  }

  Future<void> setCache(String query, SearchData data) async {
    final normalized = normalizeQuery(query);
    if (normalized.isEmpty || data.sections.isEmpty) return;
    _memory[normalized] = _CacheEntry(data, DateTime.now());

    final Map cachedAll =
        _cacheBox.get(_cacheKey, defaultValue: {}) as Map;
    cachedAll[normalized] = {
      'ts': DateTime.now().millisecondsSinceEpoch,
      'data': data.toJson(),
    };
    await _cacheBox.put(_cacheKey, cachedAll);
  }

  Future<SearchData> fetchResults(
    String query, {
    required bool full,
  }) async {
    final normalized = normalizeQuery(query);
    if (normalized.isEmpty) return SearchData({});

    try {
      final responses = await Future.wait([
        _api
            .fetchSongSearchResults(
              searchQuery: normalized,
              count: full ? 50 : 20,
              page: 1,
            )
            .timeout(timeout),
        _api.fetchSearchResults(normalized).timeout(timeout),
      ]);

      final Map songResultData = responses[0] as Map;
      final List<Map> songs = List<Map>.from(
        (songResultData['songs'] as List?) ?? const [],
      );
      final Map genericResult = (responses[1] as List)[0] as Map;

      final sections = SearchAdapter.buildSections(
        songs: songs,
        genericResult: genericResult,
        query: normalized,
      );
      final data = SearchData(sections);
      await setCache(normalized, data);
      return data;
    } catch (_) {
      final cached = getCached(normalized);
      if (cached != null) return cached;
      rethrow;
    }
  }

  Future<List<Map>> fetchSuggestions(String query) async {
    final normalized = normalizeQuery(query);
    if (normalized.length < 2) return [];

    try {
      final responses = await Future.wait([
        _api.getSearchSuggestions(normalized).timeout(timeout),
        _api
            .fetchSongSearchResults(
              searchQuery: normalized,
              count: 8,
              page: 1,
            )
            .timeout(timeout),
      ]);

      final List<String> textSuggestions = responses[0] as List<String>;
      final Map songResultData = responses[1] as Map;
      final List<Map> songs = List<Map>.from(
        (songResultData['songs'] as List?) ?? const [],
      );

      final List<Map> suggestions = [];
      suggestions.addAll(textSuggestions.map((s) => {
            'title': s,
            'type': 'keyword',
            'subtitle': 'Search suggestion',
          }));

      final rankedSongs = SearchAdapter.buildSections(
        songs: songs,
        genericResult: const {},
        query: normalized,
      )['Songs'] ??
          [];
      suggestions.addAll(rankedSongs.take(6));
      return suggestions;
    } catch (_) {
      return [];
    }
  }

  Future<List<Map>> fetchSectionPage({
    required String query,
    required String section,
    required int page,
    int pageSize = 15,
  }) async {
    final normalized = normalizeQuery(query);
    if (normalized.isEmpty) return [];

    final type = section.toLowerCase().replaceAll('s', '');
    if (type == 'song') {
      final Map result = await _api
          .fetchSongSearchResults(
            searchQuery: normalized,
            page: page,
            count: pageSize,
          )
          .timeout(timeout);
      final List<Map> songs = List<Map>.from(
        (result['songs'] as List?) ?? const [],
      );
      return SearchAdapter.buildSections(
        songs: songs,
        genericResult: const {},
        query: normalized,
      )['Songs'] ??
          [];
    }

    final List<Map> results = await _api
        .fetchAlbums(
          searchQuery: normalized,
          type: type,
          page: page,
          count: pageSize,
        )
        .timeout(timeout);
    return results;
  }
}

class _CacheEntry {
  final SearchData data;
  final DateTime createdAt;
  _CacheEntry(this.data, this.createdAt);

  bool isExpired(Duration ttl) {
    return DateTime.now().difference(createdAt) > ttl;
  }
}
