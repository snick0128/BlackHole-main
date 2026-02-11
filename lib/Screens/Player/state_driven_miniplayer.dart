import 'package:flutter/material.dart';
import 'package:soul/Screens/Player/player_state.dart';
import 'package:soul/CustomWidgets/miniplayer.dart';

/// State-driven mini player that only appears when Up Next is open
/// 
/// Behavior:
/// - Hidden when PlayerDisplayState == idle or fullPlayer
/// - Visible when PlayerDisplayState == upNextOpen
/// - Positioned dynamically above the Up Next sheet
class StateDrivenMiniPlayer extends StatelessWidget {
  final double sheetHeight;
  
  const StateDrivenMiniPlayer({
    super.key,
    required this.sheetHeight,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<PlayerDisplayState>(
      valueListenable: playerState,
      builder: (context, state, _) {
        // Only show mini player when Up Next is open
        if (state != PlayerDisplayState.upNextOpen) {
          return const SizedBox.shrink();
        }
        
        return Positioned(
          left: 0,
          right: 0,
          bottom: sheetHeight, // Dock just above the sheet
          child: const MiniPlayer(),
        );
      },
    );
  }
}
