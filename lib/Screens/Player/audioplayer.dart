import 'dart:async';
import 'dart:io' if (dart.library.html) 'package:soul/Helpers/platform_stub.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:math';
import 'dart:ui' as ui;

import 'package:soul/Screens/Player/player_state.dart';
import 'package:soul/Screens/Player/up_next_sheet.dart';
import 'package:soul/Screens/Player/state_driven_miniplayer.dart';
import 'package:soul/CustomWidgets/miniplayer.dart';

import 'package:audio_service/audio_service.dart';
import 'package:soul/CustomWidgets/add_playlist.dart';
import 'package:soul/CustomWidgets/animated_text.dart';
import 'package:soul/CustomWidgets/copy_clipboard.dart';
import 'package:soul/CustomWidgets/download_button.dart';
import 'package:soul/CustomWidgets/empty_screen.dart';
import 'package:soul/CustomWidgets/equalizer.dart';
import 'package:soul/CustomWidgets/like_button.dart';
import 'package:soul/CustomWidgets/popup.dart';
import 'package:soul/CustomWidgets/seek_bar.dart';
import 'package:soul/CustomWidgets/snackbar.dart';
import 'package:soul/CustomWidgets/textinput_dialog.dart';
import 'package:soul/Helpers/config.dart';
import 'package:soul/Helpers/dominant_color.dart';
import 'package:soul/Helpers/lyrics.dart';
import 'package:soul/Helpers/mediaitem_converter.dart';
import 'package:soul/Screens/Common/song_list.dart';
import 'package:soul/Screens/Search/albums.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flip_card/flip_card.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart';
import 'package:soul/generated/app_localizations.dart';
import 'package:get_it/get_it.dart';
import 'package:hive/hive.dart';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:path_provider/path_provider.dart' if (dart.library.html) 'package:soul/Helpers/platform_stub.dart';
import 'package:rxdart/rxdart.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:soul/APIs/api_selector.dart';
import 'package:soul/Helpers/web_helper.dart';
import 'package:soul/Services/audio_handler_types.dart';
export 'package:soul/Services/audio_handler_types.dart';
import 'package:soul/Helpers/lyric_parser.dart';
import 'package:soul/Screens/Player/synced_lyrics.dart';

class PlayScreen extends StatefulWidget {
  final List songsList;
  final bool fromMiniplayer;
  final bool? offline;
  final int index;
  final bool recommend;
  final bool fromDownloads;
  const PlayScreen({
    super.key,
    required this.index,
    required this.songsList,
    required this.fromMiniplayer,
    required this.offline,
    required this.recommend,
    required this.fromDownloads,
  });
  @override
  _PlayScreenState createState() => _PlayScreenState();
}

class _PlayScreenState extends State<PlayScreen> with TickerProviderStateMixin {
  bool fromMiniplayer = false;
  final String preferredQuality = Hive.box('settings')
      .get('streamingQuality', defaultValue: '96 kbps')
      .toString();
  final String repeatMode =
      Hive.box('settings').get('repeatMode', defaultValue: 'None').toString();
  final bool enforceRepeat =
      Hive.box('settings').get('enforceRepeat', defaultValue: false) as bool;
  final String gradientType = Hive.box('settings')
      .get('gradientType', defaultValue: 'halfDark')
      .toString();
  final bool getLyricsOnline =
      Hive.box('settings').get('getLyricsOnline', defaultValue: true) as bool;

  List<MediaItem> globalQueue = [];
  int globalIndex = 0;
  List response = [];
  bool offline = false;
  bool fromDownloads = false;
  String defaultCover = '';
  final MyTheme currentTheme = GetIt.I<MyTheme>();
  final ValueNotifier<List<Color?>?> gradientColor =
      ValueNotifier<List<Color?>?>(GetIt.I<MyTheme>().playGradientColor);
  // final PanelController _panelController = PanelController(); // Removed: using state-driven architecture instead
  final PanelController _panelController = PanelController(); // Kept for NameNControls signature compatibility
  // Animation controller for Up Next sheet position
  // Value 0.0 = Fully Open
  // Value 1.0 = Fully Closed (Dismissed)
  late AnimationController _upNextController;
  late Animation<double> _upNextAnimation;
  double _dragOffset = 0.0;
  
  final ValueNotifier<String> activePanel = ValueNotifier<String>('none');
  late AudioPlayerHandler audioHandler;
  GlobalKey<FlipCardState> cardKey = GlobalKey<FlipCardState>();

  void sleepTimer(int time) {
    audioHandler.customAction('sleepTimer', {'time': time});
  }

  void sleepCounter(int count) {
    audioHandler.customAction('sleepCounter', {'count': count});
  }

  late Duration _time;

  Future<void> main() async {
    await Hive.openBox('Favorite Songs');
  }

  void _togglePanel(String panel) {
    if (activePanel.value == panel && playerState.isUpNextOpen) {
      playerState.closeUpNext();
      activePanel.value = 'none';
      return;
    }

    activePanel.value = panel;

    if (panel == 'queue') {
      playerState.openUpNext(tab: 'UP NEXT');
    } else if (panel == 'lyrics') {
      playerState.openUpNext(tab: 'LYRICS');
    } else if (panel == 'related') {
      playerState.openUpNext(tab: 'RELATED');
    }
  }

  void _onPlayerStateChanged() {
      if (playerState.value == PlayerDisplayState.upNextOpen) {
          // Animate Open
          _dragOffset = 0.0;
          _upNextController.animateTo(0.0, curve: Curves.easeOutCubic);
      } else {
          // Animate Close
          // If already closed (1.0), this does nothing
          if (_upNextController.value != 1.0) {
              _upNextController.animateTo(1.0, curve: Curves.easeInCubic);
          }
          // Ensure bottom tabs reappear when Up Next is dismissed
          if (activePanel.value != 'none') {
            activePanel.value = 'none';
          }
      }
  }

  @override
  void dispose() {
    playerState.removeListener(_onPlayerStateChanged);
    _upNextController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    playerState.showFullPlayer();
    
    // Initialize Animation Controller
    _upNextController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
      upperBound: 1.0,  // We'll map 0..1 to 0..sheetHeight
      lowerBound: 0.0,
      value: 1.0, // Start closed
    );
    
    _upNextAnimation = CurvedAnimation(
      parent: _upNextController, 
      curve: Curves.easeOutCubic,
    );
    
    // Listen to player state changes to trigger animations
    playerState.addListener(_onPlayerStateChanged);
    
    if (GetIt.I.isRegistered<AudioPlayerHandler>()) {
      audioHandler = GetIt.I<AudioPlayerHandler>();
    } else {
      // Defer navigation if the handler is missing (safety check)
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.pop(context);
      });
      return;
    }
    main();
    response = widget.songsList;
    globalIndex = widget.index;
    if (globalIndex == -1) {
      globalIndex = 0;
    }
    fromDownloads = widget.fromDownloads;
    if (widget.offline == null) {
      if (audioHandler.mediaItem.value?.extras!['url'].startsWith('http')
          as bool) {
        offline = false;
      } else {
        offline = true;
      }
    } else {
      offline = widget.offline!;
    }

    fromMiniplayer = widget.fromMiniplayer;
    if (!fromMiniplayer) {
      if (!kIsWeb && !Platform.isAndroid) {
        // Don't know why but it fixes the playback issue with iOS Side
        audioHandler.stop();
      }
      if (offline) {
        fromDownloads
            ? setDownValues(response)
            : (!kIsWeb && (Platform.isWindows || Platform.isLinux))
                ? setOffDesktopValues(response)
                : setOffValues(response);
      } else {
        setValues(response);
        updateNplay();
      }
    }
  }

  Future<MediaItem> setTags(SongModel response, Directory tempDir) async {
    String playTitle = response.title;
    playTitle == ''
        ? playTitle = response.displayNameWOExt
        : playTitle = response.title;
    String playArtist = response.artist!;
    playArtist == '<unknown>'
        ? playArtist = 'Unknown'
        : playArtist = response.artist!;

    final String playAlbum = response.album!;
    final int playDuration = response.duration ?? 180000;
    final String imagePath = '${tempDir.path}/${response.displayNameWOExt}.jpg';

    final MediaItem tempDict = MediaItem(
      id: response.id.toString(),
      album: playAlbum,
      duration: Duration(milliseconds: playDuration),
      title: playTitle.split('(')[0],
      artist: playArtist,
      genre: response.genre,
      artUri: Uri.file(imagePath),
      extras: {
        'url': response.data,
        'date_added': response.dateAdded,
        'date_modified': response.dateModified,
        'size': response.size,
        'year': response.getMap['year'],
      },
    );
    return tempDict;
  }

  void setOffDesktopValues(List response) {
    getTemporaryDirectory().then((tempDir) async {
      final dynamic file = File('${tempDir.path}/cover.jpg');
      if (!kIsWeb && !await file.exists()) {
        final byteData = await rootBundle.load('assets/cover.jpg');
        await file.writeAsBytes(
          byteData.buffer
              .asUint8List(byteData.offsetInBytes, byteData.lengthInBytes),
        );
      }
      globalQueue.addAll(
        response.map(
          (song) => MediaItem(
            id: song['id'].toString(),
            album: song['album'].toString(),
            artist: song['artist'].toString(),
            duration: Duration(
              seconds: int.parse(
                (song['duration'] == null || song['duration'] == 'null')
                    ? '180'
                    : song['duration'].toString(),
              ),
            ),
            title: song['title'].toString(),
            artUri: Uri.file(!kIsWeb ? file.path : ''),
            genre: song['genre'].toString(),
            extras: {
              'url': song['path'].toString(),
              'subtitle': song['subtitle'],
              'quality': song['quality'],
            },
          ),
        ),
      );
      updateNplay();
    });
  }

  void setOffValues(List response) {
    getTemporaryDirectory().then((tempDir) async {
      final dynamic file = File('${tempDir.path}/cover.jpg');
      if (!kIsWeb && !await file.exists()) {
        final byteData = await rootBundle.load('assets/cover.jpg');
        await file.writeAsBytes(
          byteData.buffer
              .asUint8List(byteData.offsetInBytes, byteData.lengthInBytes),
        );
      }
      for (int i = 0; i < response.length; i++) {
        globalQueue.add(
          await setTags(response[i] as SongModel, tempDir as dynamic),
        );
      }
      updateNplay();
    });
  }

  void setDownValues(List response) {
    globalQueue.addAll(
      response.map(
        (song) => MediaItemConverter.downMapToMediaItem(song as Map),
      ),
    );
    updateNplay();
  }

  void setValues(List response) {
    globalQueue.addAll(
      response.map(
        (song) => MediaItemConverter.mapToMediaItem(
          song as Map,
          autoplay: widget.recommend,
        ),
      ),
    );
  }

  Future<void> updateNplay() async {
    await audioHandler.setShuffleMode(AudioServiceShuffleMode.none);
    await audioHandler.updateQueue(globalQueue);
    await audioHandler.skipToQueueItem(globalIndex);
    await audioHandler.play();
    if (enforceRepeat) {
      switch (repeatMode) {
        case 'None':
          audioHandler.setRepeatMode(AudioServiceRepeatMode.none);
          break;
        case 'All':
          audioHandler.setRepeatMode(AudioServiceRepeatMode.all);
          break;
        case 'One':
          audioHandler.setRepeatMode(AudioServiceRepeatMode.one);
          break;
        default:
          break;
      }
    } else {
      audioHandler.setRepeatMode(AudioServiceRepeatMode.none);
      Hive.box('settings').put('repeatMode', 'None');
    }
  }

  void updateBackgroundColors(List<Color?> value) {
    gradientColor.value = value;
    return;
  }

  String format(String msg) {
    return '${msg[0].toUpperCase()}${msg.substring(1)}: '.replaceAll('_', ' ');
  }

  @override
  Widget build(BuildContext context) {
    if (!GetIt.I.isRegistered<AudioPlayerHandler>()) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }
    BuildContext? scaffoldContext;

    return ValueListenableBuilder<PlayerDisplayState>(
      valueListenable: playerState,
      builder: (context, state, _) {
        return Dismissible(
          direction: state == PlayerDisplayState.upNextOpen 
              ? DismissDirection.none 
              : DismissDirection.down,
          background: const ColoredBox(color: Colors.transparent),
          key: const Key('playScreen'),
          onDismissed: (direction) {
            Navigator.pop(context);
          },
          child: StreamBuilder<MediaItem?>(
        stream: audioHandler.mediaItem,
        builder: (context, snapshot) {
          final MediaItem? mediaItem = snapshot.data;
          if (mediaItem == null) return const SizedBox();
          if (mediaItem.artUri.toString().startsWith('file')) {
            getColors(
              imageProvider: (!kIsWeb
                  ? FileImage(File(mediaItem.artUri!.toFilePath()) as dynamic)
                  : CachedNetworkImageProvider(
                      WebHelper.getProxiedUri(mediaItem.artUri!).toString(),
                    )) as ImageProvider,
            ).then((value) => updateBackgroundColors(value));
          } else {
            String artUrl = mediaItem.artUri.toString();
            if (kIsWeb) {
              artUrl = WebHelper.getProxiedUri(Uri.parse(artUrl)).toString();
            }
            getColors(
              imageProvider: CachedNetworkImageProvider(
                artUrl,
              ),
            ).then((value) => updateBackgroundColors(value));
          }
          return ValueListenableBuilder(
            valueListenable: gradientColor,
            child: SafeArea(
              top: false,
              child: Scaffold(
                resizeToAvoidBottomInset: false,
                backgroundColor: Colors.transparent,
                // AppBar moved inside body Stack to facilitate correct layering with Up Next
                body: ValueListenableBuilder<PlayerDisplayState>(
                  valueListenable: playerState,
                  builder: (context, state, _) {
                    return NotificationListener<ScrollNotification>(
                      onNotification: (notification) {
                        // Prevent the parent Dismissible from catching down-drags 
                        // when the Up Next sheet is open or active.
                        if (playerState.value != PlayerDisplayState.idle) {
                          if (notification is OverscrollNotification || notification is ScrollUpdateNotification) {
                             return true; // Consume notification
                          }
                        }
                        return false;
                      },
                      child: Stack(
                        children: [
                          // 1. CONTENT LAYER
                          Padding(
                            padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + kToolbarHeight), 
                            child: NameNControls(
                          mediaItem: mediaItem,
                          offline: offline,
                          width: MediaQuery.of(context).size.width,
                          panelController: _panelController,
                          audioHandler: audioHandler,
                          activePanel: activePanel,
                          onTogglePanel: (panel) {
                            if (panel == 'queue') {
                               if (playerState.value == PlayerDisplayState.upNextOpen) {
                                  playerState.closeUpNext();
                               } else {
                                  playerState.openUpNext();
                                  // _togglePanel('queue'); // Avoid recursion if logic moves
                               }
                            } else {
                               _togglePanel(panel);
                            }
                          },
                          artwork: ArtWorkWidget(
                            cardKey: cardKey,
                            mediaItem: mediaItem,
                            width: MediaQuery.of(context).size.width * 0.85, 
                            audioHandler: audioHandler,
                            offline: offline,
                            getLyricsOnline: getLyricsOnline,
                          ),
                        ),
                      ),
                      // 2. HEADER LAYER (AppBar Buttons)
                          // Animates with the sheet - fades out as sheet covers it?
                          // Or stays fixed? Apple Music header stays fixed but is UNDER the sheet.
                          Positioned(
                            top: 0,
                            left: 0,
                            right: 0,
                            child: SafeArea(
                              child: SizedBox(
                                height: kToolbarHeight,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.expand_more_rounded),
                                      tooltip: AppLocalizations.of(context)!.back,
                                      onPressed: () => Navigator.pop(context),
                                    ),
                                    Row(
                                      children: [
                                        if (!offline)
                                          IconButton(
                                            icon: const Icon(Icons.share_rounded),
                                            tooltip: AppLocalizations.of(context)!.share,
                                            onPressed: () {
                                              Share.share(
                                                mediaItem.extras!['perma_url'].toString(),
                                              );
                                            },
                                          ),
                                        PopupMenuButton<int>(
                                          icon: const Icon(Icons.more_vert_rounded),
                                          shape: const RoundedRectangleBorder(
                                            borderRadius: BorderRadius.all(Radius.circular(15.0)),
                                          ),
                                          onSelected: (int value) {
                                            if (value == 10) {
                                              final Map details = MediaItemConverter.mediaItemToMap(mediaItem);
                                              // Details dialog logic... omitted for brevity or re-implemented?
                                              // Usually this app has a PopupDialog().showPopup(...)
                                            }
                                            if (value == 5) {
                                              Navigator.push(
                                                context,
                                                PageRouteBuilder(
                                                  opaque: false,
                                                  pageBuilder: (_, __, ___) => SongsListPage(
                                                    listItem: {
                                                      'type': 'album',
                                                      'id': mediaItem.extras?['album_id'],
                                                      'title': mediaItem.album,
                                                      'image': mediaItem.artUri,
                                                    },
                                                  ),
                                                ),
                                              );
                                            }
                                            if (value == 4) {
                                              showDialog(context: context, builder: (context) => const Equalizer());
                                            }
                                            if (value == 1) {
                                              showDialog(
                                                context: context,
                                                builder: (context) => SimpleDialog(
                                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15.0)),
                                                  title: Text(AppLocalizations.of(context)!.sleepTimer, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                                                  children: [
                                                    ListTile(
                                                      title: Text(AppLocalizations.of(context)!.sleepDur, style: const TextStyle(color: Colors.white)),
                                                      onTap: () {
                                                        Navigator.pop(context);
                                                        setTimer(context, scaffoldContext);
                                                      },
                                                    ),
                                                    ListTile(
                                                      title: Text(AppLocalizations.of(context)!.sleepAfter, style: const TextStyle(color: Colors.white)),
                                                      onTap: () {
                                                        Navigator.pop(context);
                                                        setCounter();
                                                      },
                                                    ),
                                                  ],
                                                ),
                                              );
                                            }
                                            if (value == 0) {
                                              AddToPlaylist().addToPlaylist(context, mediaItem);
                                            }
                                          },
                                          itemBuilder: (context) => [
                                            PopupMenuItem(
                                              value: 0,
                                              child: Row(
                                                children: [
                                                  Icon(Icons.playlist_add_rounded, color: Theme.of(context).iconTheme.color),
                                                  const SizedBox(width: 10.0),
                                                  Text(AppLocalizations.of(context)!.addToPlaylist, style: const TextStyle(color: Colors.white)),
                                                ],
                                              ),
                                            ),
                                            if (mediaItem.extras?['album_id'] != null)
                                              PopupMenuItem(
                                                value: 5,
                                                child: Row(
                                                  children: [
                                                    Icon(Icons.album_rounded, color: Theme.of(context).iconTheme.color),
                                                    const SizedBox(width: 10.0),
                                                    Text(AppLocalizations.of(context)!.viewAlbum, style: const TextStyle(color: Colors.white)),
                                                  ],
                                                ),
                                              ),
                                            PopupMenuItem(
                                              value: 4,
                                              child: Row(
                                                children: [
                                                  Icon(Icons.equalizer_rounded, color: Theme.of(context).iconTheme.color),
                                                  const SizedBox(width: 10.0),
                                                  Text(AppLocalizations.of(context)!.equalizer, style: const TextStyle(color: Colors.white)),
                                                ],
                                              ),
                                            ),
                                            PopupMenuItem(
                                              value: 1,
                                              child: Row(
                                                children: [
                                                  Icon(Icons.timer_outlined, color: Theme.of(context).iconTheme.color),
                                                  const SizedBox(width: 10.0),
                                                  Text(AppLocalizations.of(context)!.sleepTimer, style: const TextStyle(color: Colors.white)),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),

                          // 3. UP NEXT & MINI PLAYER LAYER

                        // UP EXPLORATION (Up Next Sheet)
                        // Only mount/visible if state is relevant or animating
                        AnimatedBuilder(
                          animation: _upNextController,
                          builder: (context, _) {
                            final double sheetHeight = MediaQuery.of(context).size.height;
                            // Account for MiniPlayer height so it's not hidden behind the top bar
                            const double openedOffset = 70.0;
                            final double currentOffset = _dragOffset + openedOffset + (_upNextController.value * (sheetHeight - openedOffset));
                            
                            // If securely closed, don't render touch targets
                            if (_upNextController.value == 1.0 && _dragOffset == 0.0) {
                              return const SizedBox.shrink();
                            }
                            
                            return Stack(
                              children: [
                                // Dimming overlay (opacity 0 -> 0.6)
                                IgnorePointer(
                                  ignoring: true, // Allow touches to pass through to player if needed? No, usually blocks.
                                  child: Opacity(
                                    opacity: (1.0 - _upNextController.value).clamp(0.0, 0.6),
                                    child: Container(color: Colors.black),
                                  ),
                                ),
                                
                                // Up Next Sheet
                                Positioned(
                                  left: 0, 
                                  right: 0,
                                  bottom: 0, // It's full height, so we position at bottom
                                  height: sheetHeight,
                                  child: Transform.translate(
                                    offset: Offset(0, currentOffset),
                                    child: UpNextSheet(
                                      audioHandler: audioHandler,
                                      onDragStart: (details) {
                                        // Stop any ongoing animation
                                        _upNextController.stop();
                                      },
                                      onDragUpdate: (details) {
                                        setState(() {
                                           // Add delta to drag offset
                                           _dragOffset += details.delta.dy;
                                           // Clamp: prevent pulling up past 0 (top)
                                           if (_dragOffset < 0) _dragOffset = 0;
                                        });
                                      },
                                      onDragEnd: (details) {
                                        final double velocity = details.primaryVelocity ?? 0;
                                        final double totalDisplacement = _dragOffset;
                                        final double threshold = sheetHeight * 0.25;
                                        
                                        if (totalDisplacement > threshold || velocity > 700) {
                                           // Dismiss
                                           // Animate remainder using controller
                                           // Current value is 0 (controller stopped at 0) + dragOffset
                                           // We want to go to 1.0 (sheetHeight)
                                           
                                           // Map dragOffset to controller value
                                           double startValue = _dragOffset / (sheetHeight - openedOffset);
                                           _upNextController.value = startValue.clamp(0.0, 1.0);
                                           _dragOffset = 0.0; // Handover to controller
                                           
                                           _upNextController.animateTo(1.0, curve: Curves.easeOut).then((_) {
                                              playerState.closeUpNext();
                                           });
                                        } else {
                                           // Snap back to open
                                           double startValue = _dragOffset / (sheetHeight - openedOffset);
                                            _upNextController.value = startValue.clamp(0.0, 1.0);
                                            _dragOffset = 0.0;
                                            
                                            _upNextController.animateTo(0.0, curve: Curves.easeOut);
                                        }
                                      },
                                    ),
                                  ),
                                ),
                                
                                // Mini Player (Moves with sheet)
                                // Position: Bottom of visible sheet area? 
                                // Actually, it should be at the "top" of the sheet if the sheet was small.
                                // But since sheet is full screen, the mini player effectively slides *down* into view?
                                // Wait, usually Mini Player is *hidden* when full player is open
                                // And *appears* when we go to Up Next??
                                // Re-reading prompt: "State 2: Up Next Open -> Mini Player VISIBLE (docked above sheet)"
                                // If sheet is Full Screen, "above sheet" means offscreen.
                                // Suggestion: Mini Player sits at the *bottom* of the screen normally? 
                                // No, in "Full Player", mini player is hidden.
                                // In "Up Next", mini player appears.
                                // User says: "Mini-player position = sheetOffset - miniPlayerHeight"
                                // Let's interpret: Miniplayer rides firmly on top of the sheet's top edge.
                                // If Sheet Top is at `currentOffset` (since sheet is full height, top is at 0 + currentOffset).
                                // Then Miniplayer Bottom should be at `screenHeight - currentOffset`.
                                // Or Top should be `currentOffset - miniPlayerHeight`.
                                Positioned(
                                  left: 0,
                                  right: 0,
                                  // Dock just above the sheet's current top edge
                                  // Sheet Top = currentOffset
                                  top: currentOffset - 70, // 70 aprox height of miniplayer
                                  height: 70, 
                                    child: Opacity(
                                       opacity: 1.0, 
                                       child: MiniPlayer(), 
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    );
                  },
                ),
                // Bottom Action Tabs
                bottomNavigationBar: ValueListenableBuilder<String>(
                  valueListenable: activePanel,
                  builder: (context, panel, _) {
                    return Visibility(
                      visible: panel == 'none',
                      child: NowPlayingBottomTabs(
                        activePanel: activePanel,
                        onTogglePanel: (panel) => _togglePanel(panel),
                      ),
                    );
                  },
                ),
                // }
              ),
            ),
            builder:
                (BuildContext context, List<Color?>? value, Widget? child) {
              return AnimatedContainer(
                duration: const Duration(milliseconds: 600),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: gradientType == 'simple'
                        ? Alignment.topLeft
                        : Alignment.topCenter,
                    end: gradientType == 'simple'
                        ? Alignment.bottomRight
                        : (gradientType == 'halfLight' ||
                                gradientType == 'halfDark')
                            ? Alignment.center
                            : Alignment.bottomCenter,
                    colors: gradientType == 'simple'
                        ? Theme.of(context).brightness == Brightness.dark
                            ? currentTheme.getBackGradient()
                            : [
                                const Color(0xfff5f9ff),
                                Colors.white,
                              ]
                        : Theme.of(context).brightness == Brightness.dark
                            ? [
                                if (gradientType == 'halfDark' ||
                                    gradientType == 'fullDark')
                                  value?[1] ?? Colors.grey[900]!
                                else
                                  value?[0] ?? Colors.grey[900]!,
                                if (gradientType == 'fullMix')
                                  value?[1] ?? Colors.black
                                else
                                  Colors.black
                              ]
                            : [
                                value?[0] ?? const Color(0xfff5f9ff),
                                Colors.white,
                              ],
                  ),
                ),
                child: child,
              );
            },
          );
        },
      ),
    );
  },
);
}

  Future<dynamic> setTimer(
    BuildContext context,
    BuildContext? scaffoldContext,
  ) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          decoration: BoxDecoration(
            color: Colors.grey[900],
            borderRadius: const BorderRadius.vertical(top: Radius.circular(25.0)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 25),
              Text(
                AppLocalizations.of(context)!.sleepTimer,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [15, 30, 45, 60].map((mins) {
                  return ChoiceChip(
                    label: Text("$mins Min"),
                    selected: false,
                    onSelected: (val) {
                      sleepTimer(mins);
                      Navigator.pop(context);
                      ShowSnackBar().showSnackBar(
                        context,
                        '${AppLocalizations.of(context)!.sleepTimerSetFor} $mins ${AppLocalizations.of(context)!.minutes}',
                      );
                    },
                    backgroundColor: Colors.white.withOpacity(0.05),
                    labelStyle: const TextStyle(color: Colors.white),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
              const Text(
                "CUSTOM DURATION",
                style: TextStyle(
                  color: Colors.white54,
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.0,
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 150,
                child: CupertinoTheme(
                  data: CupertinoThemeData(
                    brightness: Brightness.dark,
                    primaryColor: Theme.of(context).colorScheme.secondary,
                    textTheme: CupertinoTextThemeData(
                      dateTimePickerTextStyle: TextStyle(
                        fontSize: 18,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  child: CupertinoTimerPicker(
                    mode: CupertinoTimerPickerMode.hm,
                    onTimerDurationChanged: (value) {
                      _time = value;
                    },
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () {
                        sleepTimer(0);
                        Navigator.pop(context);
                      },
                      child: Text(
                        AppLocalizations.of(context)!.cancel.toUpperCase(),
                        style: const TextStyle(color: Colors.white54),
                      ),
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () {
                        sleepTimer(_time.inMinutes);
                        Navigator.pop(context);
                        ShowSnackBar().showSnackBar(
                          context,
                          '${AppLocalizations.of(context)!.sleepTimerSetFor} ${_time.inMinutes} ${AppLocalizations.of(context)!.minutes}',
                        );
                      },
                      child: Text(
                        AppLocalizations.of(context)!.ok.toUpperCase(),
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
            ],
          ),
        );
      },
    );
  }

  Future<dynamic> setCounter() async {
    await showTextInputDialog(
      context: context,
      title: AppLocalizations.of(context)!.enterSongsCount,
      initialText: '',
      keyboardType: TextInputType.number,
      onSubmitted: (String value) {
        sleepCounter(
          int.parse(value),
        );
        Navigator.pop(context);
        ShowSnackBar().showSnackBar(
          context,
          '${AppLocalizations.of(context)!.sleepTimerSetFor} $value ${AppLocalizations.of(context)!.songs}',
        );
      },
    );
  }

  void _showLyricsBottomSheet() {
    final MediaItem mediaItem = audioHandler.mediaItem.value!;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.7,
        decoration: BoxDecoration(
          color: Colors.grey[900],
          borderRadius: const BorderRadius.vertical(top: Radius.circular(25.0)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              "Lyrics".toUpperCase(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                letterSpacing: 1.5,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 20),
            Expanded(
              child: FutureBuilder<String>(
                future: offline
                    ? Lyrics.getOffLyrics(mediaItem.extras!['url'].toString())
                    : Lyrics.getLyrics(
                        id: mediaItem.id,
                        saavnHas: mediaItem.extras?['has_lyrics'] == 'true',
                        title: mediaItem.title,
                        artist: mediaItem.artist.toString(),
                      ),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final String lyrics = snapshot.data ?? '';
                  if (lyrics.isEmpty) {
                    return Center(
                      child: Text(
                        AppLocalizations.of(context)!.notAvailable,
                        style: const TextStyle(color: Colors.white70),
                      ),
                    );
                  }

                  final List<LyricLine> syncedLyrics = LyricParser.parse(lyrics);
                  if (syncedLyrics.isNotEmpty) {
                    return SyncedLyricsView(
                      lyrics: syncedLyrics,
                      audioHandler: audioHandler,
                    );
                  }

                  return SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 10),
                    child: SelectableText(
                      lyrics,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 18,
                        color: Colors.white,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    ).then((_) {
      if (activePanel.value == 'lyrics') {
        activePanel.value = 'none';
      }
    });
  }

  void _showRelatedBottomSheet() async {
    final MediaItem mediaItem = audioHandler.mediaItem.value!;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.7,
        decoration: BoxDecoration(
          color: Colors.grey[900],
          borderRadius: const BorderRadius.vertical(top: Radius.circular(25.0)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              "Related".toUpperCase(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                letterSpacing: 1.5,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 20),
            Expanded(
              child: FutureBuilder<List>(
                future: SaavnAPI().getReco(mediaItem.id).then((songs) {
                  final List shuffled = List.from(songs);
                  shuffled.shuffle();
                  return shuffled;
                }),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError || snapshot.data == null) {
                    return Center(
                      child: Text(
                        AppLocalizations.of(context)!.notAvailable,
                        style: const TextStyle(color: Colors.white70),
                      ),
                    );
                  }
                  final List relatedSongs = snapshot.data!;
                  if (relatedSongs.isEmpty) {
                    return Center(
                      child: Text(
                        AppLocalizations.of(context)!.notAvailable,
                        style: const TextStyle(color: Colors.white70),
                      ),
                    );
                  }
                  return ListView.builder(
                    physics: const BouncingScrollPhysics(),
                    itemCount: relatedSongs.length,
                    itemBuilder: (context, index) {
                      final Map song = relatedSongs[index] as Map;
                      return ListTile(
                        leading: Card(
                          elevation: 5,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(7.0),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: CachedNetworkImage(
                            width: 50,
                            height: 50,
                            fit: BoxFit.cover,
                            imageUrl: song['image'].toString().replaceAll('http:', 'https:'),
                            errorWidget: (context, _, __) => const Image(
                              image: AssetImage('assets/cover.jpg'),
                            ),
                            placeholder: (context, _) => const Image(
                              image: AssetImage('assets/cover.jpg'),
                            ),
                          ),
                        ),
                        title: Text(
                          song['title'].toString(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white),
                        ),
                        subtitle: Text(
                          song['subtitle'].toString(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white70),
                        ),
                        onTap: () {
                          Navigator.pop(context);
                          final List<MediaItem> mediaItems = relatedSongs
                              .map((e) => MediaItemConverter.mapToMediaItem(e as Map))
                              .toList();
                          audioHandler.updateQueue(mediaItems);
                          audioHandler.skipToQueueItem(index);
                          audioHandler.play();
                        },
                      );
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    ).then((_) {
      if (activePanel.value == 'related') {
        activePanel.value = 'none';
      }
    });
  }
}

class MediaState {
  final MediaItem? mediaItem;
  final Duration position;

  MediaState(this.mediaItem, this.position);
}

class PositionData {
  final Duration position;
  final Duration bufferedPosition;
  final Duration duration;

  PositionData(this.position, this.bufferedPosition, this.duration);
}



class ControlButtons extends StatelessWidget {
  final AudioPlayerHandler audioHandler;
  final bool shuffle;
  final bool miniplayer;
  final List buttons;
  final Color? dominantColor;

  const ControlButtons(
    this.audioHandler, {
    this.shuffle = false,
    this.miniplayer = false,
    this.buttons = const ['Previous', 'Play/Pause', 'Next'],
    this.dominantColor,
  });

  @override
  Widget build(BuildContext context) {
    final MediaItem mediaItem = audioHandler.mediaItem.value!;
    final bool online = mediaItem.extras!['url'].toString().startsWith('http');
    return Row(
      mainAxisAlignment: miniplayer ? MainAxisAlignment.end : MainAxisAlignment.spaceAround,
      mainAxisSize: MainAxisSize.min,
      children: buttons.map((e) {
        switch (e) {
          case 'Like':
            return !online
                ? const SizedBox()
                : Padding(
                    padding: EdgeInsets.symmetric(horizontal: miniplayer ? 6.0 : 0.0),
                    child: LikeButton(
                      mediaItem: mediaItem,
                      size: 22.0,
                    ),
                  );
          case 'Previous':
            return StreamBuilder<QueueState>(
              stream: audioHandler.queueState,
              builder: (context, snapshot) {
                final queueState = snapshot.data;
                return Padding(
                  padding: EdgeInsets.symmetric(horizontal: miniplayer ? 6.0 : 5.0),
                  child: IconButton(
                    icon: const Icon(Icons.skip_previous_rounded),
                    iconSize: miniplayer ? 24.0 : 28.0,
                    tooltip: AppLocalizations.of(context)!.skipPrevious,
                    color: dominantColor ?? Theme.of(context).iconTheme.color,
                    onPressed: queueState?.hasPrevious ?? true
                        ? audioHandler.skipToPrevious
                        : null,
                  ),
                );
              },
            );
          case 'Play/Pause':
            return Padding(
              padding: EdgeInsets.symmetric(horizontal: miniplayer ? 6.0 : 5.0),
              child: SizedBox(
                height: miniplayer ? 40.0 : 64.0,
                width: miniplayer ? 40.0 : 64.0,
                child: StreamBuilder<PlaybackState>(
                  stream: audioHandler.playbackState,
                  builder: (context, snapshot) {
                    final playbackState = snapshot.data;
                    final processingState = playbackState?.processingState;
                    final playing = playbackState?.playing ?? true;
                    return Stack(
                      children: [
                        if (processingState == AudioProcessingState.loading ||
                            processingState == AudioProcessingState.buffering)
                          Center(
                            child: SizedBox(
                              height: miniplayer ? 32.0 : 64.0,
                              width: miniplayer ? 32.0 : 64.0,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  miniplayer ? (Theme.of(context).iconTheme.color ?? Colors.white) : Colors.black,
                                ),
                              ),
                            ),
                          ),
                        if (miniplayer)
                          Center(
                            child: playing
                                ? IconButton(
                                    iconSize: 24,
                                    tooltip: AppLocalizations.of(context)!.pause,
                                    onPressed: audioHandler.pause,
                                    icon: const Icon(
                                      Icons.pause_rounded,
                                    ),
                                    color: Theme.of(context).iconTheme.color,
                                  )
                                : IconButton(
                                    iconSize: 24,
                                    tooltip: AppLocalizations.of(context)!.play,
                                    onPressed: audioHandler.play,
                                    icon: const Icon(
                                      Icons.play_arrow_rounded,
                                    ),
                                    color: Theme.of(context).iconTheme.color,
                                  ),
                          )
                        else
                          Center(
                            child: SizedBox(
                              height: 64,
                              width: 64,
                              child: Center(
                                child: playing
                                    ? FloatingActionButton(
                                        elevation: 6,
                                        highlightElevation: 10,
                                        shape: const CircleBorder(),
                                        backgroundColor: Colors.white,
                                        foregroundColor: Colors.black,
                                        onPressed: audioHandler.pause,
                                        child: const Icon(
                                          Icons.pause_rounded,
                                          size: 36,
                                        ),
                                      )
                                    : FloatingActionButton(
                                        elevation: 6,
                                        highlightElevation: 10,
                                        shape: const CircleBorder(),
                                        backgroundColor: Colors.white,
                                        foregroundColor: Colors.black,
                                        onPressed: audioHandler.play,
                                        child: const Icon(
                                          Icons.play_arrow_rounded,
                                          size: 36,
                                        ),
                                      ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            );
          case 'Next':
            return StreamBuilder<QueueState>(
              stream: audioHandler.queueState,
              builder: (context, snapshot) {
                final queueState = snapshot.data;
                return Padding(
                    padding: EdgeInsets.symmetric(horizontal: miniplayer ? 6.0 : 0.0),
                    child: IconButton(
                    icon: const Icon(Icons.skip_next_rounded),
                    iconSize: miniplayer ? 24.0 : 28.0,
                    tooltip: AppLocalizations.of(context)!.skipNext,
                    color: dominantColor ?? Theme.of(context).iconTheme.color,
                    onPressed: queueState?.hasNext ?? true
                        ? audioHandler.skipToNext
                        : null,
                  ),
                );
              },
            );
          case 'Download':
            return const SizedBox();
          default:
            return const SizedBox();
        }
      }).toList(),
    );
  }
}



class NowPlayingStream extends StatelessWidget {
  final AudioPlayerHandler audioHandler;
  final ScrollController? scrollController;
  final bool head;
  final double headHeight;
  final bool isReadOnly;

  const NowPlayingStream({
    required this.audioHandler,
    this.scrollController,
    this.head = false,
    this.headHeight = 50,
    this.isReadOnly = false,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QueueState>(
      stream: audioHandler.queueState,
      builder: (context, snapshot) {
        final queueState = snapshot.data ?? QueueState.empty;
        final queue = queueState.queue;
        final int offset = isReadOnly ? (queueState.queueIndex ?? 0) : 0;
        final displayQueue = isReadOnly ? queue.sublist(offset) : queue;

        return Material(
          color: Colors.transparent,
          child: ReorderableListView.builder(
            header: SizedBox(
              height: head ? headHeight : 0,
            ),
            buildDefaultDragHandles: false,
            onReorder: (int oldIndex, int newIndex) {
              if (oldIndex < newIndex) {
                newIndex--;
              }
              audioHandler.moveQueueItem(oldIndex + offset, newIndex + offset);
            },
            scrollController: scrollController,
            physics: scrollController != null
                ? const ClampingScrollPhysics()
                : const BouncingScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 10),
            shrinkWrap: scrollController == null,
            itemCount: displayQueue.length,
            itemBuilder: (context, index) {
              final int actualIndex = index + offset;
              final MediaItem item = displayQueue[index];
              // Use a unique key that combines ID and absolute position
              final String uniqueKey = '${item.id}_$actualIndex';
              
              final Widget tile = _buildListTile(
                context,
                item,
                actualIndex == queueState.queueIndex,
                isReadOnly,
                index: index,
                actualIndex: actualIndex,
              );

              return Dismissible(
                key: ValueKey(uniqueKey),
                direction: actualIndex == queueState.queueIndex
                    ? DismissDirection.none
                    : DismissDirection.horizontal,
                onDismissed: (dir) {
                  audioHandler.removeQueueItemAt(actualIndex);
                },
                child: tile,
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildListTile(BuildContext context, MediaItem item, bool isSelected, bool isUpNext, {int? index, int? actualIndex}) {
    return ListTileTheme(
      selectedColor: Theme.of(context).colorScheme.secondary,
      child: ListTile(
        key: ValueKey('${item.id}_$actualIndex'),
        contentPadding: const EdgeInsets.only(left: 16.0, right: 10.0),
        selected: isSelected,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isSelected)
              const Icon(Icons.bar_chart_rounded, color: Colors.white)
            else if (item.extras!['url'].toString().startsWith('http'))
              LikeButton(mediaItem: item),
            if (index != null)
              ReorderableDragStartListener(
                index: index,
                child: MouseRegion(
                  cursor: SystemMouseCursors.grab,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 15),
                    child: const Icon(
                      Icons.drag_handle_rounded,
                      color: Colors.white54,
                    ),
                  ),
                ),
              ),
          ],
        ),
        leading: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (item.extras?['addedByAutoplay'] as bool? ?? false)
              Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      RotatedBox(
                        quarterTurns: 3,
                        child: Text(
                          AppLocalizations.of(context)!.addedBy,
                          textAlign: TextAlign.start,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 5.0,
                          ),
                        ),
                      ),
                      RotatedBox(
                        quarterTurns: 3,
                        child: Text(
                          AppLocalizations.of(context)!.autoplay,
                          textAlign: TextAlign.start,
                          style: TextStyle(
                            fontSize: 8.0,
                            color: Theme.of(context).colorScheme.secondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5.0),
                ],
              ),
            Card(
              elevation: 5,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(7.0),
              ),
              clipBehavior: Clip.antiAlias,
              child: (item.artUri == null)
                  ? const SizedBox.square(
                      dimension: 50,
                      child: Image(image: AssetImage('assets/cover.jpg')),
                    )
                  : SizedBox.square(
                      dimension: 50,
                      child: item.artUri.toString().startsWith('file:')
                          ? Image(
                              fit: BoxFit.cover,
                              image: !kIsWeb
                                  ? FileImage(File(item.artUri!.toFilePath()) as dynamic)
                                  : const AssetImage('assets/cover.jpg') as ImageProvider,
                            )
                          : CachedNetworkImage(
                              fit: BoxFit.cover,
                              errorWidget: (context, _, __) => const Image(
                                fit: BoxFit.cover,
                                image: AssetImage('assets/cover.jpg'),
                              ),
                              placeholder: (context, _) => const Image(
                                fit: BoxFit.cover,
                                image: AssetImage('assets/cover.jpg'),
                              ),
                              imageUrl: kIsWeb
                                  ? WebHelper.getProxiedUri(item.artUri!).toString()
                                  : item.artUri.toString(),
                            ),
                    ),
            ),
          ],
        ),
        title: Text(
          item.title,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: Colors.white,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
        subtitle: Text(
          item.artist!,
          style: const TextStyle(color: Colors.white70),
          overflow: TextOverflow.ellipsis,
        ),
        onTap: isUpNext
            ? null // View-only in UP NEXT
            : () {
                if (actualIndex != null) audioHandler.skipToQueueItem(actualIndex);
              },
      ),
    );
  }
}

class ArtWorkWidget extends StatefulWidget {
  final GlobalKey<FlipCardState> cardKey;
  final MediaItem mediaItem;
  final bool offline;
  final bool getLyricsOnline;
  final double width;
  final AudioPlayerHandler audioHandler;

  const ArtWorkWidget({
    required this.cardKey,
    required this.mediaItem,
    required this.width,
    this.offline = false,
    required this.getLyricsOnline,
    required this.audioHandler,
  });

  @override
  _ArtWorkWidgetState createState() => _ArtWorkWidgetState();
}

class _ArtWorkWidgetState extends State<ArtWorkWidget> {
  final ValueNotifier<bool> dragging = ValueNotifier<bool>(false);
  final ValueNotifier<bool> done = ValueNotifier<bool>(false);
  Map lyrics = {'id': '', 'lyrics': ''};

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.width,
      width: widget.width,
      child: Hero(
        tag: 'currentArtwork',
        child: FlipCard(
          key: widget.cardKey,
          flipOnTouch: false,
          onFlipDone: (value) {
            if (lyrics['id'] != widget.mediaItem.id ||
                (!value && lyrics['lyrics'] == '' && !done.value)) {
              done.value = false;
              if (widget.offline) {
                Lyrics.getOffLyrics(
                  widget.mediaItem.extras!['url'].toString(),
                ).then((value) {
                  if (value == '' && widget.getLyricsOnline) {
                    Lyrics.getLyrics(
                      id: widget.mediaItem.id,
                      saavnHas:
                          widget.mediaItem.extras?['has_lyrics'] == 'true',
                      title: widget.mediaItem.title,
                      artist: widget.mediaItem.artist.toString(),
                    ).then((value) {
                      lyrics['lyrics'] = value;
                      lyrics['id'] = widget.mediaItem.id;
                      done.value = true;
                    });
                  } else {
                    lyrics['lyrics'] = value;
                    lyrics['id'] = widget.mediaItem.id;
                    done.value = true;
                  }
                });
              } else {
                Lyrics.getLyrics(
                  id: widget.mediaItem.id,
                  saavnHas: widget.mediaItem.extras?['has_lyrics'] == 'true',
                  title: widget.mediaItem.title,
                  artist: widget.mediaItem.artist.toString(),
                ).then((value) {
                  lyrics['lyrics'] = value;
                  lyrics['id'] = widget.mediaItem.id;
                  done.value = true;
                });
              }
            }
          },
          back: GestureDetector(
            onTap: () => widget.cardKey.currentState!.toggleCard(),
            onDoubleTap: () => widget.cardKey.currentState!.toggleCard(),
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withOpacity(0.95),
                    Colors.deepPurple[900]!.withOpacity(0.95),
                  ],
                ),
              ),
              child: Stack(
                children: [
                  ShaderMask(
                    shaderCallback: (rect) {
                      return const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black,
                          Colors.black,
                          Colors.black,
                          Colors.transparent
                        ],
                      ).createShader(
                        Rect.fromLTRB(0, 0, rect.width, rect.height),
                      );
                    },
                    blendMode: BlendMode.dstIn,
                    child: Center(
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.symmetric(
                          vertical: 60,
                          horizontal: 20,
                        ),
                        child: ValueListenableBuilder(
                          valueListenable: done,
                          child: const CircularProgressIndicator(),
                          builder: (
                            BuildContext context,
                            bool value,
                            Widget? child,
                          ) {
                            return value
                                ? lyrics['lyrics'] == ''
                                    ? emptyScreen(
                                        context,
                                        0,
                                        ':( ',
                                        100.0,
                                        AppLocalizations.of(context)!.lyrics,
                                        60.0,
                                        AppLocalizations.of(context)!.notAvailable,
                                        20.0,
                                        useWhite: true,
                                      )
                                    : SelectableText(
                                        lyrics['lyrics'].toString(),
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          fontSize: 18.0,
                                          color: Colors.white, // Bright for dark mode
                                          fontWeight: FontWeight.w500,
                                          shadows: [
                                            Shadow(
                                              blurRadius: 8.0,
                                              color: Colors.black54,
                                              offset: Offset(0, 2),
                                            ),
                                          ],
                                        ),
                                      )
                                : child!;
                          },
                        ),
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.bottomRight,
                    child: Card(
                      elevation: 10.0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10.0),
                      ),
                      color: Colors.deepPurple[800]!.withOpacity(0.7),
                      clipBehavior: Clip.antiAlias,
                      child: IconButton(
                        tooltip: AppLocalizations.of(context)!.copy,
                        onPressed: () {
                          Feedback.forLongPress(context);
                          copyToClipboard(
                            context: context,
                            text: lyrics['lyrics'].toString(),
                          );
                        },
                        icon: Icon(Icons.copy_rounded),
                        color: Colors.white.withOpacity(0.85),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          front: StreamBuilder<QueueState>(
            stream: widget.audioHandler.queueState,
            builder: (context, snapshot) {
              final queueState = snapshot.data ?? QueueState.empty;

              final bool enabled = Hive.box('settings')
                  .get('enableGesture', defaultValue: true) as bool;
              return GestureDetector(
                onTap: !enabled
                    ? null
                    : () {
                        widget.audioHandler.playbackState.value.playing
                            ? widget.audioHandler.pause()
                            : widget.audioHandler.play();
                      },
                onDoubleTap: !enabled
                    ? null
                    : () {
                        Feedback.forLongPress(context);
                        widget.cardKey.currentState!.toggleCard();
                      },
                onHorizontalDragEnd: !enabled
                    ? null
                    : (DragEndDetails details) {
                        if ((details.primaryVelocity ?? 0) > 100) {
                          if (queueState.hasPrevious) {
                            widget.audioHandler.skipToPrevious();
                          }
                        }

                        if ((details.primaryVelocity ?? 0) < -100) {
                          if (queueState.hasNext) {
                            widget.audioHandler.skipToNext();
                          }
                        }
                      },
                onLongPress: !enabled
                    ? null
                    : () {
                        if (!widget.offline) {
                          Feedback.forLongPress(context);
                          AddToPlaylist()
                              .addToPlaylist(context, widget.mediaItem);
                        }
                      },
                onVerticalDragStart: !enabled
                    ? null
                    : (_) {
                        dragging.value = true;
                      },
                onVerticalDragEnd: !enabled
                    ? null
                    : (_) {
                        dragging.value = false;
                      },
                onVerticalDragUpdate: !enabled
                    ? null
                    : (DragUpdateDetails details) {
                        if (details.delta.dy != 0.0) {
                          double volume = widget.audioHandler.volume.value;
                          volume -= details.delta.dy / 150;
                          if (volume < 0) {
                            volume = 0;
                          }
                          if (volume > 1.0) {
                            volume = 1.0;
                          }
                          widget.audioHandler.setVolume(volume);
                        }
                      },
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Card(
                      elevation: 10.0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15.0),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child:
                          widget.mediaItem.artUri.toString().startsWith('file')
                                ? Image(
                                    fit: BoxFit.contain,
                                    width: widget.width * 0.85,
                                    gaplessPlayback: true,
                                    image: !kIsWeb
                                      ? FileImage(File(widget.mediaItem.artUri!.toFilePath()) as dynamic)
                                      : const AssetImage('assets/cover.jpg') as ImageProvider,
                                  )
                              : CachedNetworkImage(
                                  fit: BoxFit.contain,
                                  errorWidget: (BuildContext context, _, __) =>
                                      const Image(
                                    fit: BoxFit.cover,
                                    image: AssetImage('assets/cover.jpg'),
                                  ),
                                  placeholder: (BuildContext context, _) =>
                                      const Image(
                                    fit: BoxFit.cover,
                                    image: AssetImage('assets/cover.jpg'),
                                  ),
                                  imageUrl: kIsWeb 
                                    ? WebHelper.getProxiedUri(Uri.parse(widget.mediaItem.artUri.toString())).toString()
                                    : widget.mediaItem.artUri.toString(),
                                  width: widget.width * 0.85,
                                ),
                    ),
                    ValueListenableBuilder(
                      valueListenable: dragging,
                      child: StreamBuilder<double>(
                        stream: widget.audioHandler.volume,
                        builder: (context, snapshot) {
                          final double volumeValue = snapshot.data ?? 1.0;
                          return Center(
                            child: SizedBox(
                              width: 60.0,
                              height: widget.width * 0.7,
                              child: Card(
                                color: Colors.black87,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10.0),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Expanded(
                                      child: FittedBox(
                                        fit: BoxFit.fitHeight,
                                        child: RotatedBox(
                                          quarterTurns: -1,
                                          child: SliderTheme(
                                            data: SliderTheme.of(context)
                                                .copyWith(
                                              thumbShape:
                                                  HiddenThumbComponentShape(),
                                              activeTrackColor:
                                                  Theme.of(context)
                                                      .colorScheme
                                                      .secondary,
                                              inactiveTrackColor:
                                                  Theme.of(context)
                                                      .colorScheme
                                                      .secondary
                                                      .withOpacity(0.4),
                                              trackShape:
                                                  const RoundedRectSliderTrackShape(),
                                            ),
                                            child: ExcludeSemantics(
                                              child: Slider(
                                                value: widget
                                                    .audioHandler.volume.value,
                                                onChanged: (_) {},
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: 20.0,
                                      ),
                                      child: Icon(
                                        volumeValue == 0
                                            ? Icons.volume_off_rounded
                                            : volumeValue > 0.6
                                                ? Icons.volume_up_rounded
                                                : Icons.volume_down_rounded,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                      builder: (
                        BuildContext context,
                        bool value,
                        Widget? child,
                      ) {
                        return Visibility(
                          visible: value,
                          child: child!,
                        );
                      },
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class NameNControls extends StatelessWidget {
  final MediaItem mediaItem;
  final bool offline;
  final double width;
  final PanelController panelController;
  final AudioPlayerHandler audioHandler;
  final ValueNotifier<String> activePanel;
  final Function(String) onTogglePanel;
  final Widget? artwork;

  const NameNControls({
    required this.width,
    required this.mediaItem,
    required this.audioHandler,
    required this.panelController,
    required this.activePanel,
    required this.onTogglePanel,
    this.offline = false,
    this.artwork,
  });

  Stream<Duration> get _bufferedPositionStream => audioHandler.playbackState
      .map((state) => state.bufferedPosition)
      .distinct();
  Stream<Duration?> get _durationStream =>
      audioHandler.mediaItem.map((item) => item?.duration).distinct();
  Stream<PositionData> get _positionDataStream =>
      Rx.combineLatest3<Duration, Duration, Duration?, PositionData>(
        AudioService.position,
        _bufferedPositionStream,
        _durationStream,
        (position, bufferedPosition, duration) =>
            PositionData(position, bufferedPosition, duration ?? Duration.zero),
      );

  @override
  Widget build(BuildContext context) {
    // Exact sizing constants 
    final double bottomTabsHeight = 60.0; 

    return SingleChildScrollView(
      padding: EdgeInsets.only(bottom: bottomTabsHeight + MediaQuery.of(context).padding.bottom + 20),
      physics: const BouncingScrollPhysics(),
      child: Column(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
          if (artwork != null) ...[
            const SizedBox(height: 12),
            artwork!,
            const SizedBox(height: 24),
          ],

          // Title and Artist
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20.0),
            child: SizedBox(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedText(
                    text: mediaItem.title.trim(),
                    pauseAfterRound: const Duration(seconds: 3),
                    showFadingOnlyWhenScrolling: false,
                    fadingEdgeEndFraction: 0.1,
                    fadingEdgeStartFraction: 0.1,
                    startAfter: const Duration(seconds: 2),
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w900, 
                      letterSpacing: 0.1,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4.0),
                  AnimatedText(
                    text: '${mediaItem.artist ?? "Unknown"}',
                    pauseAfterRound: const Duration(seconds: 3),
                    showFadingOnlyWhenScrolling: false,
                    fadingEdgeEndFraction: 0.1,
                    fadingEdgeStartFraction: 0.1,
                    startAfter: const Duration(seconds: 2),
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w500,
                      color: Colors.white.withOpacity(0.7),
                      letterSpacing: 0.1,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // 3. Action Row (Pills)
          SizedBox(
            height: 38.0, 
            child: ListView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: [
                // Pill 1: Like | Dislike
                Container(
                  height: 38.0, 
                  margin: const EdgeInsets.only(right: 10),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(19.0),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  alignment: Alignment.center,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      LikeButton(
                        mediaItem: mediaItem,
                        size: 24.0,
                      ),
                      const SizedBox(width: 12),
                      Container(
                        width: 1,
                        height: 18,
                        color: Colors.white12,
                      ),
                      const SizedBox(width: 12),
                      Icon(
                        Icons.thumb_down_outlined,
                        color: Colors.white,
                        size: 24.0,
                      ),
                    ],
                  ),
                ),

                // Pill 2: Save
                InkWell(
                  borderRadius: BorderRadius.circular(19.0),
                  onTap: () {
                    AddToPlaylist().addToPlaylist(context, mediaItem);
                  },
                  child: Container(
                    height: 38.0, 
                    margin: const EdgeInsets.only(right: 10),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(19.0),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    alignment: Alignment.center,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.playlist_add_rounded,
                          color: Colors.white,
                          size: 22.0,
                        ),
                        const SizedBox(width: 6),
                        const Text(
                          "Save",
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Pill 3: Share
                if (!offline)
                  InkWell(
                    borderRadius: BorderRadius.circular(19.0),
                    onTap: () {
                      Share.share(
                        mediaItem.extras!['perma_url'].toString(),
                      );
                    },
                    child: Container(
                      height: 38.0, 
                      margin: const EdgeInsets.only(right: 10),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(19.0),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.share_rounded,
                            color: Colors.white,
                            size: 22.0,
                          ),
                          const SizedBox(width: 6),
                          const Text(
                            "Share",
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                const SizedBox(),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // 4. Seekbar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10.0),
            child: SizedBox(
              height: 48.0,
              child: StreamBuilder<PositionData>(
                stream: _positionDataStream,
                builder: (context, snapshot) {
                  final positionData = snapshot.data ??
                      PositionData(
                        Duration.zero,
                        Duration.zero,
                        mediaItem.duration ?? Duration.zero,
                      );
                  return SeekBar(
                    width: width,
                    height: 48.0,
                    duration: positionData.duration,
                    position: positionData.position,
                    bufferedPosition: positionData.bufferedPosition,
                    offline: offline,
                    onChangeEnd: (newPosition) {
                      audioHandler.seek(newPosition);
                    },
                    audioHandler: audioHandler,
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 22), 

          // 5. Playback Controls
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12.0),
            child: SizedBox(
              height: 70.0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  // Shuffle (Left)
                  StreamBuilder<bool>(
                    stream: audioHandler.playbackState
                        .map(
                          (state) =>
                              state.shuffleMode ==
                              AudioServiceShuffleMode.all,
                        )
                        .distinct(),
                    builder: (context, snapshot) {
                      final shuffleModeEnabled = snapshot.data ?? false;
                      return IconButton(
                        iconSize: 30,
                        icon: Icon(
                          Icons.shuffle_rounded,
                          color: shuffleModeEnabled
                              ? Colors.white
                              : Colors.white24,
                        ),
                        onPressed: () async {
                          final enable = !shuffleModeEnabled;
                          await audioHandler.setShuffleMode(
                            enable
                                ? AudioServiceShuffleMode.all
                                : AudioServiceShuffleMode.none,
                          );
                        },
                      );
                    },
                  ),

                  // Center Controls
                  ControlButtons(audioHandler),

                  // Repeat (Right)
                  StreamBuilder<AudioServiceRepeatMode>(
                    stream: audioHandler.playbackState
                        .map((state) => state.repeatMode)
                        .distinct(),
                    builder: (context, snapshot) {
                      final repeatMode =
                          snapshot.data ?? AudioServiceRepeatMode.none;
                      final icons = [
                        const Icon(
                          Icons.repeat_rounded,
                          color: Colors.white24,
                        ),
                        const Icon(
                          Icons.repeat_rounded,
                          color: Colors.white,
                        ),
                        const Icon(
                          Icons.repeat_one_rounded,
                          color: Colors.white,
                        ),
                      ];
                      final modes = [
                        AudioServiceRepeatMode.none,
                        AudioServiceRepeatMode.all,
                        AudioServiceRepeatMode.one,
                      ];
                      final index = modes.indexOf(repeatMode);
                      return IconButton(
                        iconSize: 30,
                        icon: icons[index],
                        onPressed: () async {
                          final nextIndex = (index + 1) % modes.length;
                          await audioHandler.setRepeatMode(
                            modes[nextIndex],
                          );
                        },
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          ],
        ),
      );
  }
}

class NowPlayingBottomTabs extends StatelessWidget {
  final ValueNotifier<String> activePanel;
  final Function(String) onTogglePanel;

  const NowPlayingBottomTabs({
    super.key,
    required this.activePanel,
    required this.onTogglePanel,
  });

  @override
  Widget build(BuildContext context) {
    const double height = 70;
    final double bottomPadding = MediaQuery.of(context).padding.bottom;

    return SafeArea(
      top: false,
      child: SizedBox(
        height: height + (bottomPadding > 0 ? 0 : 10),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
          child: ValueListenableBuilder<String>(
            valueListenable: activePanel,
            builder: (context, panel, _) {
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _btn("UP NEXT", panel == 'queue', () => onTogglePanel('queue')),
                  _btn("LYRICS", panel == 'lyrics', () => onTogglePanel('lyrics')),
                  _btn("RELATED", panel == 'related', () => onTogglePanel('related')),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _btn(String label, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label.toUpperCase(),
            style: TextStyle(
              color: active ? Colors.white : Colors.white.withOpacity(0.5),
              fontSize: 13,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 6),
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            height: 2,
            width: active ? 20 : 0,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(1),
            ),
          ),
        ],
      ),
    );
  }
}
