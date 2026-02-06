import 'package:flutter/material.dart';
import 'package:audio_service/audio_service.dart';
import 'package:soul/Helpers/lyric_parser.dart';
import 'package:soul/Services/audio_handler_types.dart';

class SyncedLyricsView extends StatefulWidget {
  final List<LyricLine> lyrics;
  final AudioPlayerHandler audioHandler;

  const SyncedLyricsView({
    super.key,
    required this.lyrics,
    required this.audioHandler,
  });

  @override
  State<SyncedLyricsView> createState() => _SyncedLyricsViewState();
}

class _SyncedLyricsViewState extends State<SyncedLyricsView> {
  final ScrollController _scrollController = ScrollController();
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    // No need for a separate timer, we use stream in build
  }

  void _scrollToIndex(int index) {
    if (_currentIndex == index) return;
    setState(() {
      _currentIndex = index;
    });
    
    // Smooth scroll to the current line
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        index * 60.0, // Rough estimate of line height
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Duration>(
      stream: AudioService.position,
      builder: (context, snapshot) {
        final position = snapshot.data ?? Duration.zero;
        
        // Find current line
        int index = widget.lyrics.length - 1;
        for (int i = 0; i < widget.lyrics.length; i++) {
          if (position < widget.lyrics[i].time) {
            index = i - 1;
            break;
          }
        }
        if (index < 0) index = 0;
        
        // Use post-frame callback to avoid scroll-during-build issues
        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToIndex(index));

        return ListView.builder(
          controller: _scrollController,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          itemCount: widget.lyrics.length,
          itemBuilder: (context, i) {
            final isActive = i == index;
            return Container(
              height: 60,
              alignment: Alignment.center,
              child: AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 300),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: isActive ? Colors.white : Colors.white24,
                  fontSize: isActive ? 22 : 18,
                  fontWeight: isActive ? FontWeight.w800 : FontWeight.w500,
                ),
                child: Text(widget.lyrics[i].text),
              ),
            );
          },
        );
      },
    );
  }
}
