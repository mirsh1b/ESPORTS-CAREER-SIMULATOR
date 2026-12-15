extends RefCounted

const Pro = preload("res://scripts/pro_stats.gd")
const DM = preload("res://scripts/cybershoke.gd")
const Period = preload("res://scripts/dm_period_view.gd")
const Aim = preload("res://scripts/aim_hub.gd")
const Daily = preload("res://scripts/mode_daily_stats.gd")

# All public statistics are keyed by visible identity. Never resolve a smurf
# to its hidden owner, or mix FACEIT account numbers into independent modes.
static func accessible(p: Dictionary) -> bool:
	return not p.is_empty() and not bool(p.get("is_alias",false)) and not str(p.get("id","")).begins_with("npc_alt_")

static func professional(c: Dictionary,id: String,days: int = 0) -> Dictionary:
	var played := Pro.player_maps(Pro.filtered(c,days),id)
	return {"summary":Pro.player_summary(played),"matches":played}

static func _dm_total(rows: Array) -> Dictionary:
	var total := {"windows":rows.size(),"minutes":rows.size()*DM.WINDOW,"k":0,"d":0,"hs":0}
	for r in rows:
		total["k"] += int(r[5])
		total["d"] += int(r[6])
		total["hs"] += int(r[7])
	return total

static func _dm_live(s: Dictionary,id: String) -> Dictionary:
	var servers: Variant=s.get("servers")
	if not servers is Array: return {}
	for index in mini(servers.size(),DM.MAPS.size()):
		var server: Variant=servers[index]
		if not server is Dictionary or not server.get("rows") is Array: continue
		for member in server["rows"]:
			if not member is Dictionary or member.get("id")!=id: continue
			var published: Dictionary=member.duplicate(false)
			published["map"]=DM.MAPS[index]
			return published
	return {}

static func deathmatch(c: Dictionary,id: String,days: int = 0) -> Dictionary:
	var s: Dictionary=c["cybershoke"] if c.get("cybershoke") is Dictionary else {}
	var arena: Dictionary=s["arena_records"] if s.get("arena_records") is Dictionary else {}
	var day := maxi(1,int(c.get("day",1)))
	var first := maxi(1,day-days+1) if days>0 else 1
	var windows := Period.windows(s,id,first,day)
	var arena_recent := Period.windows(arena,id,first,day)
	arena_recent.reverse()
	var recent := windows.duplicate()
	recent.reverse()
	var live := _dm_live(s,id)
	var by_weapon := {}
	var coverage := {"incomplete":false,"clockless":{},"retained":false,"pending":false}
	if days<=0:
		var lifetime := Period.lifetime(s,id,coverage)
		var cumulative := id!="you" and not lifetime.is_empty()
		if cumulative:
			var breakdown: Variant=lifetime.get("weapons")
			if breakdown is Dictionary:
				for weapon in DM.WEAPONS:
					if not breakdown.get(weapon) is Dictionary: continue
					var row: Dictionary=breakdown[weapon]
					if not Period.present(row): continue
					if Period.count(row,"minutes")<=0: coverage["clockless"][weapon]=true
					by_weapon[weapon]=row
		else:
			for weapon in DM.WEAPONS:
				var subset := windows.filter(func(r: Array) -> bool: return r[2]==weapon)
				if not subset.is_empty(): by_weapon[weapon]=_dm_total(subset)
		var classic := Period.record(Period.Profile.entry(s,"records",id),id,2,first,day)
		var personal_best := Period.record(Period.Profile.entry(arena,"records",id),id,3,first,day)
		var total := lifetime if id=="you" or cumulative else _dm_total(windows)
		return {"arena_recent":arena_recent,"arena_best":personal_best,"summary":total,"personal":id=="you","cumulative":cumulative,"weapons":by_weapon,"recent":recent,"best":classic,"live":live,"period":0,"since":0,"coverage":coverage}

	# Both modes share credited days. Do not add two copies of the same
	# activity from the independent 15-minute comparison ledgers.
	var dated := Period.daily(s,id,day,days)
	coverage["incomplete"]=dated["incomplete"]
	coverage["clockless"]=dated["clockless"]
	coverage["pending"]=dated["pending"]
	var before := int(dated["before"])
	var summary := {"minutes":0,"k":0,"d":0,"hs":0,"windows":0}
	var best := {}
	var arena_best := {}
	for row in windows:
		if before>0 and int(row[0])>=before: continue
		var weapon := str(row[2])
		var item: Dictionary=by_weapon.get(weapon,{"minutes":0,"k":0,"d":0,"hs":0})
		item["minutes"]+=DM.WINDOW
		item["k"]+=int(row[5])
		item["d"]+=int(row[6])
		item["hs"]+=int(row[7])
		by_weapon[weapon]=item
		summary["windows"]+=1
		var sample := {"day":int(row[0]),"map":DM.Maps.ARCHIVE[int(row[1])],"weapon":weapon,"k":int(row[5]),"d":int(row[6]),"hs":int(row[7])}
		if best.is_empty() or DM._better(sample,best): best=sample
	for entry in dated["days"].values():
		for weapon in entry["weapons"]:
			var values: Array=entry["weapons"][weapon]
			var item: Dictionary=by_weapon.get(weapon,{"minutes":0,"k":0,"d":0,"hs":0})
			for i in 4: item[["minutes","k","d","hs"][i]]+=int(values[i])
			by_weapon[weapon]=item
		if entry.has("arena_best") and (arena_best.is_empty() or DM._better(entry["arena_best"],arena_best)): arena_best=entry["arena_best"]
		if entry.has("best") and (best.is_empty() or DM._better(entry["best"],best)): best=entry["best"]
	for item in by_weapon.values():
		for key in ["minutes","k","d","hs"]: summary[key]+=int(item[key])
	return {"arena_recent":arena_recent,"arena_best":arena_best,"summary":summary,"personal":false,"cumulative":false,"weapons":by_weapon,"recent":recent,"best":best,"live":live,"period":days,"since":dated["since"],"coverage":coverage}

# Legacy recent results are displayed from the two existing logs. New ranked
# duels have a per-identity bounded archive, written when their Elo is settled.
static func _duel_row(result: Dictionary,id: String,day: int,delta: Variant = null) -> Dictionary:
	var side_a := str(result.get("a",""))==id
	if not side_a and str(result.get("b",""))!=id: return {}
	var opponent := str(result.get("b","")) if side_a else str(result.get("a",""))
	var name := str(result.get("name",opponent)) if side_a else str(result.get("a_name",opponent))
	var score := int(result.get("our_score",0)) if side_a else int(result.get("enemy_score",0))
	var against := int(result.get("enemy_score",0)) if side_a else int(result.get("our_score",0))
	return {"day":day,"opponent":opponent,"name":name,"mode":str(result.get("mode","")),"score":score,"against":against,"won":score>against,"ranked":bool(result.get("ranked",true)),"delta":delta}

static func duels(c: Dictionary,p: Dictionary,days: int = 0) -> Dictionary:
	var id := str(p["id"])
	var s := Aim.state(c)
	var own := id=="you"
	var totals: Dictionary = s if own else s["npc_stats"].get(id,{})
	var recent: Array = []
	if own:
		for row in s["history"]:
			if row is Dictionary:
				var entry := _duel_row(row,id,int(row.get("day",0)),int(row.get("elo_delta",0)) if bool(row.get("ranked",false)) else null)
				if not entry.is_empty(): recent.append(entry)
	elif totals.get("recent",[]) is Array and not totals.get("recent",[]).is_empty():
		recent = totals["recent"].duplicate()
	else:
		for row in s["npc_history"]+s["history"]:
			if not row is Dictionary or not bool(row.get("ranked",false)): continue
			var delta: Variant = null
			if row.get("a")==id and row.has("a_delta"): delta = int(row["a_delta"])
			elif row.get("b")==id and row.has("b_delta"): delta = int(row["b_delta"])
			var entry := _duel_row(row,id,int(row.get("day",0)),delta)
			if not entry.is_empty(): recent.append(entry)
		recent.sort_custom(func(x: Dictionary,y: Dictionary) -> bool: return int(x["day"])>int(y["day"]))
	var modes: Dictionary = totals.get("mode_stats",{})
	var result := {"rating":Aim.rating(c,p),"peak":totals.get("peak",null),"played":int(totals.get("played",0)),"wins":int(totals.get("wins",0)),"losses":int(totals.get("losses",0)),"titles":int(totals.get("titles" if own else "cup_titles",0)),"prize":int(totals.get("prize" if own else "cup_prize",0)),"recent":recent,"modes":modes,"own":own,"period":days,"since":0}
	if days==0: return result
	var day := int(c.get("day",1))
	var cutoff := day-days+1
	var dated := Daily.report(s,id,day,days)
	var since := int(dated["since"])
	result["since"] = since
	result["recent"] = recent.filter(func(row: Dictionary) -> bool: return int(row["day"])>=cutoff and int(row["day"])<=day)
	result["played"] = 0
	result["wins"] = 0
	result["peak"] = null
	result["titles"] = null
	result["prize"] = null
	result["modes"] = {}
	for row in result["recent"]:
		if s.get("profile_days",{}).has(id) and int(row["day"])>=since: continue
		result["played"] += 1
		result["wins"] += int(row["won"])
		var mode := str(row["mode"])
		var item: Dictionary = result["modes"].get(mode,{"played":0,"wins":0})
		item["played"] += 1
		item["wins"] += int(row["won"])
		result["modes"][mode] = item
	for entry in dated["days"].values():
		result["played"] += int(entry.get("played",0))
		result["wins"] += int(entry.get("wins",0))
		if entry.has("peak"):
			result["peak"] = maxi(int(result["peak"]) if result["peak"]!=null else 0,int(entry["peak"]))
		result["titles"] = (int(result["titles"]) if result["titles"]!=null else 0)+int(entry.get("titles",0))
		result["prize"] = (int(result["prize"]) if result["prize"]!=null else 0)+int(entry.get("prize",0))
		for mode in entry.get("modes",{}):
			var values: Array = entry["modes"][mode]
			var item: Dictionary = result["modes"].get(mode,{"played":0,"wins":0})
			item["played"] += int(values[0])
			item["wins"] += int(values[1])
			result["modes"][mode] = item
	result["losses"] = int(result["played"])-int(result["wins"])
	return result

# Read-only receipts for LINK's selected day. Daily buckets are counters, not
# substitutes for individual result records or for private training sessions.
static func _calendar_integer(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value)==floorf(float(value)) and value>=low and value<=high

static func _calendar_recorded_day(row: Dictionary,day: int) -> bool:
	var stamp: Variant=row.get("day")
	return _calendar_integer(stamp,day,day) and day>0

static func _calendar_duel(raw: Dictionary,id: String,own_name: String,compact: bool) -> Dictionary:
	if bool(raw.get("forfeit",false)) or bool(raw.get("bye",false)): return {}
	var own := id=="you"
	var left := str(raw.get("a","you" if own else ""))
	var left_side := left==id
	if not compact and not left_side and str(raw.get("b",""))!=id: return {}
	var other := str(raw.get("opponent","")) if compact else (str(raw.get("b","")) if left_side else left)
	if other.is_empty() or other==id or (not own and other.begins_with("npc_alt_")): return {}
	var for_key := "score" if compact else ("our_score" if left_side else "enemy_score")
	var against_key := "against" if compact else ("enemy_score" if left_side else "our_score")
	if not _calendar_integer(raw.get(for_key),0,99) or not _calendar_integer(raw.get(against_key),0,99): return {}
	var score := int(raw[for_key])
	var against := int(raw[against_key])
	if score+against<=0: return {}
	var opponent_name := str(raw.get("name" if compact or left_side else "a_name","")).strip_edges()
	var recorded_name := "" if compact else str(raw.get("a_name" if left_side else "name","")).strip_edges()
	var mode := str(raw.get("mode",""))
	var ranked: Variant = raw.get("ranked")
	var kind := ("Рейтинговая" if bool(ranked) else "Без рейтинга") if ranked is bool else ""
	if own and raw.has("money_stake"): kind="Денежная"
	elif bool(raw.get("friendly_challenge",false)): kind="Товарищеская"
	elif raw.has("cup_seed") or raw.has("cup_stage") or raw.has("series_map"): kind="Кубок"
	var result := {
		"a":id,"b":other,"a_name":recorded_name if not recorded_name.is_empty() else own_name,
		"name":opponent_name if not opponent_name.is_empty() else "Соперник",
		"day":int(raw["day"]),"mode":mode,"our_score":score,"enemy_score":against,
		"won":score>against,"ranked":ranked,"calendar_kind":kind
	}
	var delta: Variant = raw.get("delta" if compact else ("elo_delta" if own else ("a_delta" if left_side else "b_delta")))
	if _calendar_integer(delta,-4000,4000): result["elo_delta"]=int(delta)
	if compact: return result
	for field in ["map","best_of","series_map","series_score"]:
		if raw.has(field): result[field]=raw[field]
	if own and _calendar_integer(raw.get("money_stake"),0,1000000000) and _calendar_integer(raw.get("money_profit"),-1000000000,1000000000):
		result["money_stake"]=raw["money_stake"]
		result["money_profit"]=raw["money_profit"]
	var timeline: Variant=raw.get("rounds",[])
	if timeline is Array and timeline.size()==score+against:
		var oriented: Array=[]
		for side in timeline:
			if not _calendar_integer(side,0,1):
				oriented.clear()
				break
			oriented.append(int(side) if left_side else 1-int(side))
		if not oriented.is_empty(): result["rounds"]=oriented
	return result

static func _calendar_duel_key(row: Dictionary) -> String:
	return JSON.stringify([row["b"],row["mode"],row["our_score"],row["enemy_score"],row["ranked"]])

static func dated_aim_duels(c: Dictionary,p: Dictionary,day: int) -> Array:
	if not accessible(p) or day<1 or day>int(c.get("day",1)): return []
	var id := str(p.get("id",""))
	if id.is_empty(): return []
	var s: Variant=c.get("aim_hub",{})
	if not s is Dictionary: return []
	var own := id=="you"
	var own_name := str(p.get("name",c.get("player_name","Вы") if own else "Игрок"))
	var results: Array=[]
	var seen: Dictionary={}
	for source in (["history"] if own else ["npc_history","history"]):
		var history: Variant=s.get(source,[])
		if not history is Array: continue
		for raw in history:
			if not raw is Dictionary or not _calendar_recorded_day(raw,day): continue
			# Public full reports follow the ranked history, without publishing
			# arbitrary non-ranked rounds or financial details from other players.
			if not own and (not raw.get("ranked") is bool or not bool(raw["ranked"])): continue
			var entry := _calendar_duel(raw,id,own_name,false)
			if not entry.is_empty():
				results.append(entry)
				var key := _calendar_duel_key(entry)
				seen[key]=int(seen.get(key,0))+1
	if own: return results
	var people: Variant=s.get("npc_stats",{})
	var book: Variant=people.get(id,{}) if people is Dictionary else {}
	var compact: Variant=book.get("recent",[]) if book is Dictionary else []
	if compact is Array:
		for raw in compact:
			if not raw is Dictionary or not _calendar_recorded_day(raw,day): continue
			var entry := _calendar_duel(raw,id,own_name,true)
			if entry.is_empty(): continue
			var key := _calendar_duel_key(entry)
			var remaining := int(seen.get(key,0))
			# The same score can occur twice. Match the overlapping archives
			# as a multiset; do not collapse genuinely separate duels.
			if remaining>0: seen[key]=remaining-1
			else: results.append(entry)
	return results

static func dated_dm_visits(c: Dictionary,id: String,day: int) -> Array:
	if id!="you" or day<1 or day>int(c.get("day",1)): return []
	var s: Variant=c.get("cybershoke",{})
	if not s is Dictionary: return []
	var history: Variant=s.get("history",[])
	if not history is Array or history.is_empty(): history=[s.get("last_session")]
	var visits: Array=[]
	for visit in history:
		if not visit is Dictionary or not _calendar_recorded_day(visit,day): continue
		# Visits are dated by the actual saved start day. The daily minute
		# ledger is independent and can include part of an overnight session.
		var minutes := Period.count(visit,"minutes")
		var elapsed := Period.count(visit,"elapsed_ticks")
		var seconds: Variant=visit.get("elapsed_seconds")
		if minutes>0 or elapsed>0 or ((seconds is int or seconds is float) and is_finite(float(seconds)) and seconds>0):
			visits.append(visit)
	return visits
