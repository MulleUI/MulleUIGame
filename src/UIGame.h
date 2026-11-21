//
//  UIGame.h
//  MulleUIGame
//
//  Copyright (c) 2026 Nat! - Mulle kybernetiK.
//  All rights reserved.
//
//  Redistribution and use in source and binary forms, with or without
//  modification, are permitted provided that the following conditions are met:
//
//  Redistributions of source code must retain the above copyright notice, this
//  list of conditions and the following disclaimer.
//
//  Redistributions in binary form must reproduce the above copyright notice,
//  this list of conditions and the following disclaimer in the documentation
//  and/or other materials provided with the distribution.
//
//  Neither the name of Mulle kybernetiK nor the names of its contributors
//  may be used to endorse or promote products derived from this software
//  without specific prior written permission.
//
//  THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
//  AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
//  IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE
//  ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE
//  LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR
//  CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF
//  SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS
//  INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN
//  CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE)
//  ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE
//  POSSIBILITY OF SUCH DAMAGE.
//
#import "import.h"

#import "CGSimulationInfo.h"

@class CGContext;
@class UIEventPlayer;

struct CGFrameInfo;


@interface UIGame : MulleObject
{
   UIWindow               *_window;
   UIEventPlayer          *_eventPlayer;
   CGSimulationInfo        _simulationInfo;
   mulle_absolutetime_t    _lastTime;
   double                  _accumulator;
   double                  _simulationStep;
   double                  _simulationTime;
   double                  _interpolationAlpha;
   uint64_t                _tick;
   NSUInteger              _maxCatchUpSteps;
   BOOL                    _renderOnly;
   BOOL                    _usesSimulationClock;
   BOOL                    _replaying;
}

+ (instancetype) gameWithWindow:(UIWindow *) window;
- (instancetype) initWithWindow:(UIWindow *) window;

- (UIWindow *) window;

- (uint64_t) tick;
- (double) simulationTime;
- (double) simulationStep;
- (void) setSimulationStep:(double) step;
- (double) interpolationAlpha;
- (BOOL) usesSimulationClock;
- (void) setUsesSimulationClock:(BOOL) flag;
- (NSUInteger) maxCatchUpSteps;
- (void) setMaxCatchUpSteps:(NSUInteger) steps;
- (BOOL) isRenderOnly;
- (BOOL) isReplaying;
- (CGSimulationInfo *) simulationInfo;

- (void) setupGame;
- (void) updateAtTick:(uint64_t) tick;
- (void) drawInContext:(CGContext *) context;
- (UIWindowDisplayBits) displayBits;

- (void) resetSimulation;
- (void) resetGame;
- (void) reset;

- (void) advanceWithTime:(mulle_absolutetime_t) now;
- (void) advanceTicks:(uint64_t) ticks;
- (BOOL) advanceToTick:(uint64_t) tick;

- (BOOL) startReplayWithUTF8String:(char *) script;
- (BOOL) startReplayWithContentsOfFile:(char *) path;
- (void) stopReplay;

- (void) attachSimulationInfoToContext:(CGContext *) context;
- (UIWindowDisplayBits) displayWithContext:(id <UIGraphicsContext>) context
                                 frameInfo:(struct CGFrameInfo *) frameInfo
                                displayBits:(UIWindowDisplayBits) displayBits;
- (BOOL) captureTick:(uint64_t) tick
              toPath:(char *) path;

@end


UIWindowDisplayBits
   UIGameDisplay( UIPureWindow *window,
                  id <UIGraphicsContext> context,
                  struct CGFrameInfo *frameInfo,
                  UIWindowDisplayBits displayBits);
