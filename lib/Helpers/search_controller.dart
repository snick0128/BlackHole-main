import 'dart:async';

import 'package:flutter/material.dart';
import 'package:soul/Helpers/search_repository.dart';

enum SearchViewState {
  idle,
  typing,
  loadingSuggestions,
  showingSuggestions,
  loadingResults,
  showingResults,
  empty,
  error,
}

class SearchController extends ChangeNotifier {
  final SearchRepository repository;
  SearchViewState state = SearchViewState.idle;
  String query = '';
  Map<String, List<Map>> sections = {};
  List<Map> suggestions = [];
  String? error;
  bool submitted = false;

  String? expandedSection;
  List<Map> expandedResults = [];
  bool loadingMore = false;
  int expandedPage = 1;

  Timer? _debounce;
  int _token = 0;
  String _lastNormalizedQuery = '';

  SearchController(this.repository);

  String _normalize(String q) => repository.normalizeQuery(q);

  void clear() {
    _debounce?.cancel();
    query = '';
    suggestions = [];
    sections = {};
    error = null;
    submitted = false;
    expandedSection = null;
    expandedResults = [];
    expandedPage = 1;
    loadingMore = false;
    state = SearchViewState.idle;
    notifyListeners();
  }

  void onQueryChanged(String raw) {
    final trimmed = raw.trim();
    final normalized = _normalize(trimmed);

    if (normalized == _lastNormalizedQuery &&
        trimmed.isNotEmpty &&
        !submitted) {
      return;
    }

    query = trimmed;
    submitted = false;
    error = null;
    expandedSection = null;
    expandedResults = [];
    expandedPage = 1;
    loadingMore = false;

    if (normalized.isEmpty) {
      _lastNormalizedQuery = '';
      state = SearchViewState.idle;
      suggestions = [];
      sections = {};
      notifyListeners();
      return;
    }

    if (normalized.length < 2) {
      _lastNormalizedQuery = normalized;
      state = SearchViewState.typing;
      suggestions = [];
      sections = {};
      notifyListeners();
      return;
    }

    _debounce?.cancel();
    state = SearchViewState.loadingSuggestions;
    notifyListeners();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      _token += 1;
      final int token = _token;
      _runLiveSearch(trimmed, normalized, token);
    });
  }

  Future<void> submit(String raw) async {
    final trimmed = raw.trim();
    final normalized = _normalize(trimmed);
    if (normalized.isEmpty) return;

    if (normalized == _lastNormalizedQuery) {
      submitted = true;
      state = sections.isNotEmpty
          ? SearchViewState.showingResults
          : SearchViewState.empty;
      notifyListeners();
      return;
    }

    query = trimmed;
    submitted = true;
    suggestions = [];
    error = null;
    state = SearchViewState.loadingResults;
    notifyListeners();

    _token += 1;
    final int token = _token;
    _lastNormalizedQuery = normalized;

    try {
      final data = await repository.fetchResults(normalized, full: true);
      if (!_isActive(token, normalized)) return;
      sections = data.sections;
      if (sections.isEmpty) {
        state = SearchViewState.empty;
      } else {
        state = SearchViewState.showingResults;
      }
      notifyListeners();
    } catch (e) {
      if (!_isActive(token, normalized)) return;
      error = e.toString();
      if (sections.isNotEmpty) {
        state = SearchViewState.showingResults;
      } else {
        state = SearchViewState.error;
      }
      notifyListeners();
    }
  }

  Future<void> _runLiveSearch(
    String raw,
    String normalized,
    int token,
  ) async {
    if (normalized.isEmpty) return;
    _lastNormalizedQuery = normalized;

    final cached = repository.getCached(normalized);
    if (cached != null && cached.sections.isNotEmpty) {
      sections = cached.sections;
      state = SearchViewState.showingResults;
      notifyListeners();
    }

    try {
      final resultsFuture = repository.fetchResults(normalized, full: false);
      final suggestionsFuture = repository.fetchSuggestions(normalized);

      final results = await resultsFuture;
      if (!_isActive(token, normalized)) return;
      sections = results.sections;

      final suggestionList = await suggestionsFuture;
      if (!_isActive(token, normalized)) return;
      suggestions = suggestionList;

      if (sections.isNotEmpty) {
        state = SearchViewState.showingResults;
      } else if (suggestions.isNotEmpty) {
        state = SearchViewState.showingSuggestions;
      } else {
        state = SearchViewState.empty;
      }
      notifyListeners();
    } catch (e) {
      if (!_isActive(token, normalized)) return;
      final cachedFallback = repository.getCached(normalized);
      if (cachedFallback != null && cachedFallback.sections.isNotEmpty) {
        sections = cachedFallback.sections;
        state = SearchViewState.showingResults;
      } else {
        error = e.toString();
        state = SearchViewState.error;
      }
      notifyListeners();
    }
  }

  Future<void> openSection(String key) async {
    expandedSection = key;
    expandedResults = [];
    expandedPage = 1;
    loadingMore = true;
    notifyListeners();

    try {
      final results = await repository.fetchSectionPage(
        query: query,
        section: key,
        page: expandedPage,
        pageSize: 15,
      );
      expandedResults = results;
    } finally {
      loadingMore = false;
      notifyListeners();
    }
  }

  void closeSection() {
    expandedSection = null;
    expandedResults = [];
    expandedPage = 1;
    loadingMore = false;
    notifyListeners();
  }

  Future<void> loadMore() async {
    if (expandedSection == null || loadingMore) return;
    loadingMore = true;
    expandedPage += 1;
    notifyListeners();

    try {
      final results = await repository.fetchSectionPage(
        query: query,
        section: expandedSection!,
        page: expandedPage,
        pageSize: 15,
      );
      expandedResults.addAll(results);
    } finally {
      loadingMore = false;
      notifyListeners();
    }
  }

  bool _isActive(int token, String normalized) {
    return token == _token && _normalize(query) == normalized;
  }
}
