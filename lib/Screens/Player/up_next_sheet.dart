import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:soul/APIs/api_selector.dart';
import 'package:soul/Helpers/lyric_parser.dart';
import 'package:soul/Helpers/lyrics.dart';
import 'package:soul/Helpers/mediaitem_converter.dart';
import 'package:soul/Screens/Player/player_state.dart';
import 'package:soul/Screens/Player/synced_lyrics.dart';
import 'package:soul/Services/audio_handler_types.dart';
import 'package:soul/Screens/Player/audioplayer.dart';
import 'package:soul/generated/app_localizations.dart';
import 'package:audio_service/audio_service.dart';

/// Apple Music-style Up Next sheet with fixed header and scrollable queue
/// 
/// Structure:
/// - Fixed header (grab handle + tabs) - NEVER scrolls
/// - Scrollable queue list below header
/// - Gesture handoff: queue scroll → sheet dismiss when at top
class UpNextSheet extends StatefulWidget {
  final AudioPlayerHandler audioHandler;
  final Function(DragStartDetails) onDragStart;
  final Function(DragUpdateDetails) onDragUpdate;
  final Function(DragEndDetails) onDragEnd;
  
  const UpNextSheet({
    super.key,
    required this.audioHandler,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
  });

  @override
  State<UpNextSheet> createState() => _UpNextSheetState();
}

class _UpNextSheetState extends State<UpNextSheet> {
  final ScrollController _scrollController = ScrollController();
  bool _isAtTop = true;
  late String _activeTab;
  
  @override
  void initState() {
    super.initState();
    _activeTab = playerState.activeTab;
    _scrollController.addListener(_onScroll);
    playerState.addListener(_onPlayerStateGlobalChanged);
  }
  
  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    playerState.removeListener(_onPlayerStateGlobalChanged);
    _scrollController.dispose();
    super.dispose();
  }

  void _onPlayerStateGlobalChanged() {
    if (mounted && _activeTab != playerState.activeTab) {
      setState(() {
        _activeTab = playerState.activeTab;
      });
    }
  }
  
  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final atTop = _scrollController.position.pixels <= 0;
    if (atTop != _isAtTop) {
      setState(() => _isAtTop = atTop);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Height is controlled by parent via Transform/Positioning
    // We just provide the content with full available height
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey[900],
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(25.0),
        ),
      ),
      child: Column(
        children: [
          // FIXED HEADER (non-scrollable)
          _buildFixedHeader(),
          
          // SCROLLABLE CONTENT
          Expanded(
            child: _buildTabContent(),
          ),
        ],
      ),
    );
  }

  Widget _buildTabContent() {
    switch (_activeTab) {
      case 'LYRICS':
        return _buildLyricsView();
      case 'RELATED':
        return _buildRelatedView();
      case 'UP NEXT':
      default:
        return NowPlayingStream(
          audioHandler: widget.audioHandler,
          scrollController: _scrollController,
          head: false, // No extra header space needed
          isReadOnly: true, // Up Next mode
        );
    }
  }
  
  Widget _buildFixedHeader() {
    return GestureDetector(
      onVerticalDragStart: widget.onDragStart,
      onVerticalDragUpdate: widget.onDragUpdate,
      onVerticalDragEnd: widget.onDragEnd,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.transparent, // Ensure hit test works
        ),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.grey[900],
            border: Border(
              bottom: BorderSide(
                color: Colors.white.withOpacity(0.1),
                width: 1,
              ),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Grab handle
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              
              // Tabs: UP NEXT | LYRICS | RELATED
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  children: [
                    Expanded(child: _buildTab('UP NEXT')),
                    Expanded(child: _buildTab('LYRICS')),
                    Expanded(child: _buildTab('RELATED')),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
  
  Widget _buildTab(String label) {
    final bool isActive = _activeTab == label;
    return InkWell(
      onTap: () {
        setState(() {
          _activeTab = label;
          playerState.activeTab = label;
        });
      },
      child: Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(vertical: 8.0),
        child: Text(
          label,
          style: TextStyle(
            color: isActive ? Colors.white : Colors.white54,
            fontSize: 13,
            fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
            letterSpacing: 0.5,
          ),
        ),
      ),
    );
  }

  Widget _buildLyricsView() {
    final MediaItem? mediaItem = widget.audioHandler.mediaItem.value;
    if (mediaItem == null) return const SizedBox();
    
    final bool offline = mediaItem.extras!['url'].toString().startsWith('http') == false;

    return FutureBuilder<String>(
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
            audioHandler: widget.audioHandler,
          );
        }

        return SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 20),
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
    );
  }

  Widget _buildRelatedView() {
    return StreamBuilder<List<MediaItem>>(
      stream: widget.audioHandler.relatedPool,
      builder: (context, snapshot) {
        final List<MediaItem> relatedSongs = (snapshot.data ?? []).reversed.toList();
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
            final MediaItem item = relatedSongs[index];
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
                  imageUrl: item.artUri.toString(),
                  errorWidget: (context, _, __) => const Image(
                    image: AssetImage('assets/cover.jpg'),
                  ),
                  placeholder: (context, _) => const Image(
                    image: AssetImage('assets/cover.jpg'),
                  ),
                ),
              ),
              title: Text(
                item.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white),
              ),
              subtitle: Text(
                item.artist ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white70),
              ),
              onTap: () {
                // When a related song is tapped, add it to the queue and play
                widget.audioHandler.addQueueItem(item);
                // We'll skip to the last item (the one we just added)
                final int newIndex = widget.audioHandler.queue.value.length;
                widget.audioHandler.skipToQueueItem(newIndex);
                widget.audioHandler.play();
              },
            );
          },
        );
      },
    );
  }
}

