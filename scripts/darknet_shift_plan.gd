extends RefCounted
# Schedule only within both workers' ordinary online windows. No extra maps.
const STEP := 15
const MINUTES := 90
const MAX_MINUTES := 150

static func slots(today: Vector2i, yesterday: Vector2i, day: int) -> Array:
	var result: Array=[]
	for minute in range(0,1440,STEP):
		var available:=day>1 and yesterday.x>yesterday.y and minute<yesterday.y
		if today.x>today.y:
			available=available or minute>=today.x or (day==1 and minute<today.y)
		else:
			available=available or (minute>=today.x and minute<today.y)
		if available: result.append(minute)
	return result

# Merge overnight carry with today's window and subtract known commitments.
# Intervals are half-open, and a shift may not use elapsed time.
static func windows(today: Vector2i,yesterday: Vector2i,day: int,from_minute: int=0,blocks: Array=[]) -> Array:
	var result: Array=[]
	var carry:=yesterday.y if day>1 and yesterday.x>yesterday.y else (today.y if day==1 and today.x>today.y else 0)
	var end:=1440 if today.x>today.y else today.y
	if carry>0: result.append(Vector2i(0,carry))
	if end>today.x:
		if not result.is_empty() and int(result[-1].y)>=today.x:
			result[-1]=Vector2i(0,maxi(carry,end))
		else: result.append(Vector2i(today.x,end))
	var clipped: Array=[]
	for span in result:
		var low:=maxi(int(span.x),clampi(from_minute,0,1440))
		if low<int(span.y): clipped.append(Vector2i(low,int(span.y)))
	for block in blocks:
		var next: Array=[]
		for span in clipped:
			var low:=int(span.x)
			var high:=int(span.y)
			var left:=maxi(low,int(block.x))
			var right:=mini(high,int(block.y))
			if left>=right: next.append(span)
			else:
				if low<left: next.append(Vector2i(low,left))
				if right<high: next.append(Vector2i(right,high))
		clipped=next
	return clipped

static func slots_in_windows(ranges: Array) -> Array:
	var result: Array=[]
	for span in ranges:
		var start:=ceili(float(span.x)/STEP)*STEP
		for minute in range(start,int(span.y)-STEP+1,STEP):
			result.append(minute)
	return result

# The caller supplies the sorted, half-open spans from windows(). Snap
# inward to the same full 15-minute slots as slots_in_windows(), and join
# only contiguous slots. Do not materialize a slot array or an availability
# dictionary for a solo forecast. Paired and live scheduling still use slots.
static func map_capacity_in_windows(ranges: Array,budget: int=540) -> int:
	var cap:=floori(float(maxi(0,budget))/MINUTES)
	if cap==0: return 0
	var maps:=0
	var run_start:=0
	var run_end:=0
	for span: Vector2i in ranges:
		var first:=ceili(float(maxi(0,span.x))/STEP)*STEP
		var end:=floori(float(mini(1440,span.y))/STEP)*STEP
		if end<=first: continue
		if first>run_end:
			maps+=floori(float(run_end-run_start)/MINUTES)
			if maps>=cap: return cap
			run_start=first
		run_end=maxi(run_end,end)
	return mini(cap,maps+floori(float(run_end-run_start)/MINUTES))

static func choose(token: String,day: int,lead: Array,partner: Array=[],paired: bool=false,not_before: int=0) -> Dictionary:
	var other: Dictionary={}
	if paired:
		for minute in partner: other[int(minute)]=true
	var available: Dictionary={}
	for minute in lead:
		if int(minute)>=not_before and (not paired or other.has(int(minute))): available[int(minute)]=true
	var options: Array=[]
	for minute in range(0,1440,STEP):
		var duration:=0
		while duration<MAX_MINUTES and available.has(minute+duration): duration+=STEP
		if duration>=MINUTES: options.append({"day":day,"start":minute,"end":minute+duration})
	if options.is_empty(): return {"day":day,"start":-1,"end":-1}
	var offset:=posmod(hash(token+"/shift/"+str(day)),options.size())
	return options[offset]

# Allocate multiple non-overlapping work windows, preferring longer contiguous
# slots over fragmented time. The ordinary queue enforces all live constraints.
static func intensive(token: String,day: int,lead: Array,partner: Array=[],paired: bool=false,not_before: int=0,budget: int=360) -> Dictionary:
	var other: Dictionary={}
	for minute in partner: other[int(minute)]=true
	var available: Dictionary={}
	for minute in lead:
		if int(minute)>=not_before and (not paired or other.has(int(minute))): available[int(minute)]=true
	var runs: Array=[]
	var cursor:=0
	while cursor<1440:
		if not available.has(cursor):
			cursor+=STEP
			continue
		var start:=cursor
		while cursor<1440 and available.has(cursor): cursor+=STEP
		if cursor-start>=MINUTES: runs.append(Vector2i(start,cursor))
	runs.sort_custom(func(a,b):
		var length_a: int=a.y-a.x
		var length_b: int=b.y-b.x
		return length_a>length_b if length_a!=length_b else a.x<b.x)
	var windows: Array=[]
	var remaining:=clampi(budget,MINUTES,540)
	var planned:=0
	var allocations: Array=[]
	# Allocate complete sessions first, then use spare minutes as slack.
	# Two 200-minute windows and a 100-minute window can fit five maps;
	# spending the first 400 minutes in two windows would leave only four.
	for run in runs:
		if remaining<MINUTES: break
		var duration:=floori(float(mini(remaining,int(run.y)-int(run.x)))/MINUTES)*MINUTES
		if duration<MINUTES: continue
		allocations.append({"run":run,"duration":duration})
		remaining-=duration
	for item in allocations:
		var run: Vector2i=item["run"]
		var duration:=int(item["duration"])
		var extra:=floori(float(mini(remaining,run.y-run.x-duration))/STEP)*STEP
		duration+=extra
		remaining-=extra
		var choices:=floori(float(run.y-run.x-duration)/STEP)+1
		var start:=run.x+STEP*posmod(hash(token+"/intensive/"+str(day)+"/"+str(run.x)),choices)
		windows.append({"start":start,"end":start+duration})
		planned+=duration
	windows.sort_custom(func(a,b):return int(a["start"])<int(b["start"]))
	return {"day":day,"start":int(windows[0]["start"]) if not windows.is_empty() else -1,"end":int(windows[-1]["end"]) if not windows.is_empty() else -1,"windows":windows,"planned_minutes":planned}

# Count complete 90-minute sessions in contiguous 15-minute slots. Fragmented
# time cannot become a match merely by adding unrelated pieces of free time.
static func map_capacity(lead: Array,partner: Array=[],paired: bool=false,budget: int=540) -> int:
	var other: Dictionary={}
	for minute in partner: other[int(minute)]=true
	var available: Dictionary={}
	for minute in lead:
		if int(minute)>=0 and int(minute)<1440 and (not paired or other.has(int(minute))): available[int(minute)]=true
	var run:=0
	var maps:=0
	for minute in range(0,1440,STEP):
		if available.has(minute):
			run+=STEP
			if run>=MINUTES:
				maps+=1
				run=0
		else: run=0
	return mini(maps,floori(float(maxi(0,budget))/MINUTES))

# JSON restores numbers as floats. Accept integral clock values only; an
# invalid saved window must never crash the queue or authorize paid work.
static func _clock(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and floor(float(value))==float(value) and float(value)>=0.0 and float(value)<=1440.0

static func _valid_windows(shift: Dictionary,day: int) -> Array:
	var date: Variant=shift.get("day")
	if not (date is int or date is float) or not is_finite(float(date)) or float(date)!=float(day) or day<1: return []
	var windows: Variant=shift.get("windows",[{"start":shift.get("start"),"end":shift.get("end")}])
	if not windows is Array: return []
	var result: Array=[]
	for window in windows:
		if not window is Dictionary or not _clock(window.get("start")) or not _clock(window.get("end")): continue
		var start:=int(window["start"])
		var end:=int(window["end"])
		if end-start>=MINUTES: result.append(Vector2i(start,end))
	return result

static func inside(shift: Dictionary,day: int,minute: int) -> bool:
	if minute<0 or minute>=1440: return false
	for span in _valid_windows(shift,day):
		if minute>=span.x and minute<span.y: return true
	return false

# Identical validity rules in the timed queue and daily background batches.
static func has_session(shift: Dictionary,day: int) -> bool:
	return not _valid_windows(shift,day).is_empty()
