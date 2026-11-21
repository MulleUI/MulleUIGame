//
//  CGContext+Simulation.m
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
#import "CGContext+Simulation.h"

#import "import-private.h"

#include <math.h>


@implementation CGContext( Simulation)

@dynamic mulleuiSimulationInfoPointer;
@dynamic mulleuiUsesSimulationClock;


- (void) mulleuiSetSimulationInfo:(CGSimulationInfo *) info
{
   [self setMulleuiSimulationInfoPointer:(void *) info];
}


- (CGSimulationInfo *) mulleuiSimulationInfo
{
   return( (CGSimulationInfo *) [self mulleuiSimulationInfoPointer]);
}


- (uint64_t) mulleuiSimulationTick
{
   CGSimulationInfo   *info;

   info = [self mulleuiSimulationInfo];
   return( info ? info->tick : 0);
}


- (double) mulleuiSimulationTime
{
   CGSimulationInfo   *info;

   info = [self mulleuiSimulationInfo];
   return( info ? info->time : 0.0);
}


- (double) mulleuiSimulationStep
{
   CGSimulationInfo   *info;

   info = [self mulleuiSimulationInfo];
   return( info ? info->step : 0.0);
}


- (double) mulleuiInterpolationAlpha
{
   CGSimulationInfo   *info;

   info = [self mulleuiSimulationInfo];
   return( info ? info->interpolationAlpha : 0.0);
}


- (CGFloat) mulleuiAnimationFactorForTickDuration:(uint64_t) ticks
{
   CGSimulationInfo   *info;
   uint64_t            offset;

   info = [self mulleuiSimulationInfo];
   if( ! info || ! ticks)
      return( 0.0);

   offset = info->tick % ticks;
   return( (CGFloat) ((double) offset / (double) ticks));
}


- (CGFloat) mulleuiAnimationFactorForTimeDuration:(double) seconds
{
   CGSimulationInfo   *info;
   double              offset;

   info = [self mulleuiSimulationInfo];
   if( ! info || seconds <= 0.0)
      return( 0.0);

   offset = fmod( info->time, seconds);
   if( offset < 0.0)
      offset += seconds;

   return( (CGFloat) (offset / seconds));
}

@end
