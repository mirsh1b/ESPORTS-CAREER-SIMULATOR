## Phase-coherent hinge and hand choreography. Curves are pure functions of
## elapsed time: no tween, interpolation pass, or render-rate-specific delays.
extends RefCounted

const OPEN_DURATION:=1.65
const CLOSE_DURATION:=1.28
const SPRING_START:=.084
const SPRING_STOP:=.58

static func quintic(x:float)->float:
	var u:=clampf(x,0.,1.)
	return u*u*u*(10.+u*(6.*u-15.))

static func span(a:float,b:float,t:float)->float:
	return quintic((t-a)/(b-a))

## C2 across the pull, steady coast, and brake. At the ends velocity and
## acceleration are zero. The initial ramp takes up slack without a second
## peak in the angular speed, then the weight of the panel carries the arc.
static func glide(a:float,b:float,t:float,ramp:float=.29,brake:float=.36)->float:
	var x:=clampf((t-a)/(b-a),0.,1.)
	if x<=0. or x>=1.:
		return x
	var speed:=1./(1.-.5*(ramp+brake))
	if x<ramp:
		var u:=x/ramp
		return ramp*speed*u*u*u*(1.-.5*u)
	if x>1.-brake:
		var u:=(1.-x)/brake
		return 1.-brake*speed*u*u*u*(1.-.5*u)
	return speed*(x-.5*ramp)

static func aperture(opening:bool,t:float)->float:
	# Hand finishes loading the shaft before the magnet releases it.
	# Closing is held through the last turn, rather than released early.
	return glide(.461,1.313,t,.282,.431) if opening else 1.-glide(.319,1.003,t,.381,.534)

static func spring(t:float)->float:
	return 1.-span(SPRING_START,SPRING_STOP,t)

## reach / curl / thumb opposition / turn into the loaded grip
static func gesture(opening:bool,t:float)->Vector4:
	if opening:
		return Vector4(
			glide(.0,.349,t,.24,.455)*(1.-glide(1.423,OPEN_DURATION,t,.311,.486)),
			span(.326,.434,t)*(1.-span(1.331,1.432,t)),
			span(.401,.455,t)*(1.-span(1.316,1.403,t)),
			span(.331,.508,t)*(1.-span(1.315,1.464,t)))
	return Vector4(
		glide(.0,.268,t,.256,.458)*(1.-glide(1.074,CLOSE_DURATION,t,.239,.417)),
		span(.242,.299,t)*(1.-span(1.009,1.094,t)),
		span(.277,.313,t)*(1.-span(1.002,1.065,t)),
		span(.204,.345,t)*(1.-span(.991,1.106,t)))
