---
date: 2026-11-12
updated: 2026-11-12
role: debugger
topic: mulle-ui-game
member: patterns
summary: Deterministic `UIGame` debugging: step exact ticks, capture one `renderOnly` frame, and snapshot the simulation struct.
keywords: debugger, game, uigame, simulation, tick, capture, replay, screenshot, cgcontext, cgsimulationinfo, deterministic, patterns
---
<!-- keywords: debugger, game, uigame, simulation, tick, capture, replay, screenshot, cgcontext, cgsimulationinfo, deterministic, patterns -->
# patterns

## Isolate logic from wall-clock time

Step an exact number of ticks instead of accumulating render time. `-advanceTicks:`
runs `-stepOnce` N times, then zeroes `_accumulator`, `_interpolationAlpha`, and
`_lastTime`.

```objc
[game advanceTicks:120];          // exact logic steps, no wall-clock dependency
[game advanceToTick:300];         // returns NO if 300 < current tick
```

Use this to check whether a bug is in game logic or in the time accumulator.

## Capture one reproducible frame

`-captureTick:toPath:` advances to the tick, aligns the application clock with
the requested tick, renders one unpaced frame with `_renderOnly = YES`, and writes
a PNG. The live simulation is not advanced by the capture.

```objc
if( ! [game captureTick:120 toPath:"tick-120.png"])
   fprintf( stderr, "capture tick 120 failed\n");
```

This is the deterministic screenshot path; it returns `NO` with no window or for
a tick in the past.

## Make animations deterministic

```objc
[game setUsesSimulationClock:YES];   // default; animations follow the tick clock
```

`-captureTick:toPath:` aligns
`[[UIApplication sharedInstance] setSimulatedTimestamp:]` with the requested
tick before it renders, so the same tick draws identically on every run. If a capture still changes between
runs, an animation is reading wall-clock time: drive it from
`mulleuiAnimationFactorForTickDuration:` or
`mulleuiAnimationFactorForTimeDuration:` instead.

## Snapshot the live simulation

Read the values `drawInContext:` will see, without drawing:

```objc
CGSimulationInfo   *info;

info = [game simulationInfo];
fprintf( stderr, "tick=%llu time=%.4f step=%.4f alpha=%.3f\n",
          (unsigned long long) info->tick, info->time,
          info->step, info->interpolationAlpha);
```

The same values are readable from the context during a render via
`-mulleuiSimulationTick`, `-mulleuiSimulationTime`,
`-mulleuiSimulationStep`, and `-mulleuiInterpolationAlpha`.

## Reproduce an input bug

Replay through `UIGame` so tick events are dispatched inside the step, not from a
timer:

```objc
[game startReplayWithUTF8String:"window 0\ntick 6 keyDown key=Left\ntick 30 keyUp key=Left\n"];
[game stopReplay];
```

Check `-isReplaying` and `[game tick]` while stepping to confirm the script
reached the frame you expect. Tick replay does not use an `NSTimer`.

## Enable PNG dumps

`+[UIPureWindow bitmapImageClass]` is what makes a screenshot/PNG dump possible
from a game window. It returns `[UIBitmapImage class]` (from MulleGraphicsImage):

```objc
Class   imageClass = [UIPureWindow bitmapImageClass];
```

The frame-dump selectors and flags themselves live in the window layer; see
`mulle-sde howto cat mulle-ui-pure-window/debugger`.

## iOS/UIKit comparison

There is no `CADisplayLink` or `NSTimer` to inspect. A `UIGame` is stepped from
the window frame callback, so "is my timer firing?" is really "is my frame
callback firing and is `userInfo` still the game?".
