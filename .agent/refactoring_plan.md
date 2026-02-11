# PlayScreen Refactoring Plan - Apple Music Style

## Current Structure (lines 685-800)
```
body: Stack(
  children: [
    SlidingUpPanel(  // Up Next sheet
      controller: _panelController,
      panelBuilder: NowPlayingStream(...),
      body: LayoutBuilder(  // Full Player content
        ...
      ),
    ),
    Positioned(  // Bottom tabs
      bottom: 0,
      child: NowPlayingBottomTabs(...),
    ),
  ],
)
```

## Target Structure (Apple Music Style)
```
body: ValueListenableBuilder<PlayerDisplayState>(
  valueListenable: playerState,
  builder: (context, state, _) {
    return Stack(
      children: [
        // Layer 1: Full Player (always present when playing)
        LayoutBuilder(  // Existing full player content
          ...
        ),
        
        // Layer 2: Dimming overlay (only when upNextOpen)
        if (state == PlayerDisplayState.upNextOpen)
          Positioned.fill(
            child: IgnorePointer(
              child: Container(
                color: Colors.black.withOpacity(0.4),
              ),
            ),
          ),
        
        // Layer 3: Up Next Sheet (only when upNextOpen)
        if (state == PlayerDisplayState.upNextOpen)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: UpNextSheet(
              audioHandler: audioHandler,
              onDismiss: () {
                playerState.closeUpNext();
                activePanel.value = 'none';
              },
            ),
          ),
        
        // Layer 4: State-driven Mini Player (docked above sheet when upNextOpen)
        if (state == PlayerDisplayState.upNextOpen)
          StateDrivenMiniPlayer(
            sheetHeight: MediaQuery.of(context).size.height * 0.7,
          ),
        
        // Layer 5: Bottom tabs (only when no panel is open)
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          child: ValueListenableBuilder<String>(
            valueListenable: activePanel,
            builder: (context, panel, _) {
              return Visibility(
                visible: panel == 'none',
                child: NowPlayingBottomTabs(...),
              );
            },
          ),
        ),
      ],
    );
  },
)
```

## Key Changes

### 1. Remove SlidingUpPanel
- **Why**: We need full control over layering and state-driven visibility
- **Replace with**: Positioned UpNextSheet that appears/disappears based on state

### 2. Wrap body in ValueListenableBuilder<PlayerDisplayState>
- **Why**: Entire layout must react to state changes
- **Benefit**: Single source of truth for UI state

### 3. Add Dimming Overlay
- **When**: state == PlayerDisplayState.upNextOpen
- **Effect**: 0.4 opacity black overlay over full player
- **Layer**: Between full player and Up Next sheet

### 4. Add StateDrivenMiniPlayer
- **When**: state == PlayerDisplayState.upNextOpen
- **Position**: Docked above Up Next sheet (bottom = sheetHeight)
- **Visibility**: Controlled by state, not navigation

### 5. Update _togglePanel Logic
- **Current**: Opens/closes SlidingUpPanel
- **New**: Updates playerState, which triggers UI rebuild

## Implementation Steps

1. ✅ Create UpNextSheet widget (done)
2. ✅ Create StateDrivenMiniPlayer widget (done)
3. ⏳ Refactor PlayScreen body to use new structure
4. ⏳ Update _togglePanel to work with new architecture
5. ⏳ Remove SlidingUpPanel dependency
6. ⏳ Test all state transitions

## Migration Strategy

### Phase 1: Add new widgets alongside existing (safe)
- Keep SlidingUpPanel working
- Add new widgets but hidden
- Test in parallel

### Phase 2: Switch to new architecture
- Replace SlidingUpPanel with UpNextSheet
- Enable state-driven visibility
- Remove old code

### Phase 3: Polish
- Fine-tune animations
- Test gesture handoff
- Verify no playback interruptions

## Critical Requirements Checklist

- [ ] Mini player only visible when upNextOpen
- [ ] Mini player docked above sheet (not at screen bottom)
- [ ] Full player dims when Up Next opens
- [ ] Up Next has fixed header + scrollable queue
- [ ] Gesture handoff: queue scroll → sheet dismiss
- [ ] No playback restart on state change
- [ ] No duplicate widgets
- [ ] State-driven, not navigation-driven
- [ ] Smooth, premium animations
- [ ] No layout jumps or jitter

## Code Locations

- `lib/Screens/Player/audioplayer.dart` lines 685-800: Body stack
- `lib/Screens/Player/audioplayer.dart` lines 114-142: _togglePanel method
- `lib/Screens/Player/up_next_sheet.dart`: New Up Next implementation
- `lib/Screens/Player/state_driven_miniplayer.dart`: New mini player wrapper
- `lib/Screens/Player/player_state.dart`: State machine (already created)
