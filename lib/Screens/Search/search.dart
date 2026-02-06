import 'package:soul/APIs/api.dart';
import 'package:soul/CustomWidgets/copy_clipboard.dart';
import 'package:soul/CustomWidgets/download_button.dart';
import 'package:soul/CustomWidgets/empty_screen.dart';
import 'package:soul/CustomWidgets/gradient_containers.dart';
import 'package:soul/Helpers/extensions.dart';
import 'package:soul/Helpers/fuzzy_search.dart';
import 'package:soul/CustomWidgets/like_button.dart';
import 'package:soul/CustomWidgets/miniplayer.dart';
import 'package:soul/CustomWidgets/search_bar.dart' as custom;
import 'package:soul/CustomWidgets/snackbar.dart';
import 'package:soul/CustomWidgets/song_tile_trailing_menu.dart';
import 'package:soul/Screens/Common/song_list.dart';
import 'package:soul/Screens/Player/audioplayer.dart';
import 'package:soul/Screens/Search/albums.dart';
import 'package:soul/Screens/Search/artists.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:soul/Helpers/web_helper.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:soul/generated/app_localizations.dart';
import 'package:hive/hive.dart';
import 'package:flutter/cupertino.dart';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';
import 'package:soul/Helpers/search_engine.dart';
import 'package:url_launcher/url_launcher.dart';
class SearchPage extends StatefulWidget {
  final String query;
  final bool fromHome;
  final bool autofocus;
  final VoidCallback? onBack;
  const SearchPage({
    super.key,
    required this.query,
    this.fromHome = false,
    this.autofocus = false,
    this.onBack,
  });

  @override
  _SearchPageState createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  String query = '';
  bool status = false;
  Map searchedData = {};
  Map position = {};
  List sortedKeys = [];
  final ValueNotifier<List<String>> topSearch = ValueNotifier<List<String>>(
    [],
  );
  bool fetched = false;
  bool alertShown = false;
  bool albumFetched = false;
  bool? fromHome;
  List search = Hive.box('settings').get('search', defaultValue: []) as List;
  bool showHistory =
      Hive.box('settings').get('showHistory', defaultValue: true) as bool;
  bool liveSearch =
      Hive.box('settings').get('liveSearch', defaultValue: true) as bool;
  List liveSuggestions = [];

  final controller = TextEditingController();

  String normalizeQuery(String q) => MusicSearchEngine.normalize(q);

  List<String> expandQuery(String q) => MusicSearchEngine.expandQuery(q);

  int scoreSong(Map song, String query) => MusicSearchEngine.scoreSong(song, query);

  bool fuzzyMatch(String text, String query) {
     return FuzzySearchHelper.calculateMatchScore(query, text) > 0.4;
  }

  @override
  void initState() {
    controller.text = widget.query;
    controller.addListener(() {
      if (controller.text.trim().isEmpty) {
        setState(() {
          query = '';
          status = false;
          // fromHome = false; // Don't reset fromHome, logic might depend on it
          searchedData = {};
          fetched = false;
        });
      }
    });
    super.initState();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<List> handleLiveSearch(String query) async {
    if (query.trim().length < 2) return [];

    try {
      // 1. Fetch Songs via search.getResults (Targeted song search)
      final songsRes = await SaavnAPI().fetchSongSearchResults(
        searchQuery: query, 
        count: 5,
      );
      final List<Map> songs = (songsRes['songs'] as List?)?.cast<Map>().toList() ?? [];

      // 2. Fetch Metadata via autocomplete.get (Artists, Albums, Playlists)
      final List<Map> metaRes = await SaavnAPI().fetchSearchResults(query);
      final Map genericRes = metaRes[0];
      
      final List<Map> allItems = [];
      allItems.addAll(songs);
      if (genericRes.containsKey('Artists')) {
        allItems.addAll((genericRes['Artists'] as List).cast<Map>());
      }
      if (genericRes.containsKey('Albums')) {
        allItems.addAll((genericRes['Albums'] as List).cast<Map>());
      }
      if (genericRes.containsKey('Playlists')) {
        allItems.addAll((genericRes['Playlists'] as List).cast<Map>());
      }

      // 3. Client-side scoring & filtering (Entity only)
      final List<Map> scoredItems = [];
      for (final item in allItems) {
        final type = (item['type'] ?? 'song').toString().toLowerCase();
        int score = 0;
        if (type == 'song') {
          score = MusicSearchEngine.scoreSong(item, query);
        } else {
          score = MusicSearchEngine.scoreMetadata(item, query, type);
        }

        // Suggestions = Results. Only high confidence entities.
        if (score > 60) {
          item['_score'] = score;
          scoredItems.add(item);
        }
      }

      // 4. Rank by confidence
      scoredItems.sort((a, b) => (b['_score'] as int).compareTo(a['_score'] as int));
      
      return scoredItems.take(10).toList();
    } catch (e) {
      return [];
    }
  }

  Future<void> handleFullSearch(String submittedQuery) async {
    setState(() {
      query = submittedQuery;
      fetched = false;
      fromHome = false;
      searchedData = {};
    });

    await fetchResults();
  }

  Future<void> fetchResults() async {
    String currentQuery = query == '' ? widget.query : query;
    if (currentQuery.trim().isEmpty) return;

    // 1. Fetch Songs & Main Results (Multi-query fetch for robustness)
    final expandedQueries = expandQuery(currentQuery);
    List<Map> allSongs = [];

    // Prioritize main query fetch
    try {
      final res = await SaavnAPI().fetchSongSearchResults(
        searchQuery: currentQuery,
        count: 20,
      );
      allSongs.addAll((res['songs'] as List?)?.cast<Map>() ?? []);
    } catch (_) {}

    // Fetch variants asynchronously if needed (limited for performance)
    if (expandedQueries.length > 1) {
      for (final q in expandedQueries.take(3)) {
        if (q == currentQuery) continue;
        try {
          final res = await SaavnAPI().fetchSongSearchResults(
            searchQuery: q,
            count: 10,
          );
          allSongs.addAll((res['songs'] as List?)?.cast<Map>() ?? []);
        } catch (_) {}
      }
    }

    final List<Map> songResults = allSongs;

    // 2. Fetch Artists, Albums, Playlists via autocomplete
    final List<Map> autocompleteResults = await SaavnAPI().fetchSearchResults(currentQuery);
    Map genericResults = autocompleteResults[0];

    // 3. Re-rank results using MusicSearchEngine
    Map rawResults = {
      'Songs': songResults,
      if (genericResults.containsKey('Artists')) 'Artists': genericResults['Artists'],
      if (genericResults.containsKey('Albums')) 'Albums': genericResults['Albums'],
      if (genericResults.containsKey('Playlists')) 'Playlists': genericResults['Playlists'],
    };

    searchedData = MusicSearchEngine.rankResults(rawResults, currentQuery);
    
    // Define sorted UI order (Songs first if relevant)
    sortedKeys = ['Top Result', 'Songs', 'Artists', 'Albums', 'Playlists']
        .where((key) => searchedData.containsKey(key) && (searchedData[key] as List).isNotEmpty)
        .toList();

    fetched = true;
    setState(() {});
  }

  Future<void> getTrendingSearch() async {
    topSearch.value = await SaavnAPI().getTopSearches();
  }


  @override
  Widget build(BuildContext context) {
    fromHome ??= widget.fromHome;
    if (!status) {
      status = true;
      fromHome! ? getTrendingSearch() : fetchResults();
    }
    return GradientContainer(
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: Scaffold(
                resizeToAvoidBottomInset: false,
                backgroundColor: Colors.transparent,
                body: GestureDetector(
                  onTap: () {
                    FocusManager.instance.primaryFocus?.unfocus();
                  },
                  child: custom.SearchBar(
                  isYt: false,
                  controller: controller,
                  liveSearch: liveSearch,
                  onQueryChanged: handleLiveSearch,
                  onSuggestionsChanged: (suggestions) {
                    print('Suggestions received: ${suggestions.length}');
                    setState(() {
                      liveSuggestions = suggestions;
                    });
                  },
                  autofocus: widget.autofocus,
                  hintText: AppLocalizations.of(context)!.searchText,
                  leading: IconButton(
                    icon: const Icon(
                      Icons.chevron_left_rounded,
                      color: Colors.white,
                      size: 30,
                    ),
                    onPressed: () {
                      if (widget.onBack != null) {
                        widget.onBack!();
                      } else if (Navigator.of(context).canPop()) {
                        Navigator.pop(context);
                      }
                    },
                  ),
                  body: NotificationListener<UserScrollNotification>(
                    onNotification: (notification) {
                      if (notification.direction != ScrollDirection.idle) {
                        FocusManager.instance.primaryFocus?.unfocus();
                      }
                      return false;
                    },
                    child: (fromHome!)
                      ? SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.only(top: 85),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                                // Flat entity-only suggestions (Hide text suggestions)
                                if (liveSuggestions.isNotEmpty) 
                                  ListView.builder(
                                    physics: const NeverScrollableScrollPhysics(),
                                    shrinkWrap: true,
                                    itemCount: liveSuggestions.length,
                                    padding: const EdgeInsets.only(top: 10),
                                    itemBuilder: (context, index) {
                                      final item = liveSuggestions[index] as Map;
                                      return _buildSuggestionRow(item);
                                    },
                                  ),
                              if (showHistory && search.isNotEmpty && liveSuggestions.isEmpty) ...[ 
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                      25, 20, 20, 10),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        "Recent Searches",
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 22,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(
                                          Icons.clear_all_rounded,
                                          size: 20,
                                        ),
                                        onPressed: () {
                                          setState(() {
                                            search.clear();
                                            Hive.box('settings')
                                                .put('search', search);
                                          });
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                                ListView.builder(
                                  physics: const NeverScrollableScrollPhysics(),
                                  shrinkWrap: true,
                                  itemCount: search.length,
                                  padding: EdgeInsets.zero,
                                  itemBuilder: (context, index) {
                                    return ListTile(
                                      leading: const Icon(
                                        CupertinoIcons.time,
                                        size: 22,
                                      ),
                                      title: Text(
                                        search[index].toString(),
                                        style: const TextStyle(color: Colors.white70),
                                      ),
                                      trailing: IconButton(
                                        icon: const Icon(
                                          Icons.close_rounded,
                                          size: 18,
                                        ),
                                        onPressed: () {
                                          setState(() {
                                            search.removeAt(index);
                                            Hive.box('settings')
                                                .put('search', search);
                                          });
                                        },
                                      ),
                                      onTap: () {
                                        handleFullSearch(search[index].toString());
                                      },
                                    );
                                  },
                                ),
                                  const SizedBox(height: 10),
                              ],
                              if (liveSuggestions.isEmpty)
                              ValueListenableBuilder(
                                valueListenable: topSearch,
                                builder: (BuildContext context,
                                    List<String> value, Widget? child) {
                                  if (value.isEmpty) return const SizedBox();
                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                            25, 10, 20, 10),
                                        child: Text(
                                          AppLocalizations.of(context)!
                                              .trendingSearch,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 22,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                      ListView.builder(
                                        itemCount: value.length,
                                        physics:
                                            const NeverScrollableScrollPhysics(),
                                        shrinkWrap: true,
                                        padding: EdgeInsets.zero,
                                        itemBuilder: (context, index) {
                                          return Column(
                                            children: [
                                              ListTile(
                                                contentPadding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 25,
                                                        vertical: 5),
                                                leading: Icon(
                                                  Icons.trending_up_rounded,
                                                  color: Theme.of(context)
                                                      .colorScheme
                                                      .secondary
                                                      .withOpacity(0.7),
                                                  size: 22,
                                                ),
                                                title: Text(
                                                  value[index],
                                                  style: TextStyle(
                                                      fontSize: 16.0,
                                                      fontWeight: FontWeight.w500,
                                                      color: Colors.white.withOpacity(0.9)),
                                                ),
                                                onTap: () {
                                                    String tappedQuery = value[index].trim();
                                                    if (!search.contains(tappedQuery)) {
                                                      search.insert(0, tappedQuery);
                                                      if (search.length > 10) {
                                                        search = search.sublist(0, 10);
                                                      }
                                                      Hive.box('settings').put('search', search);
                                                    }
                                                    handleFullSearch(tappedQuery);
                                                },
                                              ),
                                               const SizedBox(height: 1),
                                            ],
                                          );
                                        },
                                      ),
                                    ],
                                  );
                                },
                              ),
                            ],
                          ),
                        )
                      : AnimatedSwitcher(
                          duration: const Duration(milliseconds: 300),
                          child: liveSuggestions.isNotEmpty
                              ? SingleChildScrollView(
                                  padding: const EdgeInsets.only(top: 85, bottom: 100),
                                  physics: const BouncingScrollPhysics(),
                                  // Flat entity-only suggestions (Hide text suggestions)
                                  child: ListView.builder(
                                    physics: const NeverScrollableScrollPhysics(),
                                    shrinkWrap: true,
                                    itemCount: liveSuggestions.length,
                                    padding: const EdgeInsets.only(top: 10),
                                    itemBuilder: (context, index) {
                                      final item = liveSuggestions[index] as Map;
                                      return _buildSuggestionRow(item);
                                    },
                                  ),
                                )
                              : !fetched
                              ? _buildLoadingState(context)
                          : (searchedData.isEmpty)
                              ? nothingFound(context)
                              : SingleChildScrollView(
                                  padding: const EdgeInsets.only(
                                    top: 85,
                                    bottom: 100, // Add bottom padding for MiniPlayer
                                  ),
                                  physics: const BouncingScrollPhysics(),
                                  child: Column(
                                    children: sortedKeys.map(
                                      (e) {
                                        final String key = e.toString();
                                        final List? value =
                                            searchedData[key] as List?;
 
                                        if (value == null || value.isEmpty) {
                                          return const SizedBox();
                                        }

                                        // Section Heading + View All
                                        Widget heading = Padding(
                                          padding: const EdgeInsets.fromLTRB(25, 20, 15, 12),
                                          child: Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(
                                                key,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 20,
                                                  fontWeight: FontWeight.w800,
                                                  letterSpacing: -0.5,
                                                ),
                                              ),
                                              if (key != 'Top Result')
                                                GestureDetector(
                                                  onTap: () {
                                                    // Dynamic Navigation for View All
                                                    if (key == 'Songs') {
                                                      Navigator.push(
                                                        context,
                                                        PageRouteBuilder(
                                                          opaque: false,
                                                          pageBuilder: (_, __, ___) => SongsListPage(
                                                            listItem: {
                                                              'id': query == '' ? widget.query : query,
                                                              'title': key,
                                                              'type': 'songs',
                                                            },
                                                          ),
                                                        ),
                                                      );
                                                    } else {
                                                      Navigator.push(
                                                        context,
                                                        PageRouteBuilder(
                                                          opaque: false,
                                                          pageBuilder: (_, __, ___) => AlbumSearchPage(
                                                            query: query == '' ? widget.query : query,
                                                            type: key,
                                                          ),
                                                        ),
                                                      );
                                                    }
                                                  },
                                                  child: Text(
                                                    'VIEW ALL',
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      fontWeight: FontWeight.bold,
                                                      color: Colors.white.withOpacity(0.5),
                                                      letterSpacing: 1.0,
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        );

                                        // Section Content
                                        Widget content;
                                        if (key == 'Songs' || key == 'Top Result') {
                                          // List view for Songs (Top 5-10)
                                          content = ListView.builder(
                                            itemCount: value.length > 5 ? 5 : value.length,
                                            shrinkWrap: true,
                                            padding: EdgeInsets.zero,
                                            physics: const NeverScrollableScrollPhysics(),
                                            itemBuilder: (context, index) {
                                              final item = value[index];
                                              return ListTile(
                                                contentPadding: const EdgeInsets.symmetric(horizontal: 25),
                                                leading: ClipRRect(
                                                  borderRadius: BorderRadius.circular(6),
                                                  child: CachedNetworkImage(
                                                    imageUrl: kIsWeb
                                                        ? WebHelper.getProxiedUri(Uri.parse(
                                                            item['image']
                                                                .toString()
                                                                .replaceAll('http:', 'https:'),
                                                          )).toString()
                                                        : item['image']
                                                            .toString()
                                                            .replaceAll('http:', 'https:'),
                                                    width: 48,
                                                    height: 48,
                                                    fit: BoxFit.cover,
                                                    placeholder: (context, url) => const Image(image: AssetImage('assets/cover.jpg')),
                                                  ),
                                                ),
                                                title: Text(
                                                  item['title'].toString().unescape(),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: Colors.white),
                                                ),
                                                subtitle: Text(
                                                  item['subtitle'].toString().unescape(),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 13),
                                                ),
                                                trailing: SongTileTrailingMenu(data: item as Map),
                                                onTap: () {
                                                  Navigator.push(
                                                    context,
                                                    PageRouteBuilder(
                                                      opaque: false,
                                                      pageBuilder: (_, __, ___) => PlayScreen(
                                                        songsList: value,
                                                        index: index,
                                                        offline: false,
                                                        fromDownloads: false,
                                                        fromMiniplayer: false,
                                                        recommend: true,
                                                      ),
                                                    ),
                                                  );
                                                },
                                              );
                                            },
                                          );
                                        } else {
                                          // Horizontal list for Artists, Albums, Playlists
                                          content = SizedBox(
                                            height: 180,
                                            child: ListView.builder(
                                              scrollDirection: Axis.horizontal,
                                              padding: const EdgeInsets.symmetric(horizontal: 20),
                                              itemCount: value.length,
                                              itemBuilder: (context, index) {
                                                final item = value[index];
                                                final bool isArtist = key == 'Artists' || (key == 'Top Result' && item['type'] == 'artist');
                                                return GestureDetector(
                                                  onTap: () {
                                                    Navigator.push(
                                                      context,
                                                      PageRouteBuilder(
                                                        opaque: false,
                                                        pageBuilder: (_, __, ___) => isArtist
                                                            ? ArtistSearchPage(data: item as Map)
                                                            : SongsListPage(listItem: item as Map),
                                                      ),
                                                    );
                                                  },
                                                  child: Container(
                                                    width: 120,
                                                    margin: const EdgeInsets.symmetric(horizontal: 8),
                                                    child: Column(
                                                      children: [
                                                        ClipRRect(
                                                          borderRadius: BorderRadius.circular(isArtist ? 60 : 8),
                                                          child: CachedNetworkImage(
                                                            imageUrl: kIsWeb
                                                                ? WebHelper.getProxiedUri(Uri.parse(
                                                                    item['image']
                                                                        .toString()
                                                                        .replaceAll('http:', 'https:'),
                                                                  )).toString()
                                                                : item['image']
                                                                    .toString()
                                                                    .replaceAll('http:', 'https:'),
                                                            width: 120,
                                                            height: 120,
                                                            fit: BoxFit.cover,
                                                            placeholder: (context, url) => const Image(image: AssetImage('assets/cover.jpg')),
                                                          ),
                                                        ),
                                                        const SizedBox(height: 8),
                                                        Text(
                                                          item['title'].toString().unescape(),
                                                          maxLines: 1,
                                                          overflow: TextOverflow.ellipsis,
                                                          textAlign: TextAlign.center,
                                                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Colors.white),
                                                        ),
                                                        Text(
                                                          item['subtitle'].toString().unescape(),
                                                          maxLines: 1,
                                                          overflow: TextOverflow.ellipsis,
                                                          textAlign: TextAlign.center,
                                                          style: TextStyle(fontSize: 11, color: Colors.white.withOpacity(0.7)),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                );
                                              },
                                            ),
                                          );
                                        }

                                        return Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [heading, content],
                                        );
                                      },
                                    ).toList(),
                                  ),
                                ),
                        ),
                      ),
                    onSubmitted: handleFullSearch,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
  Widget _buildLoadingState(BuildContext context) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.only(top: 80, bottom: 100),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 25.0, vertical: 10),
            child: Text(
              'Finding songs, albums & artists...',
              style: TextStyle(
                color: Colors.white.withOpacity(0.7),
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          ...List.generate(
            6,
            (index) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 10.0, horizontal: 15.0),
              child: Row(
                children: [
                  Container(
                    width: 55,
                    height: 55,
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardColor.withOpacity(0.5),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: double.infinity,
                          height: 14,
                          decoration: BoxDecoration(
                            color: Theme.of(context).cardColor.withOpacity(0.5),
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: 150,
                          height: 12,
                          decoration: BoxDecoration(
                            color: Theme.of(context).cardColor.withOpacity(0.3),
                            borderRadius: BorderRadius.circular(5),
                          ),

                        ),
                      ],
                    ),
                  )
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget nothingFound(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            CupertinoIcons.search,
            size: 80,
            color: Theme.of(context).colorScheme.secondary.withOpacity(0.4),
          ),
          const SizedBox(height: 20),
          Text(
            'No matches found',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Try a different spelling or\nsearch on YouTube',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              color: Theme.of(context).colorScheme.secondary.withOpacity(0.6),
            ),
          ),
          const SizedBox(height: 30),
          FilledButton.icon(
            onPressed: () async {
              final String searchQuery =
                  query.isEmpty ? widget.query : query;
              final Uri url = Uri.parse(
                  'https://www.youtube.com/results?search_query=$searchQuery');
              if (await canLaunchUrl(url)) {
                await launchUrl(url, mode: LaunchMode.externalApplication);
              }
            },
            icon: Icon(MdiIcons.youtube),
            label: const Text('Search on YouTube'),
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            ),
          ),
        ],
      ),
    );
  }
  Widget _buildSuggestionRow(Map item) {
    final String type = (item['type'] ?? 'song').toString().toLowerCase();
    final String title = item['title'].toString().unescape();
    final String subtitle = item['subtitle']?.toString().unescape() ?? '';
    final bool isArtist = type == 'artist';

    return InkWell(
      onTap: () {
        if (type == 'song') {
          Navigator.push(
            context,
            PageRouteBuilder(
              opaque: false,
              pageBuilder: (_, __, ___) => PlayScreen(
                songsList: [item],
                index: 0,
                offline: false,
                fromDownloads: false,
                fromMiniplayer: false,
                recommend: true,
              ),
            ),
          );
        } else if (type == 'album' || type == 'playlist') {
          Navigator.push(
            context,
            PageRouteBuilder(
              opaque: false,
              pageBuilder: (_, __, ___) => SongsListPage(listItem: item),
            ),
          );
        } else if (isArtist) {
          Navigator.push(
            context,
            PageRouteBuilder(
              opaque: false,
              pageBuilder: (_, __, ___) => ArtistSearchPage(data: item),
            ),
          );
        }
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
        child: Row(
          children: [
            // Image: 40-44px square or circle
            SizedBox(
              width: 44,
              height: 44,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(isArtist ? 22 : 4),
                child: CachedNetworkImage(
                  imageUrl: kIsWeb
                      ? WebHelper.getProxiedUri(Uri.parse(
                          item['image'].toString().replaceAll('http:', 'https:'),
                        )).toString()
                      : item['image'].toString().replaceAll('http:', 'https:'),
                  fit: BoxFit.cover,
                  placeholder: (context, url) => Container(color: Colors.white10),
                  errorWidget: (context, url, error) => const Icon(CupertinoIcons.music_note, size: 20),
                ),
              ),
            ),
            const SizedBox(width: 16),
            // Typography
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${type.toUpperCase()} • $subtitle',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.55),
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
