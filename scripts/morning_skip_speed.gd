extends RefCounted

const MAXIMUM := 0.0 # Sentinel: no artificial pacing delay, not a numeric multiplier.
const SPEEDS := [1.0,3.0,MAXIMUM]
const STEP_INTERVAL := 0.05

# Short calendar segments arrive in bursts around the 15-minute roster
# refresh. Measure a whole window, not the cost of the last segment.
const DISPLAY_WINDOW := 15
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
		var rate := clampf(1000000.0*minutes/maxi(1,now_usec-_sample_usec),6.0,60.0)
		_minutes_per_second=rate if _minutes_per_second==0.0 else lerpf(_minutes_per_second,rate,0.5)
	_sample_stamp=stamp
	_sample_usec=now_usec


func frame_step(shown: float, committed: int, delta: float, speed: float, finishing: bool = false) -> float:
	if delta<=0.0: return shown
	# Once the target is settled, use each remaining frame of the final
	# world/UI update. There is no next batch to spread these minutes over.
	var next := float(committed) if finishing else display_step(shown,committed,delta,speed,_minutes_per_second)
	# Cap the result after catch-up, including the first frame after a stall.
	# Only coalesce minutes if the renderer falls two entire windows behind.
	return maxf(committed-2*DISPLAY_WINDOW,minf(next,shown+1.0))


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
