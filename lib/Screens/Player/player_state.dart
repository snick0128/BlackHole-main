import 'package:flutter/foundation.dart';

/// Represents the current display state of the player UI
enum PlayerDisplayState {
  /// No active playback, player is not visible
  idle,
  
  /// Full screen player visible, no mini player
  fullPlayer,
  
  /// Up Next sheet is open, mini player docked above it
  upNextOpen,
}

/// Global state notifier for player display state
class PlayerStateNotifier extends ValueNotifier<PlayerDisplayState> {
  PlayerStateNotifier() : super(PlayerDisplayState.idle);

  String activeTab = 'UP NEXT';
  
  /// Show the full player (hide mini player, close Up Next)
  void showFullPlayer() {
    if (value != PlayerDisplayState.fullPlayer) {
      value = PlayerDisplayState.fullPlayer;
    }
  }
  
  /// Open the Up Next sheet (show mini player docked above)
  void openUpNext({String? tab}) {
    if (tab != null) {
      activeTab = tab;
    }
    if (value != PlayerDisplayState.upNextOpen) {
      value = PlayerDisplayState.upNextOpen;
    } else {
      // If already open, just notify listeners of the tab change
      notifyListeners();
    }
  }
  
  /// Close the Up Next sheet (return to full player)
  void closeUpNext() {
    if (value == PlayerDisplayState.upNextOpen) {
      value = PlayerDisplayState.fullPlayer;
    }
  }
  
  /// Reset to idle state (no playback)
  void reset() {
    value = PlayerDisplayState.idle;
  }
  
  /// Check if Up Next is currently open
  bool get isUpNextOpen => value == PlayerDisplayState.upNextOpen;
  
  /// Check if mini player should be visible
  bool get shouldShowMiniPlayer => value == PlayerDisplayState.upNextOpen;
  
  /// Check if full player should be dimmed
  bool get shouldDimFullPlayer => value == PlayerDisplayState.upNextOpen;
}

/// Global instance of player state
final PlayerStateNotifier playerState = PlayerStateNotifier();
