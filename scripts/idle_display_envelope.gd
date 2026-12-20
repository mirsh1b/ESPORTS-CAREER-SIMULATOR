extends RefCounted
## Ordinary running-clock paint only, for both finite multipliers and MAX.
const RUNNING_STEP_LIMIT := 4
const DAY_MINUTES := 1440

# Keep at most two ordinary batches in the smoothing queue. Beyond
# that threshold next_paint catches up without exceeding its step limit.
const MAX_QUEUE := 6
const MAX_SPACING_US := 100000

static func max_spacing(regular_us: int,window_us: int,before_window: bool,pending: int,batch: int,window: int) -> int:
	# Observations are per game minute. A costlier roster step warrants
	# saving a few already earned minutes during the earlier quick steps.
	var expected:=maxi(regular_us,window_us if window_us>0 else 3*regular_us)
	if before_window:
		return clampi(roundi(float(expected)*batch/(clampi(pending,1,MAX_QUEUE)+1)),1,MAX_SPACING_US)
	var mean:=regular_us+roundi(float(expected-regular_us)*batch/window)
	# Save at most one extra batch before the last commit of the cycle.
	var ceiling:=roundi(float(regular_us)*(window-batch)/maxi(1,window-MAX_QUEUE))
	return clampi(mini(mean,ceiling),1,MAX_SPACING_US)

static func accept_commit(shown: int,confirmed: int) -> int:
	# Preserve an existing painted stamp through a forward authority handoff.
	# A genuinely fresh cursor starts at truth, and a real rebase cannot lead it.
	return confirmed if shown<0 else mini(shown,confirmed)

static func next_paint(shown: int,confirmed: int,nominal_batch: int,eager: bool=false) -> int:
	var pending := confirmed-shown
	if pending<=0: return mini(shown,confirmed)
	# Old coalescing allowed pending-batch to grow without bound. Keep short
	# progress exactly the same and never consume a full burst in one update.
	var step := mini(pending,RUNNING_STEP_LIMIT) if eager else clampi(pending-nominal_batch,1,RUNNING_STEP_LIMIT)
	var to_midnight := DAY_MINUTES-posmod(shown,DAY_MINUTES)
	return shown+mini(step,mini(pending,to_midnight))
