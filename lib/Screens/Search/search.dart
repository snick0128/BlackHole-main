import 'dart:developer';
import 'package:soul/APIs/api_selector.dart';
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
import 'dart:io';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';
import 'package:soul/Helpers/search_engine.dart';
import 'package:soul/Helpers/search_controller.dart' as search_ctrl;
import 'package:soul/Helpers/search_repository.dart';
import 'package:url_launcher/url_launcher.dart';
class SearchPage extends StatefulWidget {
  final String query;
  final bool fromHome;
  final bool autofocus;
  final VoidCallback? onBack;
  static void open(BuildContext context, {String query = '', bool autofocus = false}) {
    Navigator.push(
      context,
      PageRouteBuilder(
        opaque: false,
        pageBuilder: (context, animation, secondaryAnimation) => SearchPage(
          query: query,
          fromHome: false,
          autofocus: autofocus,
        ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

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
  bool status = false;
  Map position = {};
  final ValueNotifier<List<String>> topSearch = ValueNotifier<List<String>>(
    [],
  );
  bool alertShown = false;
  bool albumFetched = false;
  bool? fromHome;
  List search = Hive.box('settings').get('search', defaultValue: []) as List;
  bool showHistory =
      Hive.box('settings').get('showHistory', defaultValue: true) as bool;
  bool liveSearch =
      Hive.box('settings').get('liveSearch', defaultValue: true) as bool;
  final ScrollController _scrollController = ScrollController();
  late final search_ctrl.SearchController _controller =
      search_ctrl.SearchController(SearchRepository());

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
    _controller.addListener(() {
      if (mounted) setState(() {});
    });
    _scrollController.addListener(() {
      if (_scrollController.position.pixels >=
              _scrollController.position.maxScrollExtent - 200 &&
          _controller.expandedSection != null &&
          !_controller.loadingMore) {
        _controller.loadMore();
      }
    });
    controller.addListener(() {
      if (mounted) {
        if (controller.text.trim().isEmpty) {
          _controller.clear();
        }
      }
    });
    super.initState();
  }

  @override
  void dispose() {
    controller.dispose();
    _scrollController.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> handleFullSearch(String submittedQuery) async {
    // 1. URL Detection & Redirection (Global search rule)
    if (submittedQuery.contains('jiosaavn.com/song/')) {
       _handleUrlSearch(submittedQuery);
       return;
    }

    // 2. Normalized navigation to Results mode
    fromHome = false;
    final String cleaned = submittedQuery.trim();
    if (cleaned.isNotEmpty && !search.contains(cleaned)) {
      search.insert(0, cleaned);
      if (search.length > 10) {
        search = search.sublist(0, 10);
      }
      Hive.box('settings').put('search', search);
    }
    await _controller.submit(submittedQuery);
  }

  Future<void> _handleUrlSearch(String url) async {
    try {
       final token = url.split('/').last;
       if (token.isNotEmpty) {
         final song = await SaavnAPI().getSongFromToken(token, 'song');
         if (song['songs'] != null && (song['songs'] as List).isNotEmpty) {
           if (!mounted) return;
           Navigator.push(
             context,
             PageRouteBuilder(
               opaque: false,
               pageBuilder: (_, __, ___) => PlayScreen(
                 songsList: song['songs'] as List,
                 index: 0,
                 offline: false,
                 fromDownloads: false,
                 fromMiniplayer: false,
                 recommend: true,
               ),
             ),
           );
         }
       }
    } catch (e) {
      log('Error handling URL search: $e');
    }
  }

  Future<void> getTrendingSearch() async {
    topSearch.value = await SaavnAPI().getTopSearches();
  }


  @override
  Widget build(BuildContext context) {
    fromHome ??= widget.fromHome;
    if (!status) {
      status = true;
      getTrendingSearch();
      if (widget.query.trim().isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _controller.submit(widget.query);
        });
      }
    }
    final search_ctrl.SearchViewState viewState = _controller.state;
    final Map<String, List<Map>> sections = _controller.sections;
    final List<Map> suggestions = _controller.suggestions;
    final bool hasQuery = _controller.query.trim().isNotEmpty;
    final bool shortQuery = _controller.query.trim().length < 2;
    final List<String> sortedKeys = [
      'Top Result',
      'Songs',
      'Artists',
      'Albums',
      'Playlists'
    ].where((key) => sections[key]?.isNotEmpty ?? false).toList();
    return PopScope(
      canPop: kIsWeb || !Platform.isIOS,
      child: GradientContainer(
        child: SafeArea(
        top: true,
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
                  onQueryChanged: _controller.onQueryChanged,
                  onSubmitted: handleFullSearch,
                  onClear: _controller.clear,
                  debounceDuration: Duration.zero,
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
                    child: (viewState == search_ctrl.SearchViewState.idle ||
                            viewState == search_ctrl.SearchViewState.typing ||
                            shortQuery)
                      ? SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (showHistory && search.isNotEmpty) ...[ 
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                      16, 24, 16, 12),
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
                                          letterSpacing: -0.4,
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
                                      contentPadding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 4,
                                      ),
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
                                            16, 20, 16, 10),
                                        child: Text(
                                          AppLocalizations.of(context)!
                                              .trendingSearch,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 22,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: -0.4,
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
                                                        horizontal: 16,
                                                        vertical: 6),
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
                          duration: const Duration(milliseconds: 200),
                          transitionBuilder: (child, animation) {
                            final slide = Tween<Offset>(
                              begin: const Offset(0, 0.03),
                              end: Offset.zero,
                            ).animate(animation);
                            return FadeTransition(
                              opacity: animation,
                              child: SlideTransition(
                                position: slide,
                                child: child,
                              ),
                            );
                          },
                          child: (_controller.expandedSection != null)
                             ? _buildExpandedSection()
                             : (viewState == search_ctrl.SearchViewState.loadingResults)
                               ? _buildLoadingState(context)
                               : (viewState == search_ctrl.SearchViewState.showingResults)
                               ? _buildResultsSections(
                                   context,
                                   sortedKeys,
                                   sections,
                                 )
                               : (viewState == search_ctrl.SearchViewState.showingSuggestions)
                               ? _buildSuggestionsList(suggestions)
                               : (viewState == search_ctrl.SearchViewState.loadingSuggestions)
                               ? _buildTypingHint(context)
                               : (viewState == search_ctrl.SearchViewState.empty)
                               ? nothingFound(context)
                               : (viewState == search_ctrl.SearchViewState.error)
                               ? _buildErrorState(context)
                               : const SizedBox.shrink(),
                            ), // AS (518)
                          ), // NL (363)
                  ), // SB (335)
                ), // GD (331)
              ), // Scaffold (328)
            ), // Expanded (327)
          ], // List (326)
        ), // Column (325)
      ), // SafeArea (323)
    ), // GC (322)
  ); // PopScope (320)
}
  Widget _buildLoadingState(BuildContext context) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.only(top: 20, bottom: 100),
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
            size: 64,
            color: Theme.of(context).colorScheme.secondary.withOpacity(0.4),
          ),
          const SizedBox(height: 16),
          Text(
            'No matches found',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Try a different spelling or\nsearch on YouTube',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              color: Theme.of(context).colorScheme.secondary.withOpacity(0.6),
            ),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: () async {
              final String searchQuery =
                  _controller.query.isEmpty ? widget.query : _controller.query;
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
        if (type == 'keyword') {
          handleFullSearch(title);
          return;
        }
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
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Row(
          children: [
            // Icon/Image
            SizedBox(
              width: 44,
              height: 44,
              child: type == 'keyword'
                ? const Icon(Icons.search_rounded, color: Colors.white54, size: 24)
                : ClipRRect(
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
                    type == 'keyword' ? 'Search suggestion' : '${type.toUpperCase()} • $subtitle',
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

  Widget _buildTypingHint(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
      child: Row(
        children: [
          const SizedBox(
            height: 18,
            width: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 10),
          Text(
            'Searching...',
            style: TextStyle(
              color: Colors.white.withOpacity(0.6),
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSuggestionsList(List<Map> suggestions) {
    return MediaQuery.removePadding(
      context: context,
      removeTop: true,
      child: SingleChildScrollView(
        controller: _scrollController,
        padding: const EdgeInsets.only(bottom: 25),
        physics: const BouncingScrollPhysics(),
        child: ListView.builder(
          physics: const NeverScrollableScrollPhysics(),
          shrinkWrap: true,
          itemCount: suggestions.length,
          padding: const EdgeInsets.only(top: 10),
          itemBuilder: (context, index) {
            final item = suggestions[index] as Map;
            return _buildSuggestionRow(item);
          },
        ),
      ),
    );
  }

  Widget _buildResultsSections(
    BuildContext context,
    List<String> sortedKeys,
    Map<String, List<Map>> sections,
  ) {
    return MediaQuery.removePadding(
      context: context,
      removeTop: true,
      child: SingleChildScrollView(
        key: const PageStorageKey('search-results'),
        controller: _scrollController,
        padding: const EdgeInsets.only(bottom: 25),
        physics: const BouncingScrollPhysics(),
        child: Column(
          children: sortedKeys.map<Widget>(
            (e) {
              final String key = e.toString();
              final List<Map>? value = sections[key];

              if (value == null || value.isEmpty) {
                return const SizedBox();
              }

              // Section Heading + View All
              Widget heading = Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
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
                        onTap: () => _controller.openSection(key),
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
                content = ListView.builder(
                  itemCount: value.length > 4 ? 4 : value.length,
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  physics: const NeverScrollableScrollPhysics(),
                  itemBuilder: (context, index) {
                    final item = value[index];
                    return ListTile(
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 25),
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: CachedNetworkImage(
                          imageUrl: kIsWeb
                              ? WebHelper.getProxiedUri(
                                      Uri.parse(
                                        item['image']
                                            .toString()
                                            .replaceAll('http:', 'https:'),
                                      ),
                                    )
                                    .toString()
                              : item['image']
                                  .toString()
                                  .replaceAll('http:', 'https:'),
                          width: 48,
                          height: 48,
                          fit: BoxFit.cover,
                          placeholder: (context, url) => const Image(
                            image: AssetImage('assets/cover.jpg'),
                          ),
                        ),
                      ),
                      title: Text(
                        item['title'].toString().unescape(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                          color: Colors.white,
                        ),
                      ),
                      subtitle: Text(
                        item['subtitle'].toString().unescape(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.7),
                          fontSize: 13,
                        ),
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
                content = SizedBox(
                  height: 180,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: value.length > 4 ? 4 : value.length,
                    itemBuilder: (context, index) {
                      final item = value[index];
                      final bool isArtist =
                          key == 'Artists' ||
                              (key == 'Top Result' &&
                                  item['type'] == 'artist');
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
                                borderRadius:
                                    BorderRadius.circular(isArtist ? 60 : 8),
                                child: CachedNetworkImage(
                                  imageUrl: kIsWeb
                                      ? WebHelper.getProxiedUri(
                                              Uri.parse(
                                                item['image']
                                                    .toString()
                                                    .replaceAll(
                                                        'http:', 'https:'),
                                              ),
                                            )
                                            .toString()
                                      : item['image']
                                          .toString()
                                          .replaceAll('http:', 'https:'),
                                  width: 120,
                                  height: 120,
                                  fit: BoxFit.cover,
                                  placeholder: (context, url) => const Image(
                                    image: AssetImage('assets/cover.jpg'),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                item['title'].toString().unescape(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.white,
                                ),
                              ),
                              Text(
                                item['subtitle'].toString().unescape(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.white.withOpacity(0.7),
                                ),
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
    );
  }

  Widget _buildErrorState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.wifi_off_rounded,
              size: 46,
              color: Colors.white54,
            ),
            const SizedBox(height: 12),
            const Text(
              'Connection issue',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Try again in a moment.',
              style: TextStyle(
                fontSize: 13,
                color: Colors.white.withOpacity(0.6),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExpandedSection() {
    final String section = _controller.expandedSection ?? '';
    final List<Map> expandedResults = _controller.expandedResults;
    final bool loadingMore = _controller.loadingMore;
    final bool isArtist = section == 'Artists';
    return Column(
      children: [
        // Section Header
        Container(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                section,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded, color: Colors.white, size: 22),
                onPressed: _controller.closeSection,
              ),
            ],
          ),
        ),
        // Results List
        Expanded(
          child: ListView.builder(
            controller: _scrollController,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 100),
            itemCount: expandedResults.length + 1,
            itemBuilder: (context, index) {
              if (index == expandedResults.length) {
                return loadingMore 
                  ? const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
                  : const SizedBox(height: 50);
              }
              final item = expandedResults[index] as Map;
              final bool isArtistItem = isArtist || item['type'] == 'artist';
              
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(isArtistItem ? 60 : 6),
                  child: CachedNetworkImage(
                    imageUrl: kIsWeb
                        ? WebHelper.getProxiedUri(Uri.parse(
                            item['image'].toString().replaceAll('http:', 'https:'),
                          )).toString()
                        : item['image'].toString().replaceAll('http:', 'https:'),
                    width: 52,
                    height: 52,
                    fit: BoxFit.cover,
                    placeholder: (context, url) => const Image(image: AssetImage('assets/cover.jpg')),
                  ),
                ),
                title: Text(
                  item['title'].toString().unescape(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: Colors.white),
                ),
                subtitle: Text(
                  item['subtitle'].toString().unescape(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 13),
                ),
                trailing: (item['type'] == 'song') ? SongTileTrailingMenu(data: item) : null,
                onTap: () {
                   if (item['type'] == 'song') {
                      Navigator.push(
                        context,
                        PageRouteBuilder(
                          opaque: false,
                          pageBuilder: (_, __, ___) => PlayScreen(
                            songsList: expandedResults,
                            index: index,
                            offline: false,
                            fromDownloads: false,
                            fromMiniplayer: false,
                            recommend: true,
                          ),
                        ),
                      );
                   } else if (item['type'] == 'artist') {
                      Navigator.push(
                        context,
                        PageRouteBuilder(
                          opaque: false,
                          pageBuilder: (_, __, ___) => ArtistSearchPage(data: item),
                        ),
                      );
                   } else {
                      Navigator.push(
                        context,
                        PageRouteBuilder(
                          opaque: false,
                          pageBuilder: (_, __, ___) => SongsListPage(listItem: item),
                        ),
                      );
                   }
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
