---
date: 2026-11-12
updated: 2026-11-12
role: debugger
topic: mulle-ui-game
member: quirks
summary: `UIGame` failures are often silent: an overwritten `userInfo`, an empty base hook, or a stale simulation pointer all look like "nothing happens".
keywords: debugger, game, uigame, simulation, tick, capture, replay, cgcontext, cgsimulationinfo, frame-callback, uipurewindow, bitmapimage, quirks
---
<!-- keywords: debugger, game, uigame, simulation, tick, capture, replay, cgcontext, cgsimulationinfo, frame-callback, uipurewindow, bitmapimage, quirks -->
# quirks

## The frame callback fails silently

- `UIGameDisplay` reads `[window userInfo]` and returns `displayBits` unchanged if it is missing or not a `UIGame`. Overwriting the window's `userInfo` after `-initWithWindow:` silently disables the game — no log, no assertion (`src/UIGame.m`).
- `-initWithWindow:` overwrites the window's `frameCallback` and `userInfo`. Set a custom frame callback *after* creating the game, or do not use this initializer.
- The base hooks `-setupGame`, `-updateAtTick:`, `-drawInContext:`, and `-resetGame` are empty. A subclass that forgets to override them runs the loop with no visible effect; "nothing happens" can just mean an unimplemented hook.

## Time and stepping surprises

- The first `-advanceWithTime:` call only stores `_lastTime` and returns. No frame is advanced on the first render (`src/UIGame.m`).
- `-stepOnce` dispatches replay events for the current tick *before* `-updateAtTick:`, then increments the tick. So `-updateAtTick:` sees the tick whose events were just dispatched.
- `-advanceTicks:` resets `_accumulator`, `_interpolationAlpha`, and `_lastTime`. Mixing it with live `-advanceWithTime:` is safe, but a subsequent live call behaves like a first call.
- `-advanceToTick:` returns `NO` for a tick in the past; that is not an error, just a no-op.
- `-setSimulationStep:` silently ignores `step <= 0.0` and recomputes `_simulationTime` as `tick * step` without re-running the simulation. `-setMaxCatchUpSteps:` silently ignores `0`, so you cannot disable catch-up that way.
- When catch-up hits `maxCatchUpSteps`, the accumulator is reduced with `fmod` and leftover time is dropped, not carried forward. Expect a visible hitch, not a slow-motion catch-up.

## The simulation pointer is borrowed

- `mulleuiSimulationInfoPointer` points at the game's own `CGSimulationInfo`. The header says it must stay valid for the duration of the render (`src/CGContext+Simulation.h`).
- Do not cache a `CGSimulationInfo *` from the context past the current `drawInContext:`. The game refreshes the struct before every draw via `-attachSimulationInfoToContext:`.
- `mulleuiSimulationInfoPointer` and `mulleuiUsesSimulationClock` are `@property( dynamic, assign)`; `CGContext` is a `MulleObject`, so the storage is per-instance dynamic, not an ivar.

## Capture behaves differently than play

- `-captureTick:toPath:` returns `NO` when there is no window or the tick is in the past. It flips `_renderOnly = YES` around a single `-advanceUnpacedByFrames:1`, so a capture does not advance the live simulation (`src/UIGame.m`).
- A capture forces the application's simulated timestamp, so it can look correct even when live play animates off wall-clock time. Do not treat a clean capture as proof that live timing is deterministic.
- `-isRenderOnly` and `-isReplaying` are read-only flags; use them to tell a capture frame from a live frame while stepping.

## Replay is owned per game

- `UIGame` retains one `UIEventPlayer`; starting a new replay stops and releases the previous one (`src/UIGame.m`).
- `-stopReplay` stops playback, clears `_replaying`, releases the player, and nils `_eventPlayer`. `-stepOnce` also detaches the player when playback finishes naturally, so a finished replay is not called again.
- `-startReplayWith...` rejects seconds-based scripts. `UIGame` drives replay with `-dispatchEventsForTick:`, so a tick-stamped script is required.

## Image glue and the umbrella class

- `+[UIPureWindow bitmapImageClass]` returns `[UIBitmapImage class]`. Without it a PNG dump is skipped in the window layer, so screenshot debugging depends on this one hook (`src/UIPureWindow+UIImage.m`).
- `MulleUIGame` is an empty template stub with no methods; do not look for debug facilities there (`src/MulleUIGame.h`).
- This repository has no local tracing environment variables or debug-only classes. Frame-dump flags such as `UIWindowDebugDumpFrameToFile` live in the window layer; see `mulle-sde howto cat mulle-ui-pure-window/debugger`.
