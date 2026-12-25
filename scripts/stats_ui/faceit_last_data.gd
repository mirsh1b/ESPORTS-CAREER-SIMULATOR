extends RefCounted
## Read-only last FACEIT match projection. Current-account summary and exact
## linked historical report are never merged on a conflicting identity.
const E = preload("res://scripts/stats_ui/faceit_stats_elements.gd")
const Schema = preload("res://scripts/save_schema.gd")
const Archive = preload("res://scripts/profile_match_archive.gd")
const Details = preload("res://scripts/profile_match_details_ui.gd")
const Parties = preload("res://scripts/match_party_snapshot.gd")
const MatchDate = preload("res://scripts/match_datetime.gd")
const RatingPanel = preload("res://scripts/rating_performance_ui.gd")

static func _scores(value: Dictionary) -> Array:
	if E.count(value.get("our_score")) and E.count(value.get("enemy_score")):
		return [int(value["our_score"]),int(value["enemy_score"])]
	var parts:=str(value.get("score","")).replace("-",":").split(":")
	if parts.size()==2 and parts[0].is_valid_int() and parts[1].is_valid_int() and int(parts[0])>=0 and int(parts[1])>=0:
		return [int(parts[0]),int(parts[1])]
	return [-1,-1]

static func _same_match(result: Dictionary,entry: Dictionary) -> bool:
	if result.is_empty() or entry.is_empty(): return false
	var a:=str(result.get("profile_match_id",""));var b:=str(entry.get("profile_match_id",""))
	if not a.is_empty() and not b.is_empty():return a==b
	var score:=_scores(result)
	if int(score[0])<0 or score!=_scores(entry) or str(result.get("map","")).to_upper()!=str(entry.get("map","")).to_upper():return false
	var own:=_personal(result.get("scoreboard",[]),"you")
	return not own.is_empty() and E.count(own.get("kills")) and E.count(own.get("deaths")) and own.get("kills")==entry.get("kills") and own.get("deaths")==entry.get("deaths")

static func _personal(raw: Variant,id: String) -> Dictionary:
	if not raw is Array:return {}
	for row in raw:
		if row is Dictionary and str(row.get("id",""))==id:return row
	return {}

# A compact archived card may omit optional counters (e.g. 2K+); its real
# ten identities remain useful, with those individual cells marked unknown.
static func board(raw: Variant) -> Array:
	if not raw is Array or raw.size()!=10:return []
	var sides: Array=[0,0];var ids: Dictionary={}
	for row in raw:
		if not row is Dictionary or not row.get("id") is String or not row.get("name") is String or not E.count(row.get("team")) or int(row["team"]) not in [0,1]:return []
		var id: String=row["id"]
		if id.is_empty() or ids.has(id):return []
		ids[id]=true;sides[int(row["team"])]+=1
	return raw if sides==[5,5] else []

static func _latest(career: Dictionary) -> Dictionary:
	var archive:=Schema.detailed_archive(career.get("match_archive",[]))
	if archive.is_empty():return {}
	# Record order is chronological. Prefer the actual latest recorded match,
	# not an arbitrary matching score on a bounded or reordered archive.
	return archive[-1]

static func project(career: Dictionary) -> Dictionary:
	var entry:=_latest(career)
	var raw_result: Dictionary=career.get("last_match",{}) if career.get("last_match") is Dictionary else {}
	if raw_result.is_empty() and entry.is_empty() and career.get("legacy_last_match") is Dictionary:
		raw_result=career["legacy_last_match"]
	var same:=_same_match(raw_result,entry)
	# If the archive proves a newer match, an older legacy full report must
	# not overwrite its personal row. Conversely, a full current result can
	# be newer than the last retained compact archive record.
	var use_result:=not raw_result.is_empty() and (entry.is_empty() or same or int(entry["number"])<int(career.get("matches",0)))
	if use_result and not same:entry={}
	var card: Dictionary=raw_result if use_result else (Archive.resolve(career,"you",entry) if not entry.is_empty() else {})
	if card.is_empty() and entry.is_empty():return {}
	var own_id: String="you" if use_result else Archive.recorded_id(card,"you",entry)
	if own_id.is_empty():own_id="you"
	var roster:=board(card.get("scoreboard",[]))
	var own:=_personal(card.get("scoreboard",[]),own_id)
	if not roster.is_empty() and own.is_empty():roster=[]
	var party_info:=Parties.index(card,roster,true)
	var own_side:=int(own.get("team",0)) if E.count(own.get("team")) else 0
	# Purchased/transferred histories may record the account on side 1.
	# Reorient presentation only; never swap stored players, IDs or parties.
	if own_side==1 and not roster.is_empty():
		var oriented: Array=[]
		for p: Dictionary in roster:
			var row:=p.duplicate();row["team"]=1-int(p["team"]);oriented.append(row)
		roster=oriented
	var personal: Dictionary=own.duplicate() if not own.is_empty() else {}
	# Exact linked row supplements only absent presentation fields.
	if not entry.is_empty():
		for key in ["kills","deaths","assists","adr","rating","role","damage","headshots","rounds","kas","multi","rating_model_version"]:
			if not personal.has(key) and entry.has(key):personal[key]=entry[key]
	var score:=_scores(card)
	if int(score[0])<0:score=_scores(entry)
	elif own_side==1:score=[score[1],score[0]]
	var rounds: int=int(score[0])+int(score[1]) if int(score[0])>=0 and int(score[1])>=0 else 0
	if rounds<=0 and card.get("rounds") is Array:rounds=card["rounds"].size()
	if rounds<=0 and E.count(personal.get("rounds")):rounds=int(personal["rounds"])
	var times:=MatchDate.stamps(entry,card)
	if not entry.is_empty():
		var resolved:=Details.timed_entry(career,"you",entry)
		times.merge(MatchDate.stamps(resolved,card),false)
		entry=resolved
	var party: Dictionary=party_info.get(own_id,entry.get("_history_party",{}))
	var elo: Variant=entry.get("elo")
	var delta: Variant=entry.get("delta")
	var after: Dictionary=card.get("player_stats",{}).get("you",{}) if card.get("player_stats",{}) is Dictionary else {}
	if not E.count(elo):
		elo=after.get("elo_after",personal.get("elo_after"))
	if not E.finite(delta):delta=after.get("elo_delta_actual",card.get("elo_delta",personal.get("elo_delta_actual")))
	if not E.count(elo):elo=null
	if not E.finite(delta) or float(delta)!=floorf(float(delta)):delta=null
	var mvp_id:=str(card.get("mvp_id",""))
	if mvp_id.is_empty() and use_result and roster.size()==10:
		var index:=RatingPanel.match_mvp_index(card,roster.size(),rounds)
		if index>=0:mvp_id=str(card["scoreboard"][index]["id"])
	return {"map":str(card.get("map",entry.get("map","—"))),"opponent":str(raw_result.get("opponent",entry.get("opponent","—"))) if use_result else str(entry.get("opponent","—")),
		"number":entry.get("number",career.get("matches") if use_result else null),"score":score,"rounds":rounds,"times":times,"party":Parties.short_label(party,true),
		"personal":personal,"roster":roster,"own_id":own_id,"mvp_id":mvp_id,"party_info":party_info,"elo":elo,"delta":delta,"entry":entry,"card":card}

static func metric(p: Dictionary,key: String,rounds: int) -> Variant:
	match key:
		"K/D":
			if E.count(p.get("kills")) and E.count(p.get("deaths")) and int(p["deaths"])>0:return float(p["kills"])/float(p["deaths"])
		"ADR":
			if E.finite(p.get("adr")) and float(p["adr"])>=0:return float(p["adr"])
			if E.finite(p.get("damage")) and float(p["damage"])>=0 and rounds>0:return float(p["damage"])/float(rounds)
		"HS %":
			if E.count(p.get("headshots")) and E.count(p.get("kills")) and int(p["kills"])>0 and int(p["headshots"])<=int(p["kills"]):return 100.0*float(p["headshots"])/float(p["kills"])
		"KAS %":
			if E.count(p.get("kas")) and rounds>0 and int(p["kas"])<=rounds:return 100.0*float(p["kas"])/float(rounds)
		_:
			var value: Variant=p.get(key.to_lower())
			if E.finite(value) and float(value)>=0.0:return value
	return null

static func sorted_team(roster: Array,side: int,key: String,ascending: bool,rounds: int) -> Array:
	var result:=roster.filter(func(row: Dictionary):return int(row["team"])==side)
	result.sort_custom(func(a: Dictionary,b: Dictionary):
		var av: Variant=metric(a,key,rounds);var bv: Variant=metric(b,key,rounds)
		if (av==null)!=(bv==null):return av!=null
		if av!=null and bv!=null and float(av)!=float(bv):return float(av)<float(bv) if ascending else float(av)>float(bv)
		# Keep existing deterministic scoreboard tie-breaks.
		for column in ["KILLS","DAMAGE","DEATHS","ASSISTS"]:
			var v: Variant=metric(a,column,rounds);var w: Variant=metric(b,column,rounds)
			if (v==null)!=(w==null):return v!=null
			if v!=null and w!=null and float(v)!=float(w):return float(v)<float(w) if column=="DEATHS" else float(v)>float(w)
		return str(a["id"])<str(b["id"]))
	return result
