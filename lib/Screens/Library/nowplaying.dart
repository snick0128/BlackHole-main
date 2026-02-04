import 'package:audio_service/audio_service.dart';
import 'package:soul/CustomWidgets/bouncy_sliver_scroll_view.dart';
import 'package:soul/CustomWidgets/empty_screen.dart';
import 'package:soul/CustomWidgets/gradient_containers.dart';
import 'package:soul/CustomWidgets/miniplayer.dart';
import 'package:soul/Screens/Player/audioplayer.dart';
import 'package:flutter/material.dart';
import 'package:soul/generated/app_localizations.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:soul/Helpers/web_helper.dart';
import 'package:get_it/get_it.dart';

class NowPlaying extends StatefulWidget {
  @override
  _NowPlayingState createState() => _NowPlayingState();
}

class _NowPlayingState extends State<NowPlaying> {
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
        return Scaffold(
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
          ),
          body: const Center(
            child: CircularProgressIndicator(),
          ),
        );
      }
    }
    return GradientContainer(
      child: Column(
        children: [
          Expanded(
            child: StreamBuilder<PlaybackState>(
              stream: audioHandler!.playbackState,
              builder: (context, snapshot) {
                final playbackState = snapshot.data;
                final processingState = playbackState?.processingState;
                return Scaffold(
                  backgroundColor: Colors.transparent,
                  appBar: processingState != AudioProcessingState.idle
                      ? null
                      : AppBar(
                          title: Text(AppLocalizations.of(context)!.nowPlaying),
                          centerTitle: true,
                          backgroundColor:
                              Colors.transparent,
                          elevation: 0,
                        ),
                  body: processingState == AudioProcessingState.idle
                      ? emptyScreen(
                          context,
                          3,
                          AppLocalizations.of(context)!.nothingIs,
                          18.0,
                          AppLocalizations.of(context)!.playingCap,
                          60,
                          AppLocalizations.of(context)!.playSomething,
                          23.0,
                        )
                      : StreamBuilder<MediaItem?>(
                          stream: audioHandler!.mediaItem,
                          builder: (context, snapshot) {
                            final mediaItem = snapshot.data;
                            return mediaItem == null
                                ? const SizedBox()
                                : BouncyImageSliverScrollView(
                                    title: AppLocalizations.of(context)!
                                        .nowPlaying,
                                    localImage: mediaItem.artUri!
                                        .toString()
                                        .startsWith('file:'),
                                    imageUrl: mediaItem.artUri!.toString().startsWith('file:')
                                        ? mediaItem.artUri!.toFilePath()
                                        : (kIsWeb
                                            ? WebHelper.getProxiedUri(mediaItem.artUri!)
                                                .toString()
                                            : mediaItem.artUri!.toString()),
                                    sliverList: SliverList(
                                      delegate: SliverChildListDelegate(
                                        [
                                          NowPlayingStream(
                                            audioHandler: audioHandler!,
                                          )
                                        ],
                                      ),
                                    ),
                                  );
                          },
                        ),
                );
              },
            ),
          ),
          const MiniPlayer(),
        ],
      ),
    );
  }
}
// End of file
