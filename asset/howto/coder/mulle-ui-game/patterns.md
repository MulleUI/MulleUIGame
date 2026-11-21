---
date: 2026-11-12
updated: 2026-11-12
role: coder
topic: mulle-ui-game
member: patterns
summary: `UIGame` accumulates wall-clock time and calls `-updateAtTick:` in whole `simulationStep` increments. Override the empty base hooks; the base class only...
keywords: game, uigame, simulation, tick, replay, capture, cgcontext, interpolation, uipurewindow, bitmapimage, patterns
---
<!-- keywords: game, uigame, simulation, tick, replay, capture, cgcontext, interpolation, uipurewindow, bitmapimage, patterns -->
# patterns

## Subclass UIGame for the fixed-step loop

`UIGame` accumulates wall-clock time and calls `-updateAtTick:` in whole `simulationStep` increments. Override the empty base hooks; the base class only supplies the loop, replay, and capture plumbing.

```objc
@interface MyGame : UIGame
@end

@implementation MyGame

- (void) setupGame
{
   // one-time init; UIGame does not call this for you
}

- (void) updateAtTick:(uint64_t) tick
{
   double   dt = [self simulationStep];   // default 1.0 / 60.0
   // advance game state by dt (do not read wall-clock time here)
}

- (void) drawInContext:(CGContext *) context
{
   // read-only drawing; the context carries the current CGSimulationInfo
}

@end
```

Wire it up. `-initWithWindow:` sets `simulationStep = 1.0/60.0`, `maxCatchUpSteps = 8`, `usesSimulationClock = YES`, calls `-resetSimulation`, then installs the frame callback and `userInfo`:

```objc
MyGame   *game;

game = [MyGame gameWithWindow:window];   // autoreleased; keep an owning reference
[game setupGame];
```

`-displayWithContext:frameInfo:displayBits:` calls `-advanceWithTime:frameInfo->now`, attaches the simulation info, ORs in `-displayBits`, runs `UIWindowDefaultRenderViews`, calls `[context reset]`, then `-drawInContext:`.

## Read simulation state from the context

`CGContext(Simulation)` exposes the game's `CGSimulationInfo` without owning it:

```objc
- (void) drawInContext:(CGContext *) context
{
   uint64_t   tick   = [context mulleuiSimulationTick];
   double     time   = [context mulleuiSimulationTime];
   double     alpha  = [context mulleuiInterpolationAlpha];
   CGFloat    phase  = [context mulleuiAnimationFactorForTickDuration:60];
   CGFloat    blink  = [context mulleuiAnimationFactorForTimeDuration:0.5];
}
```

Use `interpolationAlpha` to blend between the previous and current tick for smooth motion. Use the animation-factor helpers for animation that must repeat on a tick or time boundary instead of the render rate.

## Step deterministically

For tests, capture, or headless runs, step exact ticks instead of accumulating wall-clock time:

```objc
[game advanceTicks:120];      // steps 120 ticks, then resets accumulator/alpha/lastTime
[game advanceToTick:300];     // returns NO if 300 < current tick
```

`-advanceToTick:` is what `-captureTick:toPath:` uses to reach a frame.

## Replay and capture

`UIGame` keeps a retained reference to one `UIEventPlayer` and calls
`-dispatchEventsForTick:` each step. Replay scripts must use tick timestamps;
seconds-based scripts are rejected so capture and explicit stepping cannot
silently ignore the input:

```objc
[game startReplayWithContentsOfFile:"events.txt"];
[game startReplayWithUTF8String:"tick 6 keyDown key=Left\n"];
[game stopReplay];
```

The player is detached when playback ends or `-stopReplay` runs.

Capture a deterministic frame to PNG:

```objc
[game captureTick:120 toPath:"tick-120.png"];
```

`-captureTick:toPath:` advances to the tick, aligns `[UIApplication sharedInstance]` simulated time with that tick, renders one unpaced frame with `renderOnly = YES`, and writes the screenshot.

## Image glue via UIPureWindow(UIImage)

`UIPureWindow(UIImage)` supplies the bitmap image class used for screenshot/image conversion (from MulleGraphicsImage):

```objc
Class   imageClass = [UIPureWindow bitmapImageClass];   // [UIBitmapImage class]
```

This is the only local hook that connects `UIPureWindow` to the image layer without linking the widget layer.

## iOS/UIKit comparison

Unlike UIKit, there is no `CADisplayLink` or `NSTimer` driving the loop. `UIGame` steps the simulation from the window's frame callback and the window's framerate setting controls presentation.
