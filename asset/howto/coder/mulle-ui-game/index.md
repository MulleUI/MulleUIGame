---
date: 2026-11-12
updated: 2026-11-17
role: coder
topic: mulle-ui-game
member: index
summary: `UIGame` runs a fixed-step simulation tick loop and hands read-only `CGSimulationInfo` to `CGContext` for drawing.
keywords: game, uigame, simulation, tick, time, clock, cgcontext, cgsimulationinfo, interpolation, replay, capture, screenshot, uipurewindow, bitmapimage, frame-callback
---
<!-- keywords: game, uigame, simulation, tick, time, clock, cgcontext, cgsimulationinfo, interpolation, replay, capture, screenshot, uipurewindow, bitmapimage, frame-callback -->
# mulle-ui-game

`UIGame` runs a fixed-step simulation tick loop and hands read-only `CGSimulationInfo` to `CGContext` for drawing.

Use this topic when subclassing `UIGame`, reading simulation state inside `drawInContext:`, wiring deterministic replay/capture, or using the `UIPureWindow(UIImage)` image glue. This is the game-facing layer of MulleUI: it combines MulleUIOS and MulleGraphicsImage without pulling in the widget layer.

## Understand first

```bash
mulle-sde api cat class UIGame
mulle-sde api cat category CGContext+Simulation
mulle-sde api cat class UIPureWindow
mulle-sde api apropos CGSimulationInfo
mulle-sde code search updateAtTick
mulle-sde code search mulleuiSimulationInfo
mulle-sde code search bitmapImageClass
```

## Local references

- `src/UIGame.h`, `src/UIGame.m` — the fixed-step controller
- `src/CGSimulationInfo.h` — the per-frame simulation struct
- `src/CGContext+Simulation.h`, `src/CGContext+Simulation.m` — context-side read access
- `src/UIPureWindow+UIImage.h`, `src/UIPureWindow+UIImage.m` — bitmap image class glue
- `src/MulleUIGame.h`, `src/MulleUIGame.m` — project umbrella class (empty stub)
- `README.md` — build/install only
- `time` — map of mulle-time, `NSDate`/`NSCalendarDate`, frame clocks, ticks,
  and simulation time (this bundle's `time` member)

## Main local surfaces

| Scenario | Main APIs | Best local proof |
| --- | --- | --- |
| Fixed-step simulation | `UIGame` (`updateAtTick:`, `simulationStep`, `maxCatchUpSteps`, `tick`) | `src/UIGame.h`, `src/UIGame.m` |
| Drawing state | `CGSimulationInfo`, `CGContext(Simulation)` (`mulleuiSimulationTick`, `mulleuiInterpolationAlpha`, `mulleuiAnimationFactorForTickDuration:`) | `src/CGSimulationInfo.h`, `src/CGContext+Simulation.h` |
| Replay and capture | `startReplayWithUTF8String:`, `startReplayWithContentsOfFile:`, `captureTick:toPath:` | `src/UIGame.h`, `src/UIGame.m` |
| Image glue | `UIPureWindow(UIImage)` `+bitmapImageClass` | `src/UIPureWindow+UIImage.h` |

## Local workflow delta

- Subclass `UIGame` and override the empty hooks: `-setupGame`, `-updateAtTick:`, `-drawInContext:`, `-resetGame`, and optionally `-displayBits`.
- `+gameWithWindow:` / `-initWithWindow:` install `UIGameDisplay` as the window's frame callback and set `userInfo` to the game. Do not overwrite `userInfo` afterwards.
- The game owns the authoritative tick and time. `CGContext` only carries a pointer to the game's `CGSimulationInfo` for the duration of one render.
- Keep the game object alive: the factory returns an autoreleased object.
- This repository has no `demo/` or `test/` directory. Verification is build-only here; cross-check runtime behavior against the MulleUIOS and MulleUIApplication bundles.

## Verify

```bash
mulle-sde check
mulle-sde craft
```

For replay/capture semantics see `mulle-sde howto cat mulle-ui-event-replay/coder`; for frame dumping see `mulle-sde howto cat mulle-ui-pure-window/debugger`; to prove sound actually plays (audio dump, non-silence, and tick-precise offline steps) see `mulle-sde howto cat verifier/mulle-ui-game`.
