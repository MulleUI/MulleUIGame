---
date: 2026-11-12
updated: 2026-11-12
role: debugger
topic: mulle-ui-game
member: index
summary: `UIGame` tick bugs: silent no-op frame callback, stale `CGSimulationInfo` pointer, and nondeterministic `captureTick:` renders.
keywords: debugger, game, uigame, simulation, tick, capture, screenshot, replay, cgcontext, cgsimulationinfo, frame-callback, uipurewindow, bitmapimage, deterministic
---
<!-- keywords: debugger, game, uigame, simulation, tick, capture, screenshot, replay, cgcontext, cgsimulationinfo, frame-callback, uipurewindow, bitmapimage, deterministic -->
# mulle-ui-game

`UIGame` tick bugs: silent no-op frame callback, stale `CGSimulationInfo` pointer, and nondeterministic `captureTick:` renders.

Use this when a `UIGame` subclass runs but never advances, when `drawInContext:` reads the wrong tick, when a capture is not reproducible, or when a PNG dump is skipped. The library is deliberately small: the debug surface is the tick loop, the read-only simulation snapshot on `CGContext`, and the image glue.

## Understand first

```bash
mulle-sde api cat class UIGame
mulle-sde api cat category CGContext+Simulation
mulle-sde code search UIGameDisplay
mulle-sde code search captureTick
mulle-sde code search mulleuiSimulationInfoPointer
mulle-sde code search bitmapImageClass
```

## Local references

- `src/UIGame.h`, `src/UIGame.m` — controller, tick loop, replay, capture
- `src/CGSimulationInfo.h` — per-frame simulation snapshot struct
- `src/CGContext+Simulation.h`, `src/CGContext+Simulation.m` — context-side read access
- `src/UIPureWindow+UIImage.h`, `src/UIPureWindow+UIImage.m` — `+bitmapImageClass` for screenshot dumps
- `src/MulleUIGame.h`, `src/MulleUIGame.m` — empty umbrella stub, no debug surface

There is no `demo/` or `test/` directory here, so proof is build-only plus the shared runtime howtos. This repository adds no tracing environment variables and no debug-only classes: the diagnostic entry points are the deterministic stepping and capture methods themselves.

## Main local surfaces

| Symptom | Start here | Why |
| --- | --- | --- |
| Loop runs but game never advances | `UIGameDisplay`, `[window userInfo]` | `userInfo` must be the `UIGame`; otherwise the callback returns `displayBits` unchanged |
| First presented frame shows no progress | `-advanceWithTime:` | The first call only records `_lastTime` and returns |
| `drawInContext:` reads wrong/stale tick | `mulleuiSimulationInfoPointer` | It points at the game's live struct, valid only for the current render |
| Need a reproducible frame | `-captureTick:toPath:` | Advances to a tick, feeds the simulated timestamp, renders once |
| Capture differs run to run | `-setUsesSimulationClock:`, `setSimulatedTimestamp:` | Animations must follow the simulation clock, not wall-clock |
| PNG dump skipped / no screenshot | `+[UIPureWindow bitmapImageClass]` | A dump needs this window hook; MulleUIGame supplies it |
| Bug reproduces from input | `-startReplayWithUTF8String:`, `-startReplayWithContentsOfFile:` | Tick-stamped replay is deterministic in timing |

## Local debugging workflow

- Confirm the callback is wired: `UIGameDisplay` reads `[window userInfo]` and requires a `UIGame`. A non-game `userInfo` silently disables the whole loop.
- Confirm ticks advance with `[game tick]` / `[game simulationTime]` rather than a draw counter. `-advanceWithTime:` only steps on the second and later calls.
- To isolate game logic from rendering, step exactly: `-advanceTicks:` / `-advanceToTick:` bypass the wall-clock accumulator and reset it.
- To isolate visual state, capture: `-captureTick:toPath:` renders one unpaced, `renderOnly` frame so the live simulation is not advanced by the diagnostic.
- For input-driven bugs, replay through `UIGame`, not `UIEventPlayer` directly, so `-dispatchEventsForTick:` runs inside the step.
- Frame dumping, fast-forward, and screenshot flags belong to the window layer: see `mulle-sde howto cat mulle-ui-pure-window/debugger`.

## Verify and report

```bash
mulle-sde check
mulle-sde craft
```

When reporting a `UIGame` bug, state the tick, `simulationStep`, `maxCatchUpSteps`, `usesSimulationClock`, whether it reproduces with `-advanceTicks:` (logic) and `-captureTick:toPath:` (render), and whether the window's `userInfo` is still the game. See `mulle-sde howto cat mulle-ui-event-replay/debugger` for tick replay.
