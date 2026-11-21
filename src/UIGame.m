//
//  UIGame.m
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
#import "UIGame.h"

#import "import-private.h"

#import "CGContext+Simulation.h"

#import <MulleUIApplication/UIApplication.h>
#import <MulleUIApplication/UIEventPlayer.h>
#import <MulleUIPureWindow/UIPureWindow+Frame.h>
#import <MulleUIPureWindow/UIPureWindow+OneFrame.h>
#import <MulleUIWindow/UIWindow+Render.h>

#include <math.h>


@interface UIGame( Private)

- (void) updateSimulationInfo;
- (void) stepOnce;

@end


UIWindowDisplayBits
   UIGameDisplay( UIPureWindow *window,
                  id <UIGraphicsContext> context,
                  struct CGFrameInfo *frameInfo,
                  UIWindowDisplayBits displayBits)
{
   UIGame   *game;

   game = [window userInfo];
   if( ! game || ! [game isKindOfClass:[UIGame class]])
      return( displayBits);

   return( [game displayWithContext:context
                         frameInfo:frameInfo
                        displayBits:displayBits]);
}


@implementation UIGame

+ (instancetype) gameWithWindow:(UIWindow *) window
{
   return( [[[self alloc] initWithWindow:window] autorelease]);
}


- (instancetype) initWithWindow:(UIWindow *) window
{
   self = [super init];
   if( self)
   {
      _window             = window;
      _simulationStep     = 1.0 / 60.0;
      _maxCatchUpSteps    = 8;
      _usesSimulationClock = YES;

      [self resetSimulation];

      [window setFrameCallback:UIGameDisplay];
      [window setUserInfo:self];
   }
   return( self);
}


- (void) dealloc
{
   [self stopReplay];
   [super dealloc];
}


- (UIWindow *) window
{
   return( _window);
}


- (uint64_t) tick
{
   return( _tick);
}


- (double) simulationTime
{
   return( _simulationTime);
}


- (double) simulationStep
{
   return( _simulationStep);
}


- (void) setSimulationStep:(double) step
{
   if( step <= 0.0)
      return;

   _simulationStep = step;
   _simulationTime = (double) _tick * _simulationStep;
   [self updateSimulationInfo];
}


- (double) interpolationAlpha
{
   return( _interpolationAlpha);
}


- (BOOL) usesSimulationClock
{
   return( _usesSimulationClock);
}


- (void) setUsesSimulationClock:(BOOL) flag
{
   _usesSimulationClock = flag;
}


- (NSUInteger) maxCatchUpSteps
{
   return( _maxCatchUpSteps);
}


- (void) setMaxCatchUpSteps:(NSUInteger) steps
{
   if( ! steps)
      return;

   _maxCatchUpSteps = steps;
}


- (BOOL) isRenderOnly
{
   return( _renderOnly);
}


- (BOOL) isReplaying
{
   return( _replaying);
}


- (CGSimulationInfo *) simulationInfo
{
   return( &_simulationInfo);
}


- (void) setupGame
{
}


- (void) updateAtTick:(uint64_t) tick
{
}


- (void) drawInContext:(CGContext *) context
{
}


- (UIWindowDisplayBits) displayBits
{
   return( UIWindowDisplayNeedsRedraw
          | UIWindowDisplayNeedsLayout
          | UIWindowDisplayNeedsMouseEvent);
}


- (void) resetSimulation
{
   _tick               = 0;
   _accumulator        = 0.0;
   _simulationTime     = 0.0;
   _interpolationAlpha = 0.0;
   _lastTime           = 0.0;

   [self updateSimulationInfo];
}


- (void) resetGame
{
}


- (void) reset
{
   [self resetSimulation];
   [self resetGame];
}


- (void) updateSimulationInfo
{
   _simulationInfo.tick               = _tick;
   _simulationInfo.time               = _simulationTime;
   _simulationInfo.step               = _simulationStep;
   _simulationInfo.interpolationAlpha = _interpolationAlpha;
}


- (void) stepOnce
{
   _simulationTime = (double) _tick * _simulationStep;
   [self updateSimulationInfo];

   if( _eventPlayer)
   {
      [_eventPlayer dispatchEventsForTick:_tick];
      if( ! [_eventPlayer isPlaying])
      {
         _replaying = NO;
         [_eventPlayer release];
         _eventPlayer = nil;
      }
   }

   [self updateAtTick:_tick];

   _tick++;
   _simulationTime = (double) _tick * _simulationStep;
   [self updateSimulationInfo];
}


- (void) advanceWithTime:(mulle_absolutetime_t) now
{
   double        elapsed;
   NSUInteger    steps;

   if( ! _lastTime)
   {
      _lastTime = now;
      [self updateSimulationInfo];
      return;
   }

   elapsed   = now - _lastTime;
   _lastTime = now;
   if( elapsed < 0.0)
      elapsed = 0.0;

   if( _simulationStep <= 0.0)
   {
      _interpolationAlpha = 0.0;
      [self updateSimulationInfo];
      return;
   }

   _accumulator += elapsed;
   steps         = 0;

   while( _accumulator >= _simulationStep)
   {
      if( steps >= _maxCatchUpSteps)
      {
         _accumulator = fmod( _accumulator, _simulationStep);
         break;
      }

      [self stepOnce];
      _accumulator -= _simulationStep;
      steps++;
   }

   _interpolationAlpha = _accumulator / _simulationStep;
   if( _interpolationAlpha < 0.0)
      _interpolationAlpha = 0.0;
   if( _interpolationAlpha > 1.0)
      _interpolationAlpha = 1.0;

   [self updateSimulationInfo];
}


- (void) advanceTicks:(uint64_t) ticks
{
   while( ticks--)
      [self stepOnce];

   _accumulator        = 0.0;
   _interpolationAlpha = 0.0;
   _lastTime           = 0.0;

   [self updateSimulationInfo];
}


- (BOOL) advanceToTick:(uint64_t) tick
{
   if( tick < _tick)
      return( NO);

   [self advanceTicks:tick - _tick];
   return( YES);
}


- (BOOL) startReplayWithUTF8String:(char *) script
{
   UIEventPlayer   *player;

   [self stopReplay];

   player = [UIEventPlayer instance];
   if( ! [player loadScriptWithUTF8String:script])
      return( NO);

   if( ! [player usesTickTimeline])
   {
      mulle_fprintf( stderr, "UIGame replay requires a tick-stamped script\n");
      return( NO);
   }

   _eventPlayer = [player retain];
   _replaying   = YES;
   [player startPlayback];
   return( YES);
}


- (BOOL) startReplayWithContentsOfFile:(char *) path
{
   UIEventPlayer   *player;

   [self stopReplay];

   player = [UIEventPlayer instance];
   if( ! [player loadScriptWithContentsOfFile:path])
      return( NO);

   if( ! [player usesTickTimeline])
   {
      mulle_fprintf( stderr, "UIGame replay requires a tick-stamped script\n");
      return( NO);
   }

   _eventPlayer = [player retain];
   _replaying   = YES;
   [player startPlayback];
   return( YES);
}


- (void) stopReplay
{
   if( _eventPlayer)
   {
      [_eventPlayer stopPlayback];
      [_eventPlayer release];
      _eventPlayer = nil;
   }

   _replaying = NO;
}


- (void) attachSimulationInfoToContext:(CGContext *) context
{
   if( ! context)
      return;

   [context mulleuiSetSimulationInfo:&_simulationInfo];
   [context setMulleuiUsesSimulationClock:_usesSimulationClock];
}


- (UIWindowDisplayBits) displayWithContext:(id <UIGraphicsContext>) context
                                 frameInfo:(struct CGFrameInfo *) frameInfo
                                displayBits:(UIWindowDisplayBits) displayBits
{
   CGContext   *cgContext;

   cgContext = (CGContext *) context;

   if( ! _renderOnly)
      [self advanceWithTime:frameInfo->now];

   [self attachSimulationInfoToContext:cgContext];

   displayBits |= [self displayBits];
   displayBits  = UIWindowDefaultRenderViews( _window,
                                              context,
                                              frameInfo,
                                              displayBits);
   [context reset];
   [self drawInContext:cgContext];

   return( displayBits);
}


- (BOOL) captureTick:(uint64_t) tick
              toPath:(char *) path
{
   UIApplication           *app;
   mulle_relativetime_t    frameRate;
   mulle_relativetime_t    frameStep;

   if( ! _window)
      return( NO);

   if( ! [self advanceToTick:tick])
      return( NO);

   // The unpaced render uses the application clock for animations. Feed it
   // the requested simulation time so the same tick renders identically on
   // every run. advanceUnpacedByFrames: adds one frame step before rendering,
   // so subtract that step here.
   frameRate = [_window frameRate];
   if( frameRate <= 0.0)
      frameRate = 60.0;
   frameStep = 1.0 / frameRate;

   app = [UIApplication sharedInstance];
   [app setSimulatedTimestamp:_simulationTime - frameStep];

   _renderOnly = YES;
   [_window advanceUnpacedByFrames:1];
   _renderOnly = NO;

   return( [_window writeScreenshotToPNGUTF8String:path]);
}

@end
