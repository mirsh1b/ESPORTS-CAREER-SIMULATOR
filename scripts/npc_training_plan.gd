extends RefCounted
# Small, person-owned learning diary; no forecasts from invented round data.
const DMCoach = preload("res://scripts/dm_career.gd")
const MOTIVATION_MEMO_DAYS := 4
const MOTIVATION_MEMO_IDS := 4096
static var _motivation_days: Dictionary = {}
const _EMPTY_READ: Dictionary={}
static func _roll(id: String,salt: String,count: int) -> int:
	var x := (id+"/"+salt).hash() & 0xffffffff
	x = ((x ^ (x >> 16))*0x45d9f3b) & 0xffffffff
	x = ((x ^ (x >> 16))*0x45d9f3b) & 0xffffffff
	return posmod(x ^ (x >> 16),count)

static func state(p: Dictionary) -> Dictionary:
	var raw: Variant=p.get("adaptive_training")
	var s: Dictionary=raw if raw is Dictionary else {}
	if not s.get("matches") is Array: s["matches"] = []
	if not s.get("plan") is Dictionary: s["plan"] = {}
	p["adaptive_training"] = s
	return s

static func current(p: Dictionary,day: int) -> Dictionary:
	var raw: Variant=p.get("adaptive_training")
	var s: Dictionary=raw if raw is Dictionary else _EMPTY_READ
	var plan: Variant=s.get("plan")
	var v: Dictionary=plan if plan is Dictionary else _EMPTY_READ
	return v if day>=int(v.get("start",999999)) and day<int(v.get("until",0)) else {}

static func observe(p: Dictionary,entry: Dictionary,day: int) -> void:
	if day<1 or not entry.has("rating") or not entry.has("won") or int(entry.get("rounds",0))<12: return
	var s := state(p)
	var rows: Array = s["matches"]
	var raw_recent: Variant=s.get("recent_matches")
	var raw_ids: Variant=s.get("match_ids")
	var build_recent:=not raw_recent is Array
	var build_ids:=not raw_ids is Dictionary
	var recent: Array=[] if build_recent else raw_recent
	var seen: Dictionary={} if build_ids else raw_ids
	# A compact save can retain the recent window but omit the lifetime
	# index. Restore its exact insertion order without replaying observations.
	if build_ids and not build_recent and rows.size()>=32 and ClassDB.class_exists(&"NRNativeCoreV1") and ClassDB.class_has_method(&"NRNativeCoreV1",&"faceit_training_ids_v1"):
		var rebuilt: Variant=ClassDB.class_call_static(&"NRNativeCoreV1",&"faceit_training_ids_v1",rows)
		if rebuilt is Dictionary:
			seen=rebuilt
			s["match_ids"]=seen
			build_ids=false
	# Rebuild legacy indexes in a single pass in original history order.
	if build_recent or build_ids:
		for previous in rows:
			if not previous is Dictionary: continue
			if build_recent:
				var played:=int(previous.get("day",0))
				if played>=day-29 and played<=day: recent.append(previous)
			if build_ids:
				var id:=str(previous.get("id",""))
				if not id.is_empty() and id!="0": seen[id]=true
		if build_ids: s["match_ids"]=seen
	var match_id := str(entry.get("profile_match_id",""))
	if not match_id.is_empty() and match_id!="0" and seen.has(match_id): return
	var match_row: Dictionary={"id":match_id,"day":day,"won":bool(entry["won"]),"rating":float(entry["rating"]),"k":int(entry.get("kills",0)),"d":int(entry.get("deaths",0)),"ow":int(entry.get("opening_win",0)),"ol":int(entry.get("opening_loss",0)),"opening_known":entry.has("opening_win") and entry.has("opening_loss")}
	# Both windows and a pending save can retain this settled observation.
	# The arrays remain private and mutable, the nine scalar fields are final.
	match_row.make_read_only()
	rows.append(match_row)
	recent.append(match_row)
	if not build_recent:
		for i in range(recent.size()-2,-1,-1):
			var played:=int(recent[i].get("day",0))
			if played<day-29 or played>day: recent.remove_at(i)
	s["recent_matches"]=recent
	if str(p.get("id",""))=="you": DMCoach.observe(p,entry,day)
	if not match_id.is_empty() and match_id!="0": seen[match_id]=true
	s["new_matches"] = int(s.get("new_matches",0))+1
	if rows.size()<5 or day<int(s.get("next_review",0)) or int(s["new_matches"])<5: return
	# Collect the exact same tail even for an unsorted legacy diary, then
	# restore chronology before summing ratings in floating-point order.
	var recent_window: Array=[]
	for i in range(recent.size()-1,-1,-1):
		var row: Dictionary=recent[i]
		if int(row["day"])>=day-21:
			recent_window.append(row)
			if recent_window.size()==8: break
	if recent_window.size()<5: return
	recent_window.reverse()
	var losses := 0
	var rating := 0.0
	var ow := 0
	var ol := 0
	for r in recent_window:
		losses += int(not r["won"])
		rating += float(r["rating"])
		if bool(r["opening_known"]):
			ow += int(r["ow"])
			ol += int(r["ol"])
	var streak := 0
	for i in range(recent_window.size()-1,-1,-1):
		if bool(recent_window[i]["won"]): break
		streak += 1
	var focus := ""
	var reason := ""
	if ow+ol>=8 and float(ow)/float(ow+ol)<=0.40 and ol>=5:
		focus = "OPENING"
		reason = "OPENING_LOSSES"
	elif rating/recent_window.size()<0.90 and (streak>=5 or losses*5>=recent_window.size()*3):
		focus = "MECHANICS"
		reason = "LOW_RATING"
	s["next_review"] = day+7
	s["new_matches"] = 0
	if not focus.is_empty():
		s["plan"] = {"focus":focus,"reason":reason,"start":day+1,"until":day+8,"sample":recent_window.size(),"losses":losses,"streak":streak,"rating":rating/recent_window.size(),"opening_win":ow,"opening_loss":ol,"minutes":0}
	else:
		s["plan"] = {}

# Some people are diligent, others lose interest during a difficult month.
# The same individual/date always makes the same choice; no UI re-rolls.
static var native_motivation_enabled := ClassDB.class_exists(&"NRNativeCoreV1") and ClassDB.class_has_method(&"NRNativeCoreV1",&"compute")

static func _motivation_base(id: String,day: int) -> float:
	if native_motivation_enabled and day>=1 and day<=10000000:
		var value = ClassDB.class_call_static(&"NRNativeCoreV1",&"compute",2,PackedFloat64Array([day,id.hash(),0]))
		if value is PackedFloat64Array and value.size()==1: return value[0]
	var phase := floori(float(day+_roll(id,"routine-offset",28))/28.0)
	var base := 0.85+float(_roll(id,"discipline",31))/100.0
	if _roll(id,"routine/%d"%phase,100)<8:
		base *= 0.30
	return base

static func motivation(p: Dictionary,day: int) -> float:
	var id := str(p.get("id",""))
	var base: float
	# Only the pure identity/date term is memoized. Read the actual training
	# plan below on every call; never freeze recovery, practice or progression.
	if OS.get_thread_caller_id()==OS.get_main_thread_id():
		if not _motivation_days.has(day):
			if _motivation_days.size()>=MOTIVATION_MEMO_DAYS: _motivation_days.clear()
			_motivation_days[day] = {}
		var bucket: Dictionary = _motivation_days[day]
		if bucket.has(id):
			base = float(bucket[id])
		else:
			if bucket.size()>=MOTIVATION_MEMO_IDS: bucket.clear()
			base = _motivation_base(id,day)
			bucket[id] = base
	else:
		base = _motivation_base(id,day)
	if not current(p,day).is_empty():
		base *= 1.35 if base>=0.65 else 1.05
	return clampf(base,0.20,1.55)

static func practice(p: Dictionary,day: int,minutes: int,dm: bool = false) -> void:
	if minutes<=0: return
	var s := state(p)
	s["last_practice"] = maxi(int(s.get("last_practice",0)),day)
	var condition: Dictionary = p.get("condition",{})
	condition["practice_rust"] = maxf(0.0,float(condition.get("practice_rust",0.0))-float(minutes)*0.035)
	p["condition"] = condition
	if dm:
		var active := current(p,day)
		if not active.is_empty(): active["minutes"] = int(active.get("minutes",0))+minutes

static func daily(p: Dictionary,day: int) -> void:
	var s := state(p)
	if day<=int(s.get("last_day",0)): return
	if not s.has("last_practice"): s["last_practice"] = day
	s["last_day"] = day
	# Missing deliberate practice for two weeks affects readiness, not permanent
	# OVR. Actual sessions restore it; actual match results drive club choices.
	if day-int(s["last_practice"])>=14:
		var condition: Dictionary = p.get("condition",{})
		condition["practice_rust"] = minf(4.0,float(condition.get("practice_rust",0.0))+0.12)
		p["condition"] = condition

static func club(p: Dictionary) -> String:
	return str(p.get("career_life",{}).get("club",""))

# One prospective public warm-up day per club per 35-day block, not a
# guaranteed meeting. Admission still needs individual availability and space.
static func camp_day(tag: String,day: int) -> bool:
	return not tag.is_empty() and posmod(day-1,35)==_roll(tag,"camp/%d"%floori(float(day-1)/35.0),35)

static func camp_map(tag: String,day: int) -> int:
	return _roll(tag,"camp-map/%d"%day,3)

static func camp_member(p: Dictionary,day: int) -> bool:
	return camp_day(club(p),day) and _roll(str(p.get("id","")),"camp-attend/%d"%day,100)<65
