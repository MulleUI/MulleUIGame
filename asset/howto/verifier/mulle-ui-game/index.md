---
date: 2026-11-12
updated: 2026-11-17
role: verifier
topic: mulle-ui-game
member: index
summary: `UIGame` verification: confirm ticks advance, captures reproduce, and the window frame callback still owns the game.
keywords: game, uigame, simulation, tick, capture, screenshot, replay, cgcontext, cgsimulationinfo, frame-callback, uipurewindow, bitmapimage, audio, sound, mulle-audio, audio-dump, wav, debugging, repro
---
<!-- keywords: game, uigame, simulation, tick, capture, screenshot, replay, cgcontext, cgsimulationinfo, frame-callback, uipurewindow, bitmapimage, audio, sound, mulle-audio, audio-dump, wav, debugging, repro -->
# mulle-ui-game

`UIGame` verification: confirm ticks advance, captures reproduce, and the window frame callback still owns the game.

Use this when user game code runs but does not progress, draws the wrong simulation state, produces a non-reproducible screenshot, or ignores replayed input. This repository is deliberately small and adds no tracing variables or debug-only classes, so the verifier delta is the deterministic stepping/capture API plus the window/context debug flags inherited from MulleUIOS.

## Understand first

```bash
mulle-sde api cat class UIGame
mulle-sde api cat category CGContext+Simulation
mulle-sde api cat class UIPureWindow
mulle-sde code search UIGameDisplay
mulle-sde code search captureTick
mulle-sde code search bitmapImageClass
```

## Local references

- `src/UIGame.h`, `src/UIGame.m` — tick loop, frame callback, replay, capture
- `src/CGSimulationInfo.h` — per-frame simulation snapshot
- `src/CGContext+Simulation.h` — read-only simulation getters on `CGContext`
- `src/UIPureWindow+UIImage.h`, `src/UIPureWindow+UIImage.m` — `+bitmapImageClass` used by screenshot dumps
- `src/MulleUIGame.h`, `src/MulleUIGame.m` — empty umbrella stub, no diagnostics
- `README.md` — build/install only

There is no `demo/` or `test/` directory here. Verify user code against these headers and the shared runtime howtos, not against a local demo.

## Main local verification surfaces

| Symptom | Start here | Confirm with |
| --- | --- | --- |
| Loop runs but game never advances | `UIGameDisplay`, `[window userInfo]` | `userInfo` must be a `UIGame`; otherwise the callback returns `displayBits` unchanged |
| First presented frame shows no progress | `-advanceWithTime:` | The first call only records `_lastTime` and returns |
| `drawInContext:` reads wrong or stale tick | `mulleuiSimulationInfoPointer` | Compare `[game simulationInfo]` with the context getters in the same render |
| Need a reproducible frame | `-captureTick:toPath:` | Same tick produces the same PNG across runs |
| Capture returns `NO` | `-captureTick:toPath:` | Requires a window and `-advanceToTick:` must not see a past tick |
| Capture differs run to run | `-setUsesSimulationClock:`, `-captureTick:toPath:` | Animation must follow the simulation clock, not wall-clock time |
| Replayed input has no effect | `-startReplayWithUTF8String:`, `-startReplayWithContentsOfFile:` | Step ticks and check `-isReplaying` and `[game tick]` |
| Screenshot/PNG dump is skipped | `+[UIPureWindow bitmapImageClass]` | Must return `[UIBitmapImage class]` |
| Blank or wrong draw order inside the game | `CGContextDebuggingFlags` | Draw-call tracing from the context layer |
| Sound is a claim you cannot back up | see "Verifying audio" below | A non-silent WAV from the real run |

## Verifying audio

A game can build, play sound, and never crash while producing silence — the
one claim source-reading cannot settle. Capture the engine's mixed output and
check it for non-silence. `UIGame` itself ships no audio; this requires the game
to use `MulleAudio` (as the ball game does).

Fastest, no code change — dump the live mixer during a real run:

```bash
MULLE_AUDIO_DUMP=/tmp/game.wav MULLE_AUDIO_DUMP_DURATION=5.0 \
    mulle-sde run --timeout 20 -- --replay
```

`MULLE_AUDIO_DUMP` starts recording when the audio engine is created and flushes
on shutdown; `MULLE_AUDIO_DUMP_DURATION` caps the length. The path is printed to
stderr. Then assert non-silence (peak above a floor), which fails the build on
silence:

```bash
sox /tmp/game.wav -n stat 2>&1 | awk '/Maximum amplitude/{ if ($3+0 > 0.001) print "NON-SILENT"; else { print "SILENT"; exit 1 } }'
# or: ffmpeg -i /tmp/game.wav -af volumedetect -f null - 2>&1 | grep max_volume
```

Locate *when* sound occurs to correlate it with the replay script:

```bash
for s in 0 1 2; do echo -n "t=$s "; sox /tmp/game.wav -n trim $s 0.5 stat 2>&1 | grep -i 'maximum ampl'; done
```

What this proves: the run produced non-silent mixed audio, and roughly when.
What it does **not** prove: that a specific sound fired on a specific tick.
`MULLE_AUDIO_DUMP` records the live engine in real time; `--selftest` never
enters the run loop (it drives ticks directly and returns), so the audio
callback never feeds the recording — you get a silent, header-only WAV. Use
`--replay` or a live run, not `--selftest`, for the dump.

Tick-precise proof ("shot plays at tick 60") needs the game to render audio
offline and step it by frames between ticks: create the engine with
`[MulleAudio offlineAudioWithChannels:sampleRateHz:]` (note: `[MulleAudio
instance]` is a fresh instance each call, so the game itself must pass the
offline one to its sound owner), call `-advanceTicks:1`, then
`-[MulleAudioEngine readPCMFrames:frameCount:]` for `sampleRate/60` frames, and
assert the samples after the firing tick are non-silent while others are not.
That is a small test in the game, not a runner flag.

## Local verifier delta

- This repo has no local `MULLE_*` trace switches and no debug-only classes/categories. Start from return values and the deterministic stepping/capture API.
- The inherited window flags still reach a game because `UIGame` installs `UIGameDisplay` as the window frame callback. Useful bits: `0x04000000` draw-call tracing, `0x08000000` frame dump to PNG, `0x80000000` abort on event overflow (`src/UIPureWindow+DebugPrivate.h`).
- `CGContextBase` reads `CGContextDebuggingFlags` and falls back to `UIDebuggingFlags`; use this to trace the game's own drawing.
- Set these before process start; the window samples them in `+initialize`. Use the runner define, not a compile-time define:

```bash
mulle-sde -DUIWindowDebuggingFlags=0x08000000 run --mulleui-frames 30
mulle-sde -DCFLAGS="-DDEBUG" craft
```

- Do not use `-D` to pass compiler defines; use `-DCFLAGS` for those.

## What to check first

- Confirm the callback ownership before touching game logic: a non-game `userInfo` silently disables `UIGameDisplay`.
- Confirm the base hooks are actually overridden. `-setupGame`, `-updateAtTick:`, `-drawInContext:`, and `-resetGame` are empty in `UIGame`.
- Confirm ticks with `[game tick]` and `[game simulationTime]`, not with a draw counter. The first `-advanceWithTime:` does not step.
- Isolate logic from rendering with `-advanceTicks:` / `-advanceToTick:`; both bypass the wall-clock accumulator.
- Isolate rendering with `-captureTick:toPath:`. It advances to the tick, aligns the simulated timestamp with that tick, and renders one unpaced `renderOnly` frame without stepping again.
- Do not cache the `CGSimulationInfo *` from a context past the current `drawInContext:`; it points at the game's live struct.
- Replay keeps one retained `UIEventPlayer` per game. Starting a new replay stops and releases the previous one; playback completion and `-stopReplay` detach the player. Seconds-based scripts are rejected.

## Verify and report

```bash
mulle-sde check
mulle-sde craft
```

When reporting a user-code bug, state the tick, `simulationStep`, `maxCatchUpSteps`, `usesSimulationClock`, whether it reproduces with `-advanceTicks:` (logic) and `-captureTick:toPath:` (render), and whether the window's `userInfo` is still the game. Deeper tick and capture quirks are in `mulle-sde howto cat mulle-ui-game/debugger`; frame dumping lives in `mulle-sde howto cat mulle-ui-pure-window/debugger`.
