import 'dart:io' if (dart.library.html) 'package:soul/Helpers/platform_stub.dart';
import 'dart:math';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:soul/APIs/api_selector.dart';
import 'package:soul/CustomWidgets/horizontal_albumlist.dart';
import 'package:soul/CustomWidgets/like_button.dart';
import 'package:soul/CustomWidgets/on_hover.dart';
import 'package:soul/CustomWidgets/speed_dial_carousel.dart';
import 'package:soul/CustomWidgets/snackbar.dart';
import 'package:soul/CustomWidgets/song_tile_trailing_menu.dart';
import 'package:soul/Helpers/extensions.dart';
import 'package:soul/Helpers/format.dart';
import 'package:soul/Screens/Common/song_list.dart';
import 'package:soul/Screens/Player/audioplayer.dart';
import 'package:soul/Screens/Search/artists.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:soul/generated/app_localizations.dart';
import 'package:soul/Helpers/web_helper.dart';
import 'package:hive/hive.dart';

class SaavnHomePage extends StatefulWidget {
  const SaavnHomePage({Key? key}) : super(key: key);
  @override
  SaavnHomePageState createState() => SaavnHomePageState();
}

class SaavnHomePageState extends State<SaavnHomePage>
    with AutomaticKeepAliveClientMixin<SaavnHomePage> {
  bool fetched = false;
  List playlists = ['recent', 'playlist'];
  List preferredLanguage = [];
  List likedRadio = [];
  Map data = {};
  List lists = ['recent', 'playlist'];

  List recentList = [];
  Map likedArtists = {};
  List blacklistedHomeSections = [];
  List playlistNames = [];
  Map playlistDetails = {};

  int recentIndex = 0;
  int playlistIndex = 1;
  List quickPicks = [];
  int _quickPicksPage = 0;
  final PageController _quickPicksController = PageController(viewportFraction: 0.9);

  @override
  void initState() {
    super.initState();
    preferredLanguage = Hive.box('settings')
        .get('preferredLanguage', defaultValue: ['Hindi']) as List;
    likedRadio = Hive.box('settings').get('likedRadio', defaultValue: []) as List;
    data = Hive.box('cache').get('homepage', defaultValue: {}) as Map;
    final List collections = data['collections'] as List? ?? [];
    lists = ['recent', 'playlist', ...collections];

    playlistDetails =
        Hive.box('settings').get('playlistDetails', defaultValue: {}) as Map;
    
    recentList = Hive.box('cache').get('recentSongs', defaultValue: []) as List;
    likedArtists =
        Hive.box('settings').get('likedArtists', defaultValue: {}) as Map;
    blacklistedHomeSections = Hive.box('settings')
        .get('blacklistedHomeSections', defaultValue: []) as List;
    final List? pn = Hive.box('settings').get('playlistNames') as List?;
    playlistNames = pn?.toList() ?? ['Favorite Songs'];

    getQuickPicks();

    Hive.box('cache').watch(key: 'recentSongs').listen((event) {
      if (mounted) getQuickPicks();
    });

    // Initial data fetch
    if (!fetched) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !fetched) {
          getHomePageData();
        }
      });
    }
  }

  @override
  void dispose() {
    _quickPicksController.dispose();
    super.dispose();
  }

  Future<void> getHomePageData() async {
    print('Fetching Saavn Home Page Data...');
    try {
      Map recievedData = await SaavnAPI().fetchHomePageData();
      print('Saavn API Response: ${recievedData.keys}');
      
      if (recievedData.isNotEmpty) {
        Hive.box('cache').put('homepage', recievedData);
        data = recievedData;
        final List collections = recievedData['collections'] as List? ?? [];
        lists = ['recent', 'playlist', ...collections];
        lists.insert((lists.length / 2).round(), 'likedArtists');
      } else {
        print('Saavn API returned empty data');
      }
      
      if (mounted) {
        setState(() {});
      }
      
      recievedData = await FormatResponse.formatPromoLists(data);
      if (recievedData.isNotEmpty) {
        Hive.box('cache').put('homepage', recievedData);
        data = recievedData;
        final List collections = recievedData['collections'] as List? ?? [];
        lists = ['recent', 'playlist', ...collections];
        lists.insert((lists.length / 2).round(), 'likedArtists');
      }
      
      fetched = true;
      if (mounted) {
        setState(() {});
      }
      getQuickPicks();
    } catch (e) {
      print('Error fetching home page data: $e');
    }
  }

  Future<void> getQuickPicks() async {
    final List localRecent = Hive.box('cache').get('recentSongs', defaultValue: []) as List;
    List augmented = List.from(localRecent);
    
    // If not enough data, get recommendations based on what we have
    if (augmented.length < 15 && augmented.isNotEmpty) {
      try {
        // Get recos for the top 2 recently played songs
        for (var i = 0; i < min(augmented.length, 2); i++) {
          final String songId = augmented[i]['id']?.toString() ?? '';
          if (songId.isEmpty) continue;
          
          final recos = await SaavnAPI().getReco(songId);
          final Set existingIds = augmented
              .where((e) => e != null && e['id'] != null)
              .map((e) => e['id'].toString())
              .toSet();
              
          for (var song in recos) {
            if (song != null && 
                song['id'] != null && 
                !existingIds.contains(song['id'].toString())) {
              augmented.add(song);
              existingIds.add(song['id'].toString());
            }
            if (augmented.length >= 20) break;
          }
        }
      } catch (e) {
        debugPrint('QuickPicks Augmentation Error: $e');
      }
    }

    // Still empty or too small? Fallback to home data trending
    if (augmented.length < 5 && data.isNotEmpty) {
      try {
        for (final listKey in lists.skip(2)) {
          if (data[listKey] is List) {
            final List songs = (data[listKey] as List)
                .where((item) => item is Map && item['type'] == 'song')
                .toList();
            for (var s in songs) {
              if (s != null && !augmented.any((e) => e != null && e['id'] == s['id'])) {
                augmented.add(s);
              }
              if (augmented.length >= 20) break;
            }
          }
          if (augmented.length >= 20) break;
        }
      } catch (e) {
        debugPrint('QuickPicks Fallback Augmentation Error: $e');
      }
    }

    if (mounted) {
      setState(() {
        recentList = localRecent;
        quickPicks = augmented.take(20).toList();
      });
    }
  }

  String getSubTitle(Map item) {
    try {
      final type = item['type'];
      switch (type) {
        case 'charts':
          return '';
        case 'radio_station':
          return item['subtitle'] == null || item['subtitle'].toString() == 'null'
              ? ''
              : 'Radio • ${item['subtitle'].toString().unescape()}';
        case 'playlist':
          return item['subtitle'] == null || item['subtitle'].toString() == 'null'
              ? 'Playlist • JioSaavn'
              : 'Playlist • ${item['subtitle'].toString().unescape()}';
        case 'song':
          return item['artist'] == null || item['artist'].toString() == 'null'
              ? ''
              : 'Single • ${item['artist'].toString().unescape()}';
        case 'album':
          if (item['more_info'] is Map &&
              item['more_info']['artistMap'] is Map) {
            final List? artistsList =
                item['more_info']['artistMap']['artists'] as List?;
            if (artistsList != null) {
              final artists =
                  artistsList.map((artist) => artist['name']).toList();
              return 'Album • ${artists.join(', ').toString().unescape()}';
            }
          }
          if (item['subtitle'] != null &&
              item['subtitle'] != '' &&
              item['subtitle'].toString() != 'null') {
            return 'Album • ${item['subtitle'].toString().unescape()}';
          }
          return 'Album';
        default:
          if (item['more_info'] is Map &&
              item['more_info']['artistMap'] is Map) {
            final List? artistsList =
                item['more_info']['artistMap']['artists'] as List?;
            if (artistsList != null) {
              final artists =
                  artistsList.map((artist) => artist['name']).toList();
              return artists.join(', ').toString().unescape();
            }
          }
          return item['subtitle'] == null || item['subtitle'].toString() == 'null'
              ? ''
              : item['subtitle'].toString().unescape();
      }
    } catch (e) {
      return item['subtitle'] == null || item['subtitle'].toString() == 'null'
          ? ''
          : item['subtitle'].toString().unescape();
    }
  }

  @override
  bool get wantKeepAlive => true;

  

  @override
  Widget build(BuildContext context) {
    super.build(context);

    double boxSize =
        MediaQuery.of(context).size.height > MediaQuery.of(context).size.width
            ? MediaQuery.of(context).size.width / 2
            : MediaQuery.of(context).size.height / 2.5;
    if (boxSize > 250) boxSize = 250;

    final double playlistCardSize = boxSize - 30;

    if (recentList.length < playlistNames.length) {
      recentIndex = 1;
      playlistIndex = 0;
    } else {
      recentIndex = 1;
      playlistIndex = 0;
    }
    if (data.isEmpty && recentList.isEmpty) {
      return const SliverFillRemaining(
        child: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 25),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, idx) {
              if (idx == 0) {
                // Quick Picks Section (Horizontal Scroll, 4 items per slide)
                const int itemsPerSlide = 4;
                
                // Use the prepared quickPicks list
                List totalQuickPicks = quickPicks;
                
                if (totalQuickPicks.isEmpty) return const SizedBox();

                final int slideCount = (totalQuickPicks.length / itemsPerSlide).ceil();

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const Text(
                            'Quick picks',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              letterSpacing: -0.4,
                            ),
                          ),
                          GestureDetector(
                            onTap: () {
                              Navigator.push(
                                context,
                                PageRouteBuilder(
                                  opaque: false,
                                  pageBuilder: (_, __, ___) => PlayScreen(
                                    songsList: totalQuickPicks,
                                    index: 0,
                                    offline: false,
                                    fromDownloads: false,
                                    fromMiniplayer: false,
                                    recommend: true,
                                  ),
                                ),
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: Colors.white.withOpacity(0.15),
                                  width: 1.2,
                                ),
                              ),
                              child: Text(
                                'PLAY ALL',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white.withOpacity(0.9),
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      height: 250, // Height for 4 items (~62px each)
                      child: PageView.builder(
                        controller: _quickPicksController,
                        onPageChanged: (int page) {
                          setState(() {
                            _quickPicksPage = page;
                          });
                        },
                        itemCount: slideCount,
                        itemBuilder: (context, slideIdx) {
                          final int start = slideIdx * itemsPerSlide;
                          final List slideItems = totalQuickPicks.skip(start).take(itemsPerSlide).toList();

                          return SizedBox(
                            width: MediaQuery.of(context).size.width * 0.9,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: slideItems.map((item) {
                                return GestureDetector(
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      PageRouteBuilder(
                                        opaque: false,
                                        pageBuilder: (_, __, ___) => PlayScreen(
                                          songsList: totalQuickPicks,
                                          index: totalQuickPicks.indexOf(item),
                                          offline: false,
                                          fromDownloads: false,
                                          fromMiniplayer: false,
                                          recommend: true,
                                        ),
                                      ),
                                    );
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: Row(
                                      children: [
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(6),
                                          child: CachedNetworkImage(
                                            imageUrl: kIsWeb
                                                ? WebHelper.getProxiedUri(Uri.parse(
                                                    item['image']
                                                        .toString()
                                                        .replaceAll('http:', 'https:')
                                                        .replaceAll('50x50', '150x150'),
                                                  )).toString()
                                                : item['image']
                                                    .toString()
                                                    .replaceAll('http:', 'https:')
                                                    .replaceAll('50x50', '150x150'),
                                            width: 48,
                                            height: 48,
                                            fit: BoxFit.cover,
                                            placeholder: (context, url) => const Image(
                                              image: AssetImage('assets/cover.jpg'),
                                              fit: BoxFit.cover,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                item['title'].toString().unescape(),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 15,
                                                  color: Colors.white,
                                                ),
                                              ),
                                              if (item['artist'] != null &&
                                                  item['artist'].toString() !=
                                                      'null')
                                                Text(
                                                  item['artist']
                                                      .toString()
                                                      .unescape(),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 13,
                                                    color: Colors.white
                                                        .withOpacity(0.5),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                        SongTileTrailingMenu(data: item),
                                      ],
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          );
                        },
                      ),
                    ),
                    if (slideCount > 1)
                      Padding(
                        padding: const EdgeInsets.only(top: 10, bottom: 20),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(
                            slideCount,
                            (index) => AnimatedContainer(
                              duration: const Duration(milliseconds: 300),
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              height: 6,
                              width: _quickPicksPage == index ? 16 : 6,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(3),
                                color: _quickPicksPage == index
                                    ? Theme.of(context).colorScheme.secondary
                                    : Colors.white.withOpacity(0.2),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              }

              if (idx == 1) {
                // Speed Dial (Horizontal)
                List speedDialList = [];
                if (recentList.length >= 5) {
                  speedDialList = recentList.skip(4).take(10).toList();
                } else if (data.isNotEmpty) {
                  // Get albums/playlists from API data
                  for (final listKey in lists.skip(2)) {
                    if (data[listKey] != null) {
                      final items = (data[listKey] as List)
                          .where((item) => 
                              item['type'] == 'album' || 
                              item['type'] == 'playlist')
                          .take(10)
                          .toList();
                      if (items.isNotEmpty) {
                        speedDialList = items;
                        break;
                      }
                    }
                  }
                }
                
                if (speedDialList.isEmpty) return const SizedBox();
                
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      color: Colors.transparent,
                      padding: const EdgeInsets.fromLTRB(16, 28, 16, 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Speed Dial',
                                  style: TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                    letterSpacing: -0.6,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Your frequent plays',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Colors.white.withOpacity(0.6),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (speedDialList.length > 6)
                            TextButton(
                              onPressed: () {},
                              style: TextButton.styleFrom(
                                foregroundColor:
                                    Theme.of(context).colorScheme.secondary,
                              ),
                              child: const Text(
                                'See All',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Container(
                      color: Colors.transparent,
                      padding: const EdgeInsets.only(bottom: 20),
                      child: SpeedDialCarousel(
                        items: speedDialList,
                        onTap: (int index) {
                          Navigator.push(
                            context,
                            PageRouteBuilder(
                              opaque: false,
                              transitionDuration:
                                  const Duration(milliseconds: 300),
                              reverseTransitionDuration:
                                  const Duration(milliseconds: 250),
                              pageBuilder: (_, __, ___) => SpeedDialDetailPage(
                                item: speedDialList[index] as Map,
                                related: speedDialList,
                              ),
                              transitionsBuilder:
                                  (context, animation, secondary, child) {
                                final curve = CurvedAnimation(
                                  parent: animation,
                                  curve: Curves.easeOut,
                                );
                                return FadeTransition(
                                  opacity: curve,
                                  child: SlideTransition(
                                    position: Tween<Offset>(
                                      begin: const Offset(0, 0.08),
                                      end: Offset.zero,
                                    ).animate(curve),
                                    child: child,
                                  ),
                                );
                              },
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                );
              }



              if (lists[idx] == 'likedArtists') {
                final List likedArtistsList = likedArtists.values.toList();
                return likedArtists.isEmpty
                    ? const SizedBox()
                    : Column(
                        children: [
                          Row(
                            children: [
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 24, 16, 12),
                                child: Text(
                                  'Liked Artists',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.4,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 0),
                          HorizontalAlbumsList(
                            songsList: likedArtistsList,
                            onTap: (int idx) {
                              Navigator.push(
                                context,
                                PageRouteBuilder(
                                  opaque: false,
                                  pageBuilder: (_, __, ___) => ArtistSearchPage(
                                    data: likedArtistsList[idx] as Map,
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      );
              }
              return (data[lists[idx]] == null ||
                      blacklistedHomeSections.contains(
                        data['modules'][lists[idx]]?['title']
                            ?.toString()
                            .toLowerCase(),
                      ))
                  ? const SizedBox()
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
                            child: Text(
                            (data['modules'][lists[idx]]?['title']?.toString().unescape() ?? '') == 'From the community'
                                ? 'From the Soul'
                                : (data['modules'][lists[idx]]?['title']?.toString().unescape() ?? ''),
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                            ),
                          ),
                        ),
                        SizedBox(
                          height: boxSize + 15,
                          child: ListView.builder(
                            physics: const BouncingScrollPhysics(),
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            itemCount: data['modules'][lists[idx]]?['title']
                                        ?.toString() ==
                                    'Radio Stations'
                                ? (data[lists[idx]] as List).length +
                                    likedRadio.length
                                : (data[lists[idx]] as List).length,
                            itemBuilder: (context, index) {
                              Map item;
                              if (data['modules'][lists[idx]]?['title']
                                      ?.toString() ==
                                  'Radio Stations') {
                                index < likedRadio.length
                                    ? item = likedRadio[index] as Map
                                    : item = data[lists[idx]]
                                        [index - likedRadio.length] as Map;
                              } else {
                                item = data[lists[idx]][index] as Map;
                              }
                              final currentSongList = data[lists[idx]]
                                  .where((e) => e['type'] == 'song')
                                  .toList();
                              final subTitle = getSubTitle(item);
                              if (item.isEmpty) return const SizedBox();
                              return GestureDetector(
                                onLongPress: () {
                                  Feedback.forLongPress(context);
                                  showDialog(
                                    context: context,
                                    builder: (context) {
                                      return InteractiveViewer(
                                        child: Stack(
                                          children: [
                                            GestureDetector(
                                              onTap: () =>
                                                  Navigator.pop(context),
                                            ),
                                            AlertDialog(
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(15.0),
                                              ),
                                              backgroundColor:
                                                  Colors.transparent,
                                              contentPadding: EdgeInsets.zero,
                                              content: Card(
                                                elevation: 5,
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                    item['type'] ==
                                                            'radio_station'
                                                        ? 1000.0
                                                        : 15.0,
                                                  ),
                                                ),
                                                clipBehavior: Clip.antiAlias,
                                                child: CachedNetworkImage(
                                                  fit: BoxFit.cover,
                                                  errorWidget:
                                                      (context, _, __) =>
                                                          const Image(
                                                    fit: BoxFit.cover,
                                                    image: AssetImage(
                                                      'assets/cover.jpg',
                                                    ),
                                                  ),
                                                  imageUrl: kIsWeb
                                                      ? WebHelper.getProxiedUri(Uri.parse(
                                                          item['image']
                                                              .toString()
                                                              .replaceAll(
                                                                'http:',
                                                                'https:',
                                                              )
                                                              .replaceAll(
                                                                '50x50',
                                                                '500x500',
                                                              )
                                                              .replaceAll(
                                                                '150x150',
                                                                '500x500',
                                                              ),
                                                        )).toString()
                                                      : item['image']
                                                          .toString()
                                                          .replaceAll(
                                                            'http:',
                                                            'https:',
                                                          )
                                                          .replaceAll(
                                                            '50x50',
                                                            '500x500',
                                                          )
                                                          .replaceAll(
                                                            '150x150',
                                                            '500x500',
                                                          ),
                                                  placeholder: (context, url) =>
                                                      Image(
                                                    fit: BoxFit.cover,
                                                    image: (item['type'] ==
                                                                'playlist' ||
                                                            item['type'] ==
                                                                'album')
                                                        ? const AssetImage(
                                                            'assets/album.png',
                                                          )
                                                        : item['type'] ==
                                                                'artist'
                                                            ? const AssetImage(
                                                                'assets/artist.png',
                                                              )
                                                            : const AssetImage(
                                                                'assets/cover.jpg',
                                                              ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  );
                                },
                                onTap: () {
                                  if (item['type'] == 'radio_station') {
                                    ShowSnackBar().showSnackBar(
                                      context,
                                      AppLocalizations.of(context)!
                                          .connectingRadio,
                                      duration: const Duration(seconds: 2),
                                    );
                                    SaavnAPI()
                                        .createRadio(
                                      names: item['more_info']
                                                      ['featured_station_type']
                                                  .toString() ==
                                              'artist'
                                          ? [
                                              item['more_info']['query']
                                                  .toString()
                                            ]
                                          : [item['id'].toString()],
                                      language: item['more_info']['language']
                                              ?.toString() ??
                                          'hindi',
                                      stationType: item['more_info']
                                              ['featured_station_type']
                                          .toString(),
                                    )
                                        .then((value) {
                                      if (value != null) {
                                        SaavnAPI()
                                            .getRadioSongs(stationId: value)
                                            .then((value) {
                                          value.shuffle();
                                          Navigator.push(
                                            context,
                                            PageRouteBuilder(
                                              opaque: false,
                                              pageBuilder: (_, __, ___) =>
                                                  PlayScreen(
                                                songsList: value,
                                                index: 0,
                                                offline: false,
                                                fromDownloads: false,
                                                fromMiniplayer: false,
                                                recommend: true,
                                              ),
                                            ),
                                          );
                                        });
                                      }
                                    });
                                  } else {
                                    Navigator.push(
                                      context,
                                      PageRouteBuilder(
                                        opaque: false,
                                        pageBuilder: (_, __, ___) =>
                                            item['type'] == 'song'
                                                ? PlayScreen(
                                                    songsList:
                                                        currentSongList as List,
                                                    index: currentSongList
                                                        .indexWhere(
                                                      (e) =>
                                                          e['id'] == item['id'],
                                                    ),
                                                    offline: false,
                                                    fromDownloads: false,
                                                    fromMiniplayer: false,
                                                    recommend: true,
                                                  )
                                                : SongsListPage(
                                                    listItem: item,
                                                  ),
                                      ),
                                    );
                                  }
                                },
                                child: SizedBox(
                                  width: boxSize - 30,
                                  child: HoverBox(
                                    child: Card(
                                      elevation: 5,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(
                                          item['type'] == 'radio_station'
                                              ? 1000.0
                                              : 10.0,
                                        ),
                                      ),
                                      clipBehavior: Clip.antiAlias,
                                      child: CachedNetworkImage(
                                        fit: BoxFit.cover,
                                        errorWidget: (context, _, __) =>
                                            const Image(
                                          fit: BoxFit.cover,
                                          image: AssetImage(
                                            'assets/cover.jpg',
                                          ),
                                        ),
                                        imageUrl: kIsWeb
                                            ? WebHelper.getProxiedUri(Uri.parse(
                                                item['image']
                                                    .toString()
                                                    .replaceAll(
                                                      'http:',
                                                      'https:',
                                                    )
                                                    .replaceAll(
                                                      '50x50',
                                                      '500x500',
                                                    )
                                                    .replaceAll(
                                                      '150x150',
                                                      '500x500',
                                                    ),
                                              )).toString()
                                            : item['image']
                                                .toString()
                                                .replaceAll(
                                                  'http:',
                                                  'https:',
                                                )
                                                .replaceAll(
                                                  '50x50',
                                                  '500x500',
                                                )
                                                .replaceAll(
                                                  '150x150',
                                                  '500x500',
                                                ),
                                        placeholder: (context, url) => Image(
                                          fit: BoxFit.cover,
                                          image: (item['type'] == 'playlist' ||
                                                  item['type'] == 'album')
                                              ? const AssetImage(
                                                  'assets/album.png',
                                                )
                                              : item['type'] == 'artist'
                                                  ? const AssetImage(
                                                      'assets/artist.png',
                                                    )
                                                  : const AssetImage(
                                                      'assets/cover.jpg',
                                                    ),
                                        ),
                                      ),
                                    ),
                                    builder: (
                                      BuildContext context,
                                      bool isHover,
                                      Widget? child,
                                    ) {
                                      return Card(
                                        color:
                                            isHover ? null : Colors.transparent,
                                        elevation: 0,
                                        margin: EdgeInsets.zero,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            10.0,
                                          ),
                                        ),
                                        clipBehavior: Clip.antiAlias,
                                        child: Column(
                                          children: [
                                            Stack(
                                              children: [
                                                SizedBox.square(
                                                  dimension: boxSize - 30,
                                                  child: child,
                                                ),
                                                if (isHover &&
                                                    (item['type'] == 'song' ||
                                                        item['type'] ==
                                                            'radio_station'))
                                                  Positioned.fill(
                                                    child: Container(
                                                      margin:
                                                          const EdgeInsets.all(
                                                        4.0,
                                                      ),
                                                      decoration: BoxDecoration(
                                                        color: Colors.black54,
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(
                                                          item['type'] ==
                                                                  'radio_station'
                                                              ? 1000.0
                                                              : 10.0,
                                                        ),
                                                      ),
                                                      child: Center(
                                                        child: DecoratedBox(
                                                          decoration:
                                                              BoxDecoration(
                                                            color:
                                                                Colors.black87,
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                              1000.0,
                                                            ),
                                                          ),
                                                          child: Icon(
                                                            Icons
                                                                .play_arrow_rounded,
                                                            size: 50.0,
                                                            color: Colors.white,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                if (item['type'] ==
                                                        'radio_station' &&
                                                    (!kIsWeb && (Platform.isAndroid ||
                                                        Platform.isIOS) ||
                                                        isHover))
                                                  Align(
                                                    alignment:
                                                        Alignment.topRight,
                                                    child: IconButton(
                                                      icon: likedRadio
                                                              .contains(item)
                                                          ? Icon(
                                                              Icons
                                                                  .favorite_rounded,
                                                              color: Colors.red,
                                                            )
                                                          : Icon(
                                                              Icons
                                                                  .favorite_border_rounded,
                                                            ),
                                                      tooltip: likedRadio
                                                              .contains(item)
                                                          ? AppLocalizations.of(
                                                              context,
                                                            )!
                                                              .unlike
                                                          : AppLocalizations.of(
                                                              context,
                                                            )!
                                                              .like,
                                                      onPressed: () {
                                                        likedRadio
                                                                .contains(item)
                                                            ? likedRadio
                                                                .remove(item)
                                                            : likedRadio
                                                                .add(item);
                                                        Hive.box('settings')
                                                            .put(
                                                          'likedRadio',
                                                          likedRadio,
                                                        );
                                                        setState(() {});
                                                      },
                                                    ),
                                                  ),
                                                if (item['type'] == 'song' ||
                                                    item['duration'] != null)
                                                  Align(
                                                    alignment:
                                                        Alignment.topRight,
                                                    child: Row(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        if (isHover)
                                                          LikeButton(
                                                            mediaItem: null,
                                                            data: item,
                                                          ),
                                                        SongTileTrailingMenu(
                                                          data: item,
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                              ],
                                            ),
                                            Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 10.0,
                                              ),
                                              child: Column(
                                                children: [
                                                  Text(
                                                    item['title']
                                                            ?.toString()
                                                            .unescape() ??
                                                        '',
                                                    textAlign: TextAlign.center,
                                                    softWrap: false,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                  ),
                                                  if (subTitle != '')
                                                    Text(
                                                      subTitle,
                                                      textAlign:
                                                          TextAlign.center,
                                                      softWrap: false,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        fontSize: 11,
                                                        color: Colors.white70,
                                                      ),
                                                    )
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                      );
              },
              childCount: data.isEmpty ? 2 : lists.length,
            ),
          ),
    );
  }
}
