# CRITICAL BUG ANALYSIS

## Problem
The application crashes with repeated assertion failures:
```
Assertion failed: org-dartlang-sdk:///lib/_engine/engine/window.dart:99:12
```

## Root Cause
We completely removed `SlidingUpPanel` and replaced it with a custom `UpNextSheet` using `Positioned` widgets. This caused layout/rendering conflicts because:

1. The `PanelController` is still being instantiated but has no widget to control
2. The custom gesture handling in `UpNextSheet` may conflict with Flutter's gesture system
3. The layered Stack with conditional `Positioned` widgets might be causing layout assertion failures

## Solution: Hybrid Approach

Instead of completely replacing `SlidingUpPanel`, we should:
1. **Keep** `SlidingUpPanel` for proven gesture handling
2. **Add** state-driven visibility control
3. **Enhance** with our custom header and state management

This gives us:
- ✅ Proven, stable gesture handling from `SlidingUpPanel`
- ✅ State-driven architecture via `ValueListenableBuilder`
- ✅ Apple Music-style interaction via state machine
- ✅ No layout assertion failures

## Implementation Strategy

### Keep Working:
- `SlidingUpPanel` for Up Next sheet
- `PanelController` for programmatic control
- Existing gesture handling

### Add New:
- State synchronization: `panelController.open()` → `playerState.openUpNext()`
- Mini player visibility tied to panel state
- Dimming overlay when panel is open

### Result:
- Stable, production-ready code
- Apple Music-style UX
- No crashes or assertion failures

## Next Steps
1. Revert the `body` Stack to use `SlidingUpPanel`
2. Keep state synchronization in `_togglePanel`
3. Add `ValueListenableBuilder` for mini player visibility
4. Test thoroughly before further refactoring
