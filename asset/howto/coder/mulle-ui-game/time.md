---
date: 2026-11-13
updated: 2026-11-13
role: coder
topic: mulle-ui-game
member: time
summary: One map of every clock and time type a game touches: mulle-time intervals, NSDate/NSCalendarDate, frame clock and frame rates, simulation ticks, and simulation time.
keywords: time, clock, timestamp, tick, simulation, frame, framerate, interpolation, mulle-time, nsdate, nscalendardate, absolutetime, relativetime, calendartime, deterministic
---
<!-- keywords: time, clock, timestamp, tick, simulation, frame, framerate, interpolation, mulle-time, nsdate, nscalendardate, absolutetime, relativetime, calendartime, deterministic -->
# time

`UIGame` adds a *logical* clock (ticks) on top of several *physical* clocks.
This note maps all of them, so you can pick the right one and avoid mixing
epochs or units.

Use it when you are unsure whether a value is a point in time, a duration, a
frame period, or a simulation step.

## Ask two questions first

1. **Point in time or duration?** A timestamp ("when did this happen") is not
   the same as an interval ("how long did this take").
2. **Who advances it?** A wall/OS clock advances on its own. The simulation
   clock only advances when `UIGame` steps it.

There are four independent origins in play:

| Origin | Epoch / start | Advances by | Type |
| --- | --- | --- | --- |
| Calendar clock | 1970-01-01 GMT (Unix) | wall clock, can jump | `mulle_calendartime_t`, `mulle_timeinterval_t` |
| Cocoa reference date | 2001-01-01 GMT | wall clock, can jump | `NSDate` internals (`NSTimeInterval`) |
| Monotonic clock | system boot | real elapsed time, never goes backwards | `mulle_absolutetime_t` |
| Simulation clock | `tick == 0` after reset | `UIGame` stepping only | `uint64_t` tick + `double` seconds |

Never do arithmetic across origins (for example `mulle_absolutetime_t` minus
`mulle_calendartime_t`). The compiler will not stop you because most of them
are the same underlying `double`.

## mulle-time

All mulle time types are `double` seconds (`mulle_timeinterval_t`). The names
describe what the number *means*, not a distinct binary representation.

### `mulle_timeinterval_t`

- The base type: `typedef double mulle_timeinterval_t;`.
- Helpers live in `mulle-time/mulle-timetype.h`:
  `mulle_timeinterval_add`, `mulle_timeinterval_subtract`,
  `mulle_timeinterval_mod`, `mulle_timeinterval_quantize`,
  `mulle_timeinterval_is_finite`.
- `mulle_timeinterval_quantize( value, rate)` snaps a value to the nearest
  multiple of `rate` (ties round up). It is useful for frame quantization.
- `mulle_timeinterval_mod` is a floor-based modulus returning `[0, m)`, so it
  is friendlier than `fmod` for animation phases.

### `mulle_calendartime_t`

- Human/calendar time: seconds since the **Unix epoch** (1970-01-01 GMT).
- `mulle_calendartime_now()` uses `mulle_timeinterval_now()`.
- Backed by `CLOCK_REALTIME` on POSIX. It **jumps** when the system clock is
  adjusted (NTP, manual change, DST is a display concern, not the epoch).
- Arithmetic rules (from `mulle-calendartime.h`):
  - `calendartime - calendartime = relativetime`
  - `calendartime + relativetime = calendartime`
  - `calendartime + calendartime` is invalid.
- Never mix it with `mulle_absolutetime_t` in arithmetic.

### `mulle_absolutetime_t`

- Monotonic timestamp: seconds since **system boot** (`CLOCK_MONOTONIC` on
  POSIX), not since 1970.
- `mulle_absolutetime_now()` calls `mulle_timeinterval_now_monotonic()`.
- "Monotonic while the process runs." It excludes suspend on typical POSIX
  systems; do not use it as elapsed wall-clock time across suspend/resume.
- This is what `CGFrameInfo.now`, `UIApplication timestamp`, input timestamps,
  and frame statistics use.
- Arithmetic rules mirror calendartime:
  - `absolutetime - absolutetime = relativetime`
  - `absolutetime + relativetime = absolutetime`
  - `absolutetime + absolutetime` is invalid.

### `mulle_relativetime_t`

- A duration: seconds, no origin.
- `mulle_relativetime_now()` returns elapsed seconds since the program was
  loaded. Treat it as a monotonic reading, but the type itself means
  "duration".
- Use it for timeouts, sleeps, repeat intervals, delays, and `frameRate`
  values.
- `mulle_relativetime_sleep()` sleeps relative to now.
- Arithmetic: `relativetime +/- relativetime = relativetime`, and
  `relativetime + absolutetime = absolutetime`.

### Integer OS forms

- `struct timespec` (seconds + nanoseconds) and `struct timeval` (seconds +
  microseconds) are the integer forms used by OS APIs.
- Helpers in `mulle-time/mulle-timespec.h`:
  - `timespec_make_with_relativetime( seconds)` (also
    `mulle_relativetime_get_timespec()` as a deprecated alias)
  - `mulle_relativetime_make_with_timespec( ts)`
  - `timespec_add`, `timespec_sub`, `timespec_compare`
  - `timeval_add`, `timeval_sub`, `timeval_compare` in `mulle-timeval.h`
- All helpers assume canonical inputs: `tv_nsec` in `[0, 1e9)`, `tv_usec` in
  `[0, 1e6)`.

### Failure policy

The clocks return `0.0` when the system clock call fails. `0.0` is also a
plausible real reading (Unix epoch, boot time, or process start), so a failure
is **not distinguishable at the call site**. Do not use a `0.0` reading as
proof that a clock is broken.

## `NSDate`, `NSTimeInterval`, `NSCalendarDate`

mulle-objc Foundation uses the mulle-time types underneath, but with the
Cocoa conventions on top.

Source of truth: `MulleObjCTimeFoundation/src/NSDate.{h,m}`,
`NSTimeInterval.h`, and `_MulleObjCDateSubclasses.{h,m}`.

### `NSTimeInterval`

- `typedef mulle_calendartime_t NSTimeInterval;` in
  `MulleObjCTimeFoundation/src/NSTimeInterval.h`. It is the same `double`
  seconds.
- The typedef names a calendar type, but Foundation uses the value both as a
  duration (Apple's meaning) and, inside `NSDate`, as an offset from the Cocoa
  reference date. The type does not protect you from mixing the two.
- `NSTimeIntervalSince1970` is `978307200.0`, the offset between the Unix
  epoch (1970) and the Cocoa reference date (2001-01-01 GMT).
- `_NSDistantFuture` / `_NSDistantPast` are compatibility sentinels.

### `NSDate`

- A class cluster. The public class is `NSDate`; concrete instances are
  created by private subclasses.
- Internally an `NSDate` stores an `NSTimeInterval` relative to the **Cocoa
  reference date, 2001-01-01 GMT**, not 1970.
- Accessors translate:
  - `-timeIntervalSinceReferenceDate` is the raw stored value.
  - `-timeIntervalSince1970` adds `978307200.0`.
  - `+timeIntervalSince1970` (class method) reads the current calendar clock.
  - `+date` / `-init` capture "now".
- Construction helpers subtract the offset:
  - `+dateWithTimeIntervalSince1970:` subtracts `NSTimeIntervalSince1970`.
  - `+dateWithTimeIntervalSinceReferenceDate:` takes the Cocoa value directly.
- `distantFuture` / `distantPast` are compatibility values.
- Use `NSDate` when you need sub-second precision, comparison, or a calendar
  timestamp that survives timezone changes.

### `NSCalendarDate`

Source: `MulleObjCCalendarFoundation/src/NSCalendarDate.{h,m}` and
`_MulleObjCConcreteCalendarDate.{h,m}` (it is moving out of
`MulleObjCStandardFoundation/src/Date/`).

- A subclass of `NSDate` that stores **human calendar fields** (year, month,
  day, hour, minute, second, timezone) in a `struct mulle_mini_tm` plus an
  `NSTimeZone`.
- Integer-based: it does **not** represent fractions of a second. If you need
  sub-second precision, use `NSDate`.
- It always has an `NSTimeZone`.
- Equality is two-level: two calendar dates with the same point in time but
  different timezones are equal as `NSDate` but not equal as
  `NSCalendarDate`. See `isEqualToCalendarDate:`.
- Use `NSDate` for intervals and simulation-adjacent timestamps; use
  `NSCalendarDate` for calendars, wall-clock displays, and timezone-aware
  fields.
- `NSDate(NSCalendarDate)` adds `-calendarDateWithTimeZone:` and the
  deprecated `-dateWithCalendarFormat:timeZone:`.

Quick conversion:

```c
/* Unix epoch <-> Cocoa reference date */
unix_seconds  = cocoa_seconds + 978307200.0;
cocoa_seconds = unix_seconds  - 978307200.0;
```

## Frames

A frame is a *presentation* event. It is not a simulation tick: the renderer
may draw the same tick zero or more times.

### `struct CGFrameInfo`

Defined in `mulle-frame/CGFrame.h`. Relevant fields:

```c
struct CGFrameInfo
{
   struct CGWindowInfo        window;
   struct CGPixelRect         viewportFrame;
   float                      alpha;            // render/layer alpha
   mulle_absolutetime_t       now;              // frame clock, not necessarily wall clock
   mulle_relativetime_t       refreshRate;      // screen refresh, NOT desired frame rate
   mulle_relativetime_t       frameRate;        // desired presentation cadence
   uintptr_t                  debuggingFlags;
};
```

- `now` comes from `UIPureWindow -frameClockTime`, which returns
  `[UIApplication timestamp]` when an application exists. That timestamp is
  normally `mulle_absolutetime_now()`, but it is the **simulated** timestamp
  during fast-forward/capture. So in game code use `frameInfo->now`, never
  `mulle_absolutetime_now()`, when determinism matters.
- `alpha` is **render/layer alpha**. It is not `interpolationAlpha`.
- `refreshRate` is the display's swap cadence.
- `frameRate` is the cadence the window asks for.

### `frameRate` is a period, not a frequency

Despite the name, the `frameRate` value used by `UIPureWindow`, `UIWindow`,
`CGFrameInfo`, and `UIGame` is normally **seconds per frame** (a period).
`UIWindowFrameRateUTF8String()` prints `1.0 / frameRate` as Hz, and
`-frameRateHz` / `-setFrameRateHz:` are the explicit FPS accessors.

Special values (`MulleUIApplication/UIWindowTypes.h`):

| Constant | Value | Meaning |
| --- | --- | --- |
| `UIWindowFrameRateUnsynced` | `0.0` | render as fast as possible |
| `UIWindowFrameRateAsync` | `INFINITY` | wait for an event |
| `UIWindowFrameRateSynced` | `-INFINITY` | follow the monitor refresh rate |

Watch the naming when crossing layers: the `...Hz` accessors convert, the
plain ones do not. If you only remember one rule: decide whether your value is
a period or a frequency, and put "Hz" in the variable name for the latter.

### Frame clock and fast-forward

- `-[UIPureWindow frameClockTime]` is the single source for
  `CGFrameInfo.now`.
- `-[UIApplication timestamp]` returns `mulle_absolutetime_now()` normally, or
  `_simulatedTimestamp` when `isTimeSimulated` is `YES`.
- `-setTimeSimulated:`, `-setSimulatedTimestamp:`, and `-advanceTimeBy:` drive
  simulated application time. Timers and invocations see the same clock.
- `-[UIPureWindow advanceUnpacedByFrames:]` runs frames unsynced while
  advancing the application clock by one frame duration each and suppressing
  presentation. `-captureTick:toPath:` uses this to render one frame at a
  requested simulation time.
- `CGContext` exposes `-numberOfFrames` (render count) and
  `-secondsSinceFirstRender` (wall-clock based). Neither is a simulation tick;
  do not use them for game logic.
- The older `CGContextGetLinearAnimationFactor()` /
  `CGContextGetBackAndForthAnimationFactor()` are render-frame based. Use the
  tick/time variants in `CGContext(Simulation)` for deterministic animation.

## Ticks and simulation time

`UIGame` owns the authoritative logical clock. `CGSimulationInfo` only
describes it to drawing code.

```c
struct CGSimulationInfo
{
   uint64_t   tick;
   double     time;
   double     step;
   double     interpolationAlpha;
};
```

- `tick` is a monotonic step counter, starting at `0` after
  `-resetSimulation`.
- `step` (`simulationStep`) is the fixed duration of one tick in seconds.
  Default `1.0 / 60.0`.
- `time` is derived, not measured: `time = tick * step`.
- `interpolationAlpha` is the leftover fraction of a step
  (`accumulator / step`, clamped to `[0, 1]`). Use it to blend between tick
  `N` and `N+1` when drawing.
- The game owns the struct. `CGContext(Simulation)` stores a **borrowed**
  pointer to it, valid only for the current render. Do not cache it.

### Stepping

- `-advanceWithTime:(mulle_absolutetime_t) now` accumulates real time
  (`frameInfo->now`) and runs whole steps:
  - the first call only records `_lastTime` and does not step;
  - it runs at most `maxCatchUpSteps` steps (default `8`);
  - if the budget is exceeded, the accumulator is reduced with `fmod` and the
    remaining time is dropped, not carried forward;
  - `interpolationAlpha = accumulator / step`, clamped to `[0, 1]`.
- `-advanceTicks:` steps exactly N ticks, then resets the accumulator, alpha,
  and `_lastTime`.
- `-advanceToTick:` returns `NO` for a tick in the past.
- Inside `-stepOnce`:
  1. `_simulationTime` is set to `_tick * _simulationStep`;
  2. replay events for `_tick` are dispatched;
  3. `-updateAtTick:` is called with that tick;
  4. `_tick++`, and `_simulationTime` is advanced to the next tick boundary.
- `updateAtTick:` must advance game state by `[self simulationStep]` and must
  not read wall-clock time.
- `-resetGame` must not reset the tick counter. `-reset` resets both gameplay
  and the simulation clock.

### Reading it while drawing

Inside `-drawInContext:` use the `CGContext(Simulation)` accessors:

```objc
uint64_t   tick  = [context mulleuiSimulationTick];
double     time  = [context mulleuiSimulationTime];
double     step  = [context mulleuiSimulationStep];
double     alpha = [context mulleuiInterpolationAlpha];
CGFloat    phase = [context mulleuiAnimationFactorForTickDuration:60];
CGFloat    blink = [context mulleuiAnimationFactorForTimeDuration:0.5];
```

- `mulleuiAnimationFactorForTickDuration:` returns
  `(tick % ticks) / ticks` in `[0, 1)`; `0.0` when `ticks == 0`.
- `mulleuiAnimationFactorForTimeDuration:` returns
  `fmod(time, seconds) / seconds` with negative offsets wrapped back into
  range; `0.0` when `seconds <= 0.0`.
- `usesSimulationClock` (default `YES` for `UIGame`) tells the render side
  whether to prefer this clock over wall time. It is copied onto the context
  by `-attachSimulationInfoToContext:`.

### Replay and capture

- Replay must be tick-stamped. `UIGame` calls `-dispatchEventsForTick:` and
  rejects seconds-based scripts.
- `-captureTick:toPath:` steps deterministically to the requested tick,
  aligns the application's simulated timestamp with `simulationTime`, renders
  one unpaced frame with `renderOnly = YES`, and writes the PNG.
- `renderOnly` prevents `-displayWithContext:` from advancing the simulation a
  second time during a capture.

## Decision guide

| You need... | Use |
| --- | --- |
| Real-world calendar timestamp | `NSDate`, `mulle_calendartime_now()`, `mulle_timeinterval_now()` |
| Human calendar fields / timezone | `NSCalendarDate`, `NSTimeZone` |
| A duration, timeout, delay, sleep | `mulle_relativetime_t`, `double` seconds, `NSTimeInterval` |
| Monotonic elapsed time in this process | `mulle_absolutetime_t` / `UIApplication timestamp` |
| Per-frame clock in a render callback | `CGFrameInfo.now` (simulation-aware) |
| Presentation cadence in FPS | `frameRateHz` / `setFrameRateHz:` |
| Display hardware cadence | `CGFrameInfo.refreshRate` |
| Game rules and state changes | `tick` + `simulationStep` |
| Smooth drawing between ticks | `interpolationAlpha` |
| Repeating animation | `mulleuiAnimationFactorForTickDuration:` / `...ForTimeDuration:` |
| Deterministic tests and screenshots | `advanceTicks:`, `advanceToTick:`, `captureTick:toPath:` |

## Rules of thumb

- Game logic never reads wall-clock time. Advance by `simulationStep` per
  tick.
- Drawing reads `CGSimulationInfo`; it never advances it.
- Do not cache `CGSimulationInfo *`; it is borrowed for one render.
- Do not mix `mulle_absolutetime_t` and `mulle_calendartime_t` in arithmetic.
- Remember that `NSDate` stores seconds since **2001**, not 1970, even though
  `mulle_calendartime_t` is Unix-based.
- Remember that `frameRate` is usually a period; use `...Hz` accessors when
  you mean FPS.
- Under fast-forward or capture, read `frameInfo->now` (the application clock),
  not `mulle_absolutetime_now()`.

## Related notes

- `mulle-ui-game/coder` — the `UIGame` loop, hooks, replay and capture.
- `mulle-ui-game/coder/quirks` — stepping edge cases and pointer lifetime.
- `mulle-ui-event-replay/coder` — tick-stamped replay scripts.
- `mulle-ui-pure-window/coder` — frame clock, frame statistics and scheduling.
- `MulleObjCTimeFoundation/src` — `NSDate`, `NSTimeInterval`, `NSTimer`.
- `MulleObjCCalendarFoundation/src` — `NSCalendar`, `NSDateComponents`, and
  `NSCalendarDate`.
