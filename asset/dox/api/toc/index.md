# MulleUIGame Library Documentation for AI
<!-- Keywords: game, uigame, simulation, tick, replay, screenshot, cgcontext -->
<!-- Game-facing layer of MulleUI: fixed-step simulation loop, read-only render state, replay and frame capture. -->

## 1. Introduction & Purpose

MulleUIGame is the game-facing layer of MulleUI. It combines `MulleUIOS`
(window/graphics backends) and `MulleGraphicsImage` (image conversion) so that
games can run a deterministic fixed-step simulation, draw it, replay recorded
input, and capture frames to PNG — without linking the widget layer.

It solves the "game loop" problem for MulleUI: instead of relying on a timer or
display link, `UIGame` steps the simulation from the window's frame callback and
exports read-only simulation state to the drawing code through a `CGContext`
category. Key features at a high level:

- A fixed-timestep accumulator loop with bounded catch-up.
- A descriptive `CGSimulationInfo` struct shared with drawing code.
- Deterministic tick stepping for tests and headless runs.
- Script/file driven replay via `UIEventPlayer`.
- Deterministic single-frame PNG capture.
- Image-class glue for `UIPureWindow` via `UIBitmapImage`.

It is a leaf/consumer library: it depends on `MulleUIOS` and
`MulleGraphicsImage`, and does not itself provide widget or rendering
primitives.

## 2. Key Concepts & Design Philosophy

- **The game owns tick and time.** `CGSimulationInfo` is descriptive only. The
  header states: "The game owns the authoritative tick and time. A CGContext only
  carries a copy (or a pointer to a copy) for drawing code. It never advances the
  simulation." A context stores a *borrowed* pointer to the game's struct that is
  only valid for the duration of one render.
- **Fixed-step simulation.** Wall-clock time is accumulated in
  `-advanceWithTime:` and consumed in whole `simulationStep` increments. Leftover
  time becomes `interpolationAlpha` so drawing can blend between the previous and
  current tick.
- **Subclassing hooks.** `UIGame` provides the loop, replay, and capture
  plumbing. Game-specific behavior is supplied by overriding the empty hooks
  `-setupGame`, `-updateAtTick:`, `-drawInContext:`, and `-resetGame`.
- **Frame-callback integration.** `-initWithWindow:` installs the C function
  `UIGameDisplay` as the window's frame callback and sets the window's
  `userInfo` to the game. Each frame, `UIGameDisplay` looks up the game from
  `userInfo` and forwards to `-displayWithContext:frameInfo:displayBits:`.
- **Dynamic context properties.** The `CGContext(Simulation)` category uses
  `@property( dynamic, assign)`; `CGContext` is a `MulleObject`, so the values
  live in `MulleDynamicObject`'s per-instance storage rather than in an ivar.
- **Determinism.** Replay and capture feed the simulation clock (not wall-clock
  time) so the same tick produces the same output on every run.

## 3. Core API & Data Structures

### 3.1. `CGSimulationInfo.h`

#### `struct CGSimulationInfo`

- **Purpose:** Descriptive simulation state for one rendered frame.
- **Key Fields:**
  - `uint64_t tick` — current simulation tick.
  - `double time` — accumulated simulation time.
  - `double step` — fixed duration of one tick.
  - `double interpolationAlpha` — blend factor in `[0, 1]` between ticks.
- **Notes:** `typedef struct CGSimulationInfo CGSimulationInfo;`. The struct has
  no functions; it is created and owned by `UIGame`.

```c
struct CGSimulationInfo
{
   uint64_t   tick;
   double     time;
   double     step;
   double     interpolationAlpha;
};
```

### 3.2. `UIGame.h`

#### `@interface UIGame : MulleObject`

- **Purpose:** Fixed-step game controller. Owns the window, the simulation
  clock, replay player, and the authoritative `CGSimulationInfo`.
- **Lifecycle:**
  - `+ (instancetype) gameWithWindow:(UIWindow *) window;` — autoreleased
    convenience factory. Keep an owning reference.
  - `- (instancetype) initWithWindow:(UIWindow *) window;` — sets
    `simulationStep = 1.0 / 60.0`, `maxCatchUpSteps = 8`,
    `usesSimulationClock = YES`, calls `-resetSimulation`, then installs the
    frame callback and `userInfo` on the window.
- **Inspection / properties:**
  - `- (UIWindow *) window;` — the owning window.
  - `- (uint64_t) tick;` — current tick.
  - `- (double) simulationTime;` — `tick * simulationStep`.
  - `- (double) simulationStep;` / `- (void) setSimulationStep:(double) step;`
    — fixed step duration. `step <= 0.0` is silently ignored.
  - `- (double) interpolationAlpha;` — current intra-tick blend factor.
  - `- (BOOL) usesSimulationClock;` /
    `- (void) setUsesSimulationClock:(BOOL) flag;`.
  - `- (NSUInteger) maxCatchUpSteps;` /
    `- (void) setMaxCatchUpSteps:(NSUInteger) steps;` — `0` is silently ignored.
  - `- (BOOL) isRenderOnly;` — YES while a capture is in progress.
  - `- (BOOL) isReplaying;` — YES while a replay is active.
  - `- (CGSimulationInfo *) simulationInfo;` — borrowed pointer to the game's
    own struct.
- **Subclass hooks (empty in `UIGame`):**
  - `- (void) setupGame;` — one-time initialization (not called automatically).
  - `- (void) updateAtTick:(uint64_t) tick;` — advance game state by one step.
  - `- (void) drawInContext:(CGContext *) context;` — read-only drawing.
  - `- (UIWindowDisplayBits) displayBits;` — default returns
    `UIWindowDisplayNeedsRedraw | UIWindowDisplayNeedsLayout |
    UIWindowDisplayNeedsMouseEvent`.
  - `- (void) resetGame;` — reset gameplay (must not reset the tick counter).
- **Reset operations:**
  - `- (void) resetSimulation;` — zeroes tick, accumulator, simulation time,
    interpolation alpha, and last time, then refreshes the struct.
  - `- (void) reset;` — calls `-resetSimulation` then `-resetGame`.
- **Stepping operations:**
  - `- (void) advanceWithTime:(mulle_absolutetime_t) now;` — accumulate
    wall-clock time and run whole steps. The first call only records `now` and
    returns without stepping.
  - `- (void) advanceTicks:(uint64_t) ticks;` — step exactly N ticks, then reset
    accumulator/alpha/lastTime.
  - `- (BOOL) advanceToTick:(uint64_t) tick;` — step up to `tick`; returns `NO`
    if `tick` is in the past.
- **Replay operations:**
  - `- (BOOL) startReplayWithUTF8String:(char *) script;` — load and start an
    in-memory tick-stamped event script. Seconds-based scripts are rejected.
  - `- (BOOL) startReplayWithContentsOfFile:(char *) path;` — load and start a
    tick-stamped script file.
  - `- (void) stopReplay;` — stop playback, release the player, and clear
    `isReplaying`.
- **Rendering / capture:**
  - `- (void) attachSimulationInfoToContext:(CGContext *) context;` — points the
    context at the game's struct and copies `usesSimulationClock`.
  - `- (UIWindowDisplayBits) displayWithContext:(id <UIGraphicsContext>) context
    frameInfo:(struct CGFrameInfo *) frameInfo displayBits:(UIWindowDisplayBits)
    displayBits;` — the per-frame entry point invoked from `UIGameDisplay`.
  - `- (BOOL) captureTick:(uint64_t) tick toPath:(char *) path;` — advance to
    `tick` and write a deterministic PNG screenshot; returns `NO` on no window or
    a tick in the past.

#### `UIGameDisplay`

Frame callback C function. Reads `[window userInfo]`, requires it to be a
`UIGame` (otherwise returns `displayBits` unchanged), and forwards to the game.

```c
UIWindowDisplayBits
   UIGameDisplay( UIPureWindow *window,
                  id <UIGraphicsContext> context,
                  struct CGFrameInfo *frameInfo,
                  UIWindowDisplayBits displayBits);
```

### 3.3. `CGContext+Simulation.h`

#### `@interface CGContext( Simulation)`

- **Purpose:** Read-only game simulation state for drawing code. The context
  stores a borrowed pointer to the game's `CGSimulationInfo`.
- **Dynamic properties:**
  - `@property( dynamic, assign) void   *mulleuiSimulationInfoPointer;`
  - `@property( dynamic, assign) BOOL    mulleuiUsesSimulationClock;`
- **Accessors:**
  - `- (void) mulleuiSetSimulationInfo:(CGSimulationInfo *) info;` — set the
    borrowed pointer.
  - `- (CGSimulationInfo *) mulleuiSimulationInfo;` — get the borrowed pointer.
  - `- (uint64_t) mulleuiSimulationTick;` — current tick (`0` if no info).
  - `- (double) mulleuiSimulationTime;` — simulation time (`0.0` if no info).
  - `- (double) mulleuiSimulationStep;` — step duration (`0.0` if no info).
  - `- (double) mulleuiInterpolationAlpha;` — blend factor (`0.0` if no info).
  - `- (CGFloat) mulleuiAnimationFactorForTickDuration:(uint64_t) ticks;` —
    repeating phase `[0, 1)` over `ticks`; `0.0` if no info or `ticks == 0`.
  - `- (CGFloat) mulleuiAnimationFactorForTimeDuration:(double) seconds;` —
    repeating phase `[0, 1)` over `seconds`; `0.0` if `seconds <= 0.0`; negative
    offsets wrap back into range.

### 3.4. `UIPureWindow+UIImage.h`

#### `@interface UIPureWindow( UIImage)`

- **Purpose:** Image-layer glue. The only local hook connecting `UIPureWindow` to
  the image layer without linking the widget layer.
- **Class method:**
  - `+ (Class) bitmapImageClass;` — returns `[UIBitmapImage class]`.

### 3.5. `MulleUIGame.h`

#### `@interface MulleUIGame : NSObject`

Empty template stub. The real public surface is `UIGame` plus the
`CGContext(Simulation)` and `UIPureWindow(UIImage)` categories. Do not use this
class for game logic.

## 4. Performance Characteristics

- **Simulation stepping:** O(1) per tick; `-advanceWithTime:` runs at most
  `maxCatchUpSteps` steps per call (default 8).
- **Catch-up overflow:** when the step budget is exceeded, the accumulator is
  reduced with `fmod(_accumulator, _simulationStep)` and the loop breaks.
  Leftover time is dropped, not carried into later frames.
- **`interpolationAlpha`:** O(1), clamped to `[0, 1]`.
- **`-advanceTicks:`:** O(n) in the number of ticks requested.
- **Context accessors:** O(1); they dereference a borrowed pointer and return
  `0`/`0.0` when no info is attached.
- **`mulleuiAnimationFactorForTickDuration:` / `...TimeDuration:`:** O(1)
  modulo/`fmod` computations.
- **Determinism:** Replay dispatches events at tick boundaries, and capture
  aligns the application's simulated timestamp with the requested tick before
  rendering, so identical ticks render identically.
- **Thread safety:** Not thread-safe. `UIGame` mutates its state during stepping
  and the context pointer is valid only during a single render. Each `UIGame`
  retains at most one `UIEventPlayer`; starting a new replay replaces the
  previous one. Requires external serialization if used across threads.

## 5. AI Usage Recommendations & Patterns

### Best Practices

- Subclass `UIGame` and override the empty hooks (`-setupGame`,
  `-updateAtTick:`, `-drawInContext:`, `-resetGame`, optionally `-displayBits`).
  The base class only supplies the loop, replay, and capture plumbing.
- Create with `+gameWithWindow:` / `-initWithWindow:` and keep an owning
  reference: the factory returns an autoreleased object.
- Read state inside `-drawInContext:` through `[context mulleuiSimulationTick]`
  etc.; do not cache a `CGSimulationInfo *` past the current render.
- Use `interpolationAlpha` to blend between the previous and current tick for
  smooth motion. Use the animation-factor helpers for animation that must repeat
  on a tick or time boundary rather than the render rate.
- For tests, headless runs, and captures, step deterministically with
  `-advanceTicks:` / `-advanceToTick:` instead of accumulating wall-clock time.
- Advance game state by `[self simulationStep]` inside `-updateAtTick:`. Do not
  read wall-clock time there.

### Common Pitfalls

- `-initWithWindow:` overwrites the window's `frameCallback` and `userInfo`. If
  you need a custom callback, set it *after* creating the game. Overwriting
  `userInfo` with a non-game silently disables the game.
- `-setupGame` is never called automatically; call it yourself after creation.
- `-setSimulationStep:` ignores `step <= 0.0` and `-setMaxCatchUpSteps:` ignores
  `0`; you cannot disable catch-up that way.
- `-setSimulationStep:` recomputes `simulationTime` but does not change `tick` or
  re-run the simulation.
- The first `-advanceWithTime:` call only records the time and never steps; the
  first rendered frame does not advance the simulation.
- `-advanceToTick:` returns `NO` for a tick in the past. `-resetGame` must not
  reset the tick counter.
- `-captureTick:toPath:` returns `NO` when there is no window or the tick is in
  the past. It advances to the requested tick, then sets `renderOnly = YES`
  around a single unpaced frame so the render itself does not step again.
- `mulleuiSimulationInfoPointer` and `mulleuiUsesSimulationClock` are
  `( dynamic, assign)`; they are stored by `MulleDynamicObject`, not as ivars.
- Do not use `MulleUIGame`; it is an empty stub.

### Idiomatic Usage

- One `UIGame` subclass per game; wire it to one `UIPureWindow`.
- Let the window's frame callback drive `-advanceWithTime:`; drive tests and
  captures with explicit tick stepping.
- Treat `CGSimulationInfo` as read-only in drawing code.

## 6. Integration Examples

### Example 1: Subclassing UIGame for a Fixed-Step Loop

```objc
#import "MulleUIGame.h"

@interface MyGame : UIGame
{
   double   _position;
}
@end


@implementation MyGame

- (void) setupGame
{
   _position = 0.0;
}

- (void) updateAtTick:(uint64_t) tick
{
   double   dt;

   dt        = [self simulationStep];
   _position = _position + dt;
}

- (void) drawInContext:(CGContext *) context
{
   double   alpha;
   uint64_t currentTick;

   currentTick = [context mulleuiSimulationTick];
   alpha       = [context mulleuiInterpolationAlpha];
   // draw using currentTick and alpha, blended between ticks
   (void) currentTick;
   (void) alpha;
}

- (void) resetGame
{
   _position = 0.0;
}

@end
```

### Example 2: Creating the Game and Wiring the Window

```objc
#import "MulleUIGame.h"
#import <MulleUIPureWindow/UIPureWindow.h>

MyGame   *game;

game = [MyGame gameWithWindow:window];   // autoreleased; keep an owning reference
[game setupGame];

// -initWithWindow: has already installed UIGameDisplay as the frame callback
// and set the window's userInfo to the game.
```

### Example 3: Reading Simulation State in drawInContext:

```objc
- (void) drawInContext:(CGContext *) context
{
   uint64_t   tick;
   double     time;
   double     alpha;
   CGFloat    phase;
   CGFloat    blink;

   tick  = [context mulleuiSimulationTick];
   time  = [context mulleuiSimulationTime];
   alpha = [context mulleuiInterpolationAlpha];

   phase = [context mulleuiAnimationFactorForTickDuration:60];
   blink = [context mulleuiAnimationFactorForTimeDuration:0.5];

   (void) tick;
   (void) time;
   (void) alpha;
   (void) phase;
   (void) blink;
}
```

### Example 4: Deterministic Stepping, Replay, and Capture

```objc
#import "MulleUIGame.h"

MyGame   *game;

game = [MyGame gameWithWindow:window];
[game setupGame];

// Headless / test stepping
[game advanceTicks:120];         // step 120 ticks; resets accumulator/alpha
[game advanceToTick:300];        // returns NO if 300 < current tick

// Replay recorded input
if( [game startReplayWithContentsOfFile:"events.txt"])
   [game stopReplay];

// Capture a deterministic frame to PNG
[game captureTick:120 toPath:"tick-120.png"];
```

### Example 5: Using the Image-Class Glue

```objc
#import <MulleUIPureWindow/UIPureWindow.h>

Class   imageClass;

imageClass = [UIPureWindow bitmapImageClass];   // returns [UIBitmapImage class]
(void) imageClass;
```

## 7. Time formats

The full reference lives in the `time` howto member. Read it with:

```bash
mulle-sde howto show --brain MulleUIGame \
   --role coder --topic mulle-ui-game --file time
```

Short version: four different origins are in play, and most of them are the
same underlying `double` seconds, so the compiler will not catch a mix-up.

| Origin | Start | Who advances it | Type |
| --- | --- | --- | --- |
| Calendar | 1970-01-01 GMT (Unix) | wall clock, can jump | `mulle_calendartime_t`, `mulle_timeinterval_t` |
| Cocoa reference | 2001-01-01 GMT | wall clock, can jump | `NSDate` internals (`NSTimeInterval`) |
| Monotonic | system boot | real elapsed time | `mulle_absolutetime_t` |
| Simulation | `tick == 0` after reset | `UIGame` only | `uint64_t` tick + `double` seconds |

- `mulle_timeinterval_t` is the base `double` seconds type.
- `mulle_calendartime_t` is absolute calendar time (Unix epoch,
  `CLOCK_REALTIME`); it jumps when the system clock changes.
- `mulle_absolutetime_t` is monotonic since boot (`CLOCK_MONOTONIC`); this is
  what `CGFrameInfo.now` and `UIApplication timestamp` use.
- `mulle_relativetime_t` is a duration (timeout, delay, frame period).
- `NSTimeInterval` is typedef'd to `mulle_calendartime_t`, but `NSDate` stores
  seconds since the **Cocoa reference date (2001)**, not 1970. Convert with
  `978307200.0`.
- `NSCalendarDate` (in `MulleObjCCalendarFoundation`) is an `NSDate` subclass
  with integer calendar fields and an always-present timezone; it has no
  sub-second precision.
- `struct CGFrameInfo.now` is the application clock. It is simulated during
  fast-forward/capture, so use it instead of `mulle_absolutetime_now()` when
  determinism matters.
- `CGFrameInfo.frameRate` and `refreshRate` are usually periods (seconds per
  frame), despite the name. Use `frameRateHz` / `setFrameRateHz:` for FPS.
  `refreshRate` is the display swap cadence; `frameRate` is the requested
  render cadence.
- `tick` is a simulation step counter. `simulationTime = tick * simulationStep`;
  `interpolationAlpha` is the leftover fraction toward the next tick.
- Game logic advances by ticks only. Drawing reads the borrowed
  `CGSimulationInfo`; it never advances it. Replay is tick-stamped.

## 8. Dependencies

Direct `mulle-sde` library dependencies (from `.mulle/etc/sourcetree/config`):

- `MulleUIOS` — window and graphics backends.
- `MulleGraphicsImage` — image conversion for graphics (source of
  `UIBitmapImage`).

Build-tool dependency (not linked into the library):

- `mulle-objc-tools` — marked `no-all-load,no-bequeath,no-cmake-inherit,no-header,no-link`.
