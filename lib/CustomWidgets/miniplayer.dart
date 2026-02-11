import 'dart:io' if (dart.library.html) 'package:soul/Helpers/platform_stub.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:soul/Screens/Player/audioplayer.dart';
import 'package:audio_service/audio_service.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:soul/Helpers/extensions.dart';
import 'package:soul/Helpers/web_helper.dart';
import 'package:soul/Screens/Player/player_state.dart';

class MiniPlayer extends StatefulWidget {
  const MiniPlayer({super.key});

  @override
  _MiniPlayerState createState() => _MiniPlayerState();
}

class _MiniPlayerState extends State<MiniPlayer> {
  AudioPlayerHandler? audioHandler;

  @override
  void initState() {
    super.initState();
    if (GetIt.I.isRegistered<AudioPlayerHandler>()) {
      audioHandler = GetIt.I<AudioPlayerHandler>();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (audioHandler == null) {
      if (GetIt.I.isRegistered<AudioPlayerHandler>()) {
        audioHandler = GetIt.I<AudioPlayerHandler>();
      } else {
        return const SizedBox();
      }
    }
    return StreamBuilder<PlaybackState>(
      stream: audioHandler!.playbackState,
      builder: (context, snapshot) {
        final playbackState = snapshot.data;
        final processingState = playbackState?.processingState;
        if (processingState == AudioProcessingState.idle) {
          return const SizedBox();
        }
        return StreamBuilder<MediaItem?>(
          stream: audioHandler!.mediaItem,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.active) {
              return const SizedBox();
            }
            final mediaItem = snapshot.data;
            if (mediaItem == null) return const SizedBox();

            return Stack(
              children: [
                ValueListenableBuilder<PlayerDisplayState>(
                  valueListenable: playerState,
                  builder: (context, state, _) {
                    final bool isAboveUpNext = state == PlayerDisplayState.upNextOpen;
                    return Material(
                      color: isAboveUpNext 
                          ? Colors.black 
                          : Colors.white.withOpacity(0.04), // Match bottom bar
                      child: SafeArea(
                    top: false,
                    child: SizedBox(
                      height: 68,
                      width: MediaQuery.of(context).size.width,
                      child: Dismissible(
                        key: Key(mediaItem.id),
                        confirmDismiss: (DismissDirection direction) {
                          if (direction == DismissDirection.startToEnd) {
                            audioHandler?.skipToPrevious();
                          } else {
                            audioHandler?.skipToNext();
                          }
                          return Future.value(false);
                        },
                        child: InkWell(
                          onTap: () {
                            // Apple Music behavior: tapping mini player closes Up Next
                            // and returns to full player
                            if (playerState.value == PlayerDisplayState.upNextOpen) {
                              playerState.closeUpNext();
                            } else {
                              // Fallback: navigate to full player if not in Up Next state
                              Navigator.of(context).push(
                                PageRouteBuilder(
                                  opaque: false,
                                  pageBuilder: (_, __, ___) => const PlayScreen(
                                    songsList: [],
                                    index: 1,
                                    offline: null,
                                    fromMiniplayer: true,
                                    fromDownloads: false,
                                    recommend: false,
                                  ),
                                ),
                              );
                            }
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Row(
                              children: [
                                Hero(
                                  tag: 'currentArtwork',
                                  child: Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(8),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withOpacity(0.2),
                                          blurRadius: 10,
                                          offset: const Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: (!kIsWeb && mediaItem.artUri
                                            .toString()
                                            .startsWith('file:'))
                                        ? Image.file(
                                            File(mediaItem.artUri!.toFilePath()) as dynamic,
                                            fit: BoxFit.cover,
                                          )
                                        : CachedNetworkImage(
                                            imageUrl: kIsWeb
                                                ? WebHelper.getProxiedUri(
                                                        mediaItem.artUri! )
                                                    .toString()
                                                : mediaItem.artUri.toString(),
                                            fit: BoxFit.cover,
                                            placeholder: (context, url) => const Image(
                                              image: AssetImage('assets/cover.jpg'),
                                              fit: BoxFit.cover,
                                            ),
                                            errorWidget: (context, url, error) =>
                                                const Image(
                                              image: AssetImage('assets/cover.jpg'),
                                              fit: BoxFit.cover,
                                            ),
                                          ),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                // 2. Text Block (Title & Artist)
                                Expanded(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        mediaItem.title.unescape(),
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white, // Headline
                                          letterSpacing: -0.2,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        mediaItem.artist?.unescape() ?? '',
                                        style: TextStyle(
                                          color: Colors.white.withOpacity(0.65), // Body/Subtext
                                          fontSize: 13,
                                          fontWeight: FontWeight.w400,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                // 3. Action Buttons Clustered (❤️ ▶️ ⏭)
                                ControlButtons(
                                  audioHandler!,
                                  miniplayer: true,
                                  buttons: const ['Like', 'Play/Pause', 'Next'],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
                // Dual-Purpose Separator / Progress Bar
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: Container(
                    height: 1.5, // Thin sleek line
                    color: Colors.white.withOpacity(0.08), // Light grey separator
                    child: StreamBuilder<Duration>(
                      stream: AudioService.position,
                      builder: (context, snapshot) {
                        final position = snapshot.data ?? Duration.zero;
                        final duration = mediaItem.duration ?? Duration.zero;
                        final double progress = (duration.inMilliseconds > 0)
                            ? (position.inMilliseconds / duration.inMilliseconds)
                                .clamp(0.0, 1.0)
                            : 0.0;
                        return Row(
                          children: [
                            Expanded(
                              flex: (progress * 1000).toInt(),
                              child: Container(
                                color: Colors.white.withOpacity(0.9), // White progress
                              ),
                            ),
                            Expanded(
                              flex: ((1 - progress) * 1000).toInt(),
                              child: const SizedBox(),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
