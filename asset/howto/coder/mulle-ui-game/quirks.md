---
date: 2026-11-12
updated: 2026-11-12
role: coder
topic: mulle-ui-game
member: quirks
keywords: game, uigame, simulation, tick, replay, capture, cgcontext, interpolation, quirks, frame-callback
---
<!-- keywords: game, uigame, simulation, tick, replay, capture, cgcontext, interpolation, quirks, frame-callback -->
# quirks

## The game owns tick and time

- `CGSimulationInfo` is descriptive only: "The game owns the authoritative tick and time. A CGContext only carries a copy (or a pointer to a copy) for drawing code. It never advances the simulation." (`src/CGSimulationInfo.h`).
- `mulleuiSimulationInfoPointer` points at the game's own struct. "The pointer must stay valid for the duration of the render." Do not cache a `CGSimulationInfo *` past the current `drawInContext:` (`src/CGContext+Simulation.h`).
- `UIGame` refreshes the struct before drawing via `-attachSimulationInfoToContext:`, which also copies `usesSimulationClock` onto the context.
- `mulleuiSimulationInfoPointer` and `mulleuiUsesSimulationClock` are `@property( dynamic, assign)`; `CGContext` is a `MulleObject`, so these live in `MulleDynamicObject`'s per-instance storage, not in an ivar (`src/CGContext+Simulation.h`).

## Simulation stepping

- `-setSimulationStep:` silently ignores `step <= 0.0`; `-setMaxCatchUpSteps:` silently ignores `0`. You cannot disable catch-up that way (`src/UIGame.m`).
- `-setSimulationStep:` recomputes `_simulationTime` as `tick * step` and refreshes the struct, but it does not change `_tick` or re-run the simulation.
- The first `-advanceWithTime:` call only records `_lastTime` and returns; it never steps. The first rendered frame therefore does not advance the simulation.
- When catch-up hits `maxCatchUpSteps`, the accumulator is reduced with `fmod` and the loop breaks: leftover time is dropped, not carried into later frames. `interpolationAlpha` is clamped to `[0, 1]`.
- `-advanceTicks:` resets `_accumulator`, `_interpolationAlpha`, and `_lastTime` to `0` after stepping. `-advanceToTick:` returns `NO` for a tick in the past.
- `-stepOnce` dispatches replay events for the current tick *before* `-updateAtTick:`, then increments the tick. So `updateAtTick:` sees the tick whose events were just dispatched.
- `-resetGame` must not reset the tick counter; `-reset` resets both gameplay and the simulation clock (`-resetSimulation` zeroes tick, accumulator, time, alpha, and lastTime).

## Base-class hooks are empty

- `-setupGame`, `-updateAtTick:`, `-drawInContext:`, and `-resetGame` do nothing in `UIGame`. A subclass that forgets to override them runs the loop with no state change.
- `-displayBits` returns `UIWindowDisplayNeedsRedraw | UIWindowDisplayNeedsLayout | UIWindowDisplayNeedsMouseEvent`. Override it to change what the window re-renders each frame.

## Frame callback and userInfo

- `UIGameDisplay` reads `[window userInfo]`, requires it to be a `UIGame` (`isKindOfClass:`), and otherwise returns `displayBits` unchanged. Overwriting `userInfo` with a non-game silently disables the game.
- `-initWithWindow:` overwrites the window's `frameCallback` and `userInfo`. If you need a custom frame callback, set it *after* creating the game, or do not use `UIGame`'s initializer.
- `UIGame` does not retain its window. Keep the window alive for the game's lifetime; the window's frame callback and `userInfo` point back at the game.
- `-displayWithContext:` calls `[context reset]` before `-drawInContext:`. Overlay drawing that happens after `UIWindowDefaultRenderViews` relies on that reset.

## Replay and capture

- `UIGame` retains one `UIEventPlayer`; starting a new replay stops and releases the previous one (`src/UIGame.m`). The player is also detached when playback ends naturally.
- `-startReplayWith...` rejects seconds-based scripts because `UIGame` only drives `-dispatchEventsForTick:`; a tick-stamped script is required.
- `-captureTick:toPath:` returns `NO` when there is no window or the requested tick is in the past. It advances to the tick, then sets `renderOnly = YES` around a single `-advanceUnpacedByFrames:1`; the render itself does not step the simulation again.
- `-captureTick:` aligns the application's simulated timestamp with the requested tick so the same tick renders identically on every run. Do not rely on wall-clock time for deterministic captures.

## Animation-factor helpers

- `-mulleuiAnimationFactorForTickDuration:` returns `0.0` when there is no info or `ticks == 0`.
- `-mulleuiAnimationFactorForTimeDuration:` returns `0.0` for `seconds <= 0.0` and wraps negative offsets back into `[0, seconds)`.

## Image glue and umbrella class

- `+[UIPureWindow bitmapImageClass]` returns `[UIBitmapImage class]`; it is the only image-layer hook in this library (`src/UIPureWindow+UIImage.m`).
- `MulleUIGame` is an empty template stub. The real public surface is `UIGame` plus the `CGContext(Simulation)` and `UIPureWindow(UIImage)` categories (`src/MulleUIGame.h`).
