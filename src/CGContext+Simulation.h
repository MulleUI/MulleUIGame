//
//  CGContext+Simulation.h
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

#import <MulleCG/CGContext.h>


//
// Game-side simulation information for a CGContext.
//
// The context stores a pointer to a CGSimulationInfo owned by the game. The
// pointer must stay valid for the duration of the render. UIGame keeps the
// struct in its instance and updates it before drawing.
//
@interface CGContext( Simulation)

// Dynamic property storage. CGContext is a MulleObject, so this is backed by
// MulleDynamicObject's per-instance storage.
@property( dynamic, assign) void   *mulleuiSimulationInfoPointer;
@property( dynamic, assign) BOOL    mulleuiUsesSimulationClock;

- (void) mulleuiSetSimulationInfo:(CGSimulationInfo *) info;
- (CGSimulationInfo *) mulleuiSimulationInfo;

- (uint64_t) mulleuiSimulationTick;
- (double) mulleuiSimulationTime;
- (double) mulleuiSimulationStep;
- (double) mulleuiInterpolationAlpha;

- (CGFloat) mulleuiAnimationFactorForTickDuration:(uint64_t) ticks;
- (CGFloat) mulleuiAnimationFactorForTimeDuration:(double) seconds;

@end
