extends RefCounted

const Pro = preload("res://scripts/pro_stats.gd")
const DM = preload("res://scripts/cybershoke.gd")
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

static func deathmatch(c: Dictionary,id: String,days: int = 0) -> Dictionary:
	var s: Dictionary = c.get("cybershoke",{})
	# The arena is a separate comparison book, not an extra source of
	# minutes or kills. The daily and lifetime ledgers already contain both.
	var arena: Dictionary = s.get("arena_records",{}) if s.get("arena_records") is Dictionary else {}
	var arena_recent := []
	var arena_best := {}
	var raw: Variant = s.get("comparison_samples",{}).get(id,[])
	var windows: Array = []
	var day := int(c.get("day",1))
	var cutoff := day-days+1 if days>0 else 0
	if raw is Array:
		for r in raw:
			if r is Array and r.size()==8 and int(r[1])>=0 and int(r[1])<DM.Maps.ARCHIVE.size() and int(r[0])>=cutoff and int(r[0])<=day:
				windows.append(r)
	var arena_samples: Variant = arena.get("comparison_samples",{})
	if arena_samples is Dictionary and arena_samples.get(id) is Array:
		for r in arena_samples[id]:
			if r is Array and r.size()==8 and int(r[1])>=0 and int(r[1])<DM.Maps.ARCHIVE.size() and int(r[0])>=cutoff and int(r[0])<=day:
				arena_recent.append(r)
		arena_recent.reverse()
	var by_weapon := {}
	for weapon in DM.WEAPONS:
		var subset := windows.filter(func(r: Array) -> bool: return str(r[2])==weapon)
		if not subset.is_empty():
			by_weapon[weapon] = _dm_total(subset)
	var personal: Dictionary = DM.personal(c) if id=="you" else {}
	var cumulative: Dictionary = s.get("npc_totals",{}).get(id,{})
	if not cumulative.is_empty():
		by_weapon = cumulative.get("weapons",{})
	var best: Dictionary = s.get("records",{}).get(id,{})
	var live := {}
	for index in range(s.get("servers",[]).size()):
		if index>=DM.MAPS.size(): break
		for member in s["servers"][index].get("rows",[]):
			if str(member.get("id",""))==id:
				live = member.duplicate()
				live["map"] = DM.MAPS[index]
				break
		if not live.is_empty(): break
	var recent := windows.duplicate()
	recent.reverse()
	if days==0:
		var records: Variant = arena.get("records")
		if records is Dictionary and records.get(id) is Dictionary:
			var pb: Dictionary = records[id]
			if pb.get("id")==id and int(pb.get("combat_version",0))==3 and int(pb.get("day",0))>0 and int(pb["day"])<=day:
				arena_best = pb
		return {"arena_recent":arena_recent,"arena_best":arena_best,"summary":personal if id=="you" else (cumulative if not cumulative.is_empty() else _dm_total(windows)),"personal":id=="you","cumulative":not cumulative.is_empty(),"weapons":by_weapon,"recent":recent,"best":best,"live":live,"period":0,"since":0}
	var dated := Daily.report(s,id,day,days)
	var since := int(dated["since"])
	var summary := {"minutes":0,"k":0,"d":0,"hs":0,"windows":0}
	by_weapon = {}
	best = {}
	# Use the retained old samples only BEFORE daily tracking started.
	# This prevents counting the same kills in both ledgers.
	for row in windows:
		if since>0 and int(row[0])>=since: continue
		var weapon := str(row[2])
		var item: Dictionary = by_weapon.get(weapon,{"minutes":0,"k":0,"d":0,"hs":0})
		item["minutes"] += DM.WINDOW
		item["k"] += int(row[5])
		item["d"] += int(row[6])
		item["hs"] += int(row[7])
		by_weapon[weapon] = item
		summary["windows"] += 1
		if best.is_empty() or int(row[5])>int(best["k"]):
			best = {"day":int(row[0]),"map":DM.Maps.ARCHIVE[int(row[1])],"weapon":weapon,"k":int(row[5]),"d":int(row[6]),"hs":int(row[7])}
	for entry in dated["days"].values():
		for weapon in entry.get("weapons",{}):
			var values: Array = entry["weapons"][weapon]
			var item: Dictionary = by_weapon.get(weapon,{"minutes":0,"k":0,"d":0,"hs":0})
			for i in range(4): item[["minutes","k","d","hs"][i]] += int(values[i])
			by_weapon[weapon] = item
		var arena_pb: Variant = entry.get("arena_best")
		if arena_pb is Dictionary and arena_pb.get("id")==id and int(arena_pb.get("combat_version",0))==3:
			if arena_best.is_empty() or DM._better(arena_pb,arena_best): arena_best = arena_pb
		var candidate: Dictionary = entry.get("best",{})
		if not candidate.is_empty() and (best.is_empty() or int(candidate["k"])>int(best["k"])):
			best = candidate
	for item in by_weapon.values():
		for key in ["minutes","k","d","hs"]: summary[key] += int(item[key])
	return {"arena_recent":arena_recent,"arena_best":arena_best,"summary":summary,"personal":false,"cumulative":false,"weapons":by_weapon,"recent":recent,"best":best,"live":live,"period":days,"since":since}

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
