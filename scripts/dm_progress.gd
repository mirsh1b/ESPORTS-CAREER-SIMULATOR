extends RefCounted
# Compact, career-wide analytics. No simulation or progression modifiers.
const SessionClock = preload("res://scripts/dm_session_clock.gd")
const DAYS := 90
const DURATIONS := [0,15,30,45,60,90]
const COUNTERS := ["sessions","minutes","k","d","hs","combat_minutes"]
const MATCH_COUNTERS := ["matches","wins","k","d","opening_win","opening_loss","rating","fatigue","bonus"]

static func target_reached(session: Dictionary) -> bool:
	var target := int(session.get("target_minutes",0))
	return target>0 and target in DURATIONS and int(session.get("minutes",0))>=target

static func empty_day() -> Dictionary:
	return {"sessions":0,"minutes":0,"k":0,"d":0,"hs":0,"combat_minutes":0,"gain":{}}

static func _add_day(total: Dictionary,source: Dictionary) -> void:
	for key in COUNTERS:
		total[key]=int(total.get(key,0))+maxi(0,int(source.get(key,0)))
	var gains: Variant=source.get("gain",{})
	if gains is Dictionary:
		for key in gains:
			total["gain"][key]=float(total["gain"].get(key,0.0))+maxf(0.0,float(gains[key]))

static func _add_session(days: Dictionary,session: Dictionary) -> void:
	var day := int(session.get("day",0))
	if day<1 or (int(session.get("minutes",0))<=0 and int(session.get("elapsed_ticks",0))<=0): return
	var key := str(day)
	var total: Dictionary=days.get(key,empty_day())
	var measured := session.duplicate(false)
	measured["sessions"]=1
	SessionClock.account(total,session)
	_add_day(total,measured)
	days[key]=total

static func _prune(days: Dictionary,day: int) -> void:
	for key in days.keys():
		if not str(key).is_valid_int() or int(key)<maxi(1,day-DAYS+1) or int(key)>day or not days[key] is Dictionary:
			days.erase(key)

static func ledger(s: Dictionary,day: int) -> Dictionary:
	if not s.get("progress_days") is Dictionary:
		var days := {}
		var oldest := day
		var count := 0
		for entry in s.get("history",[]):
			if not entry is Dictionary or int(entry.get("day",0))<1 or (int(entry.get("minutes",0))<=0 and int(entry.get("elapsed_ticks",0))<=0): continue
			_add_session(days,entry)
			oldest=mini(oldest,int(entry["day"]))
			count+=1
		var lifetime: Variant=s.get("personal",{})
		var complete: bool=lifetime is Dictionary and lifetime.has("sessions") and int(lifetime["sessions"])==count
		# The oldest retained date can be partial when history was capped at 20.
		# Retain measured rows, but never claim full coverage for that day.
		s["progress_since"]=1 if complete else (mini(day,oldest+1) if count>=20 else oldest)
		s["progress_days"]=days
	var rows: Dictionary=s["progress_days"]
	_prune(rows,day)
	return rows

static func record_session(s: Dictionary,session: Dictionary,day: int) -> void:
	var rows := ledger(s,day)
	_add_session(rows,session)
	_prune(rows,day)

static func period(s: Dictionary,day: int,length: int) -> Dictionary:
	var rows := ledger(s,day)
	var start := maxi(1,day-clampi(length,1,DAYS)+1)
	var total := empty_day()
	var points := []
	var since := clampi(int(s.get("progress_since",day)),1,day)
	var archive := SessionClock.retained(s.get("history",[]),true)
	for d in range(start,day+1):
		var entry: Dictionary=rows.get(str(d),empty_day())
		var recorded := int(entry.get("sessions",0))>0
		if recorded:
			entry = SessionClock.with_retained(entry,archive.get(str(d),{}))
			_add_day(total,entry)
			for field in ["clock_visits","clock_tail_ticks"]:
				total[field] = int(total.get(field,0))+int(entry.get(field,0))
		var point := entry.duplicate(false)
		point["day"]=d
		point["known"]=d>=since or recorded
		points.append(point)
	return {"start":start,"since":since,"partial":start<since,"total":total,"points":points}

static func empty_match() -> Dictionary:
	return {"matches":0,"wins":0,"k":0,"d":0,"opening_win":0,"opening_loss":0,"rating":0.0,"fatigue":0.0,"bonus":0.0}

static func record_faceit(c: Dictionary,result: Dictionary) -> void:
	# Called only by the accepted FACEIT settlement, including the planner.
	# The scoreboard contains the exact warm-up bonus frozen by the engine.
	var player := {}
	for row in result.get("scoreboard",[]):
		if row is Dictionary and str(row.get("id",""))=="you":
			player=row
			break
	if player.is_empty() or not player.has("dm_warmup") or result.get("rounds",[]).is_empty(): return
	var day := int(c.get("day",1))
	var s: Dictionary=c.get("cybershoke",{}) if c.get("cybershoke",{}) is Dictionary else {}
	c["cybershoke"]=s
	if not s.get("faceit_progress_days") is Dictionary:
		s["faceit_progress_days"]={}
		s["faceit_progress_since"]=day
	var days: Dictionary=s["faceit_progress_days"]
	_prune(days,day)
	var bucket: Dictionary=days.get(str(day),{})
	var bonus := maxf(0.0,float(player["dm_warmup"]))
	var group := "warm" if bonus>0.0 else "none"
	var total: Dictionary=bucket.get(group,empty_match())
	total["matches"]=int(total["matches"])+1
	total["wins"]=int(total["wins"])+int(bool(result.get("won",false)))
	for pair in [["k","kills"],["d","deaths"],["opening_win","opening_win"],["opening_loss","opening_loss"]]:
		total[pair[0]]=int(total[pair[0]])+maxi(0,int(player.get(pair[1],0)))
	total["rating"]=float(total["rating"])+float(result.get("player_rating",0.0))
	total["fatigue"]=float(total["fatigue"])+float(player.get("fatigue",0.0))
	total["bonus"]=float(total["bonus"])+bonus
	bucket[group]=total
	days[str(day)]=bucket

static func faceit_period(s: Dictionary,day: int,length: int) -> Dictionary:
	var out := {"warm":empty_match(),"none":empty_match(),"since":int(s.get("faceit_progress_since",day))}
	var days: Variant=s.get("faceit_progress_days",{})
	if not days is Dictionary: return out
	for d in range(maxi(1,day-clampi(length,1,DAYS)+1),day+1):
		var bucket: Variant=days.get(str(d),{})
		if not bucket is Dictionary: continue
		for group in ["warm","none"]:
			var entry: Variant=bucket.get(group,{})
			if not entry is Dictionary: continue
			for key in MATCH_COUNTERS:
				out[group][key]=float(out[group][key])+float(entry.get(key,0))
	return out
