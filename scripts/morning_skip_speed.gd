extends RefCounted

const MAXIMUM := 0.0 # Sentinel: no artificial pacing delay, not a numeric multiplier.
const SPEEDS := [1.0,3.0,MAXIMUM]
const STEP_INTERVAL := 0.05

# Short calendar segments arrive in bursts around the 15-minute roster
# refresh. Measure a whole window, not the cost of the last segment.
const DISPLAY_WINDOW := 15
# A normal burst rolls through individual minutes. A backed-up display can
# catch up in small strides, but a 15-minute commit is not a 15-minute jump.
const MAX_VISIBLE_STEP := 4
const MAX_SATURATED_STEP := 8
const MINUTES_PER_DAY := 1440
var _sample_stamp := -1
var _sample_usec := 0
var _minutes_per_second := 0.0


static func caption(speed: float) -> String:
	return "×MAX" if speed==MAXIMUM else "×%d"%int(speed)


static func wait_seconds(speed: float, pacing_scale: float, elapsed_usec: int) -> float:
	if speed==MAXIMUM: return 0.0
	var safe_speed := speed if speed in SPEEDS else 1.0
	var interval := STEP_INTERVAL * maxf(0.05,pacing_scale) / safe_speed
	return maxf(0.0,interval-float(maxi(0,elapsed_usec))/1000000.0)


func observe(stamp: int, now_usec: int) -> void:
	if _sample_stamp>=0:
		var minutes := stamp-_sample_stamp
		if minutes<DISPLAY_WINDOW: return
		# Bound each sample before averaging so one very fast burst (or a
		# slow midnight) cannot dominate the rest of the skip.
		var rate := clampf(1000000.0*minutes/maxi(1,now_usec-_sample_usec),6.0,360.0)
		_minutes_per_second=rate if _minutes_per_second==0.0 else lerpf(_minutes_per_second,rate,0.5)
	_sample_stamp=stamp
	_sample_usec=now_usec


func frame_step(shown: float, committed: int, delta: float, speed: float, finishing: bool = false) -> float:
	var limit := float(committed)
	var current := minf(shown,limit)
	if delta<=0.0 or not is_finite(delta) or current>=limit: return current
	# Don't pull the cursor forward to a moving backlog floor: each new
	# 15-minute settled window would move the digits by another 15 minutes.
	# Most running frames use one to four minutes. There is one extra bound
	# for a badly saturated MAX renderer; this trades small measured strides
	# for a shorter final snap instead of accumulating several whole hours.
	var lag := limit-current
	var stride := clampf(1.0+floorf((lag-DISPLAY_WINDOW)/5.0),1.0,float(MAX_VISIBLE_STEP))
	if speed==MAXIMUM and lag>3*DISPLAY_WINDOW:
		stride=minf(float(MAX_SATURATED_STEP),MAX_VISIBLE_STEP+ceilf((lag-3*DISPLAY_WINDOW)/12.0))
	var next := limit if finishing else display_step(current,committed,delta,speed,_minutes_per_second)
	next=minf(next,current+stride)
	# Crossing a floating-point precision boundary can round current+stride
	# up to the following integer. Bound what the player actually reads too.
	var first_unpaintable := float(floori(current)+int(stride)+1)
	if next>=first_unpaintable: next=first_unpaintable-1.0
	# If catching up over midnight, actually show 00:00 on the real new day.
	# An explicit terminal snap is handled by the owner after settlement.
	var midnight := float((floori(current/MINUTES_PER_DAY)+1)*MINUTES_PER_DAY)
	return minf(next,midnight)

func toward_arrival(shown: float, committed: int, delta: float, speed: float, target: int) -> float:
	# Spread the last already-settled minutes over the frames that are still
	# available. At MAX, don't save an old visual debt for the ready redraw.
	# This is a more eager rendering of the past, not a prediction of 08:00
	# and not a post-settlement wait. The same per-frame cap still applies.
	var near_max_arrival := speed==MAXIMUM and committed>=target-2*DISPLAY_WINDOW
	return frame_step(shown,committed,delta,speed,committed>=target or near_max_arrival)

static func _initial_rate(speed: float) -> float:
	if speed==MAXIMUM: return 30.0
	return 24.0 if speed==3.0 else 15.0


static func display_step(shown: float, committed: int, delta: float, speed: float, measured_rate: float = 0.0) -> float:
	var target := float(committed)
	if shown>=target: return target
	if delta<=0.0: return shown
	var rate := measured_rate if measured_rate>0.0 else _initial_rate(speed)
	# Speed up when a new batch arrives before the previous one was drawn.
	var catch_up := maxf(1.0,(target-shown)/DISPLAY_WINDOW)
	return minf(target,shown+rate*delta*catch_up)
