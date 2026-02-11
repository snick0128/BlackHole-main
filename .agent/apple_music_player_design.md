# Apple Music-Style Player Architecture

## State Machine Design

### Player States
```
┌─────────────────────────────────────────────────────────────┐
│                     PLAYER STATE MACHINE                     │
└─────────────────────────────────────────────────────────────┘

State 1: FULL_PLAYER
├─ Mini Player: HIDDEN
├─ Full Player: VISIBLE (fullscreen)
├─ Up Next Sheet: CLOSED
└─ Trigger: User taps "UP NEXT" → Transition to UP_NEXT_OPEN

State 2: UP_NEXT_OPEN
├─ Mini Player: VISIBLE (docked above sheet)
├─ Full Player: VISIBLE (background, dimmed)
├─ Up Next Sheet: OPEN (70% height)
└─ Triggers:
    ├─ User drags sheet down → Transition to FULL_PLAYER
    ├─ User taps mini player → Transition to FULL_PLAYER
    └─ User taps backdrop → Transition to FULL_PLAYER

State 3: IDLE (no playback)
├─ Mini Player: HIDDEN
├─ Full Player: NOT MOUNTED
└─ Up Next Sheet: CLOSED
```

## Implementation Strategy

### 1. State Management
```dart
enum PlayerDisplayState {
  idle,           // No playback
  fullPlayer,     // Full screen player, no mini player
  upNextOpen,     // Up Next sheet open, mini player docked above
}

class PlayerStateNotifier extends ValueNotifier<PlayerDisplayState> {
  PlayerStateNotifier() : super(PlayerDisplayState.idle);
  
  void showFullPlayer() => value = PlayerDisplayState.fullPlayer;
  void openUpNext() => value = PlayerDisplayState.upNextOpen;
  void closeUpNext() => value = PlayerDisplayState.fullPlayer;
  void reset() => value = PlayerDisplayState.idle;
}
```

### 2. Widget Layering Architecture
```
Stack (Root)
├─ Full Player (always present when playing)
│  └─ Opacity/Transform based on state
│
├─ Up Next Sheet (SlidingUpPanel)
│  ├─ minHeight: 0
│  ├─ maxHeight: 70% screen
│  ├─ Header: Fixed tabs (UP NEXT / HISTORY)
│  └─ Body: Scrollable queue (ReorderableListView)
│
└─ Mini Player (Positioned)
   ├─ Visibility: state == upNextOpen
   ├─ Position: bottom = sheetHeight (animated)
   └─ Height: 68px
```

### 3. Gesture Handoff Logic

#### Problem: Queue scroll vs Sheet dismiss conflict
When the queue is scrolled to the top and the user continues dragging down, we need to:
1. Detect that the queue is at scroll position 0
2. Prevent further scrolling
3. Transfer the drag gesture to the sheet dismiss action

#### Solution: Custom ScrollPhysics + Panel Integration
```dart
class QueueScrollPhysics extends ClampingScrollPhysics {
  final VoidCallback onOverscrollTop;
  
  const QueueScrollPhysics({required this.onOverscrollTop, super.parent});
  
  @override
  double applyBoundaryConditions(ScrollMetrics position, double value) {
    if (value < position.pixels && position.pixels <= position.minScrollExtent) {
      // At top, trying to scroll up more -> trigger sheet dismiss
      onOverscrollTop();
      return value - position.pixels;
    }
    return super.applyBoundaryConditions(position, value);
  }
}
```

### 4. Animation Strategy

#### Mini Player Appearance
- **Trigger**: State changes to `upNextOpen`
- **Animation**: 
  - Slide up from bottom (300ms, easeOut)
  - Fade in opacity (200ms)
  - Position tracks sheet height in real-time

#### Sheet Dismiss
- **Trigger**: User drags down OR taps backdrop
- **Animation**:
  - Sheet slides down (250ms, easeInOut)
  - Mini player slides down simultaneously
  - Full player backdrop opacity returns to 1.0

#### Full Player Dimming
- **When**: Up Next opens
- **Effect**: Apply 0.6 opacity overlay to full player background
- **Reversible**: Remove overlay when sheet closes

### 5. Key Constraints Addressed

✅ **No playback restart**: All states share the same AudioPlayerHandler instance
✅ **No duplicate widgets**: Single PlayScreen widget, visibility controlled by state
✅ **State-driven mini player**: Controlled by PlayerStateNotifier, not navigation
✅ **Smooth gestures**: Custom physics + SlidingUpPanel integration

## Implementation Files

### Modified Files
1. `lib/Screens/Player/audioplayer.dart`
   - Add PlayerStateNotifier
   - Wrap Full Player in state-aware Stack
   - Integrate SlidingUpPanel for Up Next
   - Add conditional Mini Player rendering

2. `lib/CustomWidgets/miniplayer.dart`
   - Make visibility state-driven
   - Add positioning logic to dock above sheet
   - Remove navigation on tap (instead, close Up Next)

### New Files
1. `lib/Screens/Player/player_state.dart`
   - PlayerDisplayState enum
   - PlayerStateNotifier class
   - Global state accessor

2. `lib/Screens/Player/up_next_sheet.dart`
   - Fixed header with tabs
   - Scrollable queue with custom physics
   - Gesture handoff logic

## User Flow Examples

### Opening Up Next
1. User is viewing Full Player
2. User taps "UP NEXT" button
3. State → `upNextOpen`
4. Sheet slides up from bottom (300ms)
5. Mini player fades in, docked above sheet
6. Full player dims slightly

### Dismissing Up Next
1. User is viewing Up Next sheet
2. User scrolls queue to top
3. User continues dragging down
4. Custom physics detects overscroll
5. Sheet begins dismissing
6. Mini player slides down with sheet
7. State → `fullPlayer`
8. Full player returns to full brightness

### Quick Navigation
1. User taps mini player while Up Next is open
2. State → `fullPlayer`
3. Sheet and mini player dismiss together
4. Full player is immediately interactive

## Performance Considerations

- **Lazy rendering**: Up Next sheet content only builds when open
- **Gesture optimization**: Single GestureDetector for sheet + mini player
- **Animation efficiency**: Use Transform instead of layout changes
- **Memory**: Reuse existing NowPlayingStream widget, don't duplicate
