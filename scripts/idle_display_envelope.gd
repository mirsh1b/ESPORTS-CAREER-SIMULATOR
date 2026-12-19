extends RefCounted
## Ordinary running-clock paint only, for both finite multipliers and MAX.
const RUNNING_STEP_LIMIT := 4
const DAY_MINUTES := 1440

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
