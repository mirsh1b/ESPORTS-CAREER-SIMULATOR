extends RefCounted
const CSMeta = preload("res://scripts/cs_meta.gd")
const Chemistry = preload("res://scripts/team_chemistry.gd")
const Memories = preload("res://scripts/career_memories.gd")
const Injuries = preload("res://scripts/player_injuries.gd")
const Chronicle = preload("res://scripts/npc_career_history.gd")

const Mail = preload("res://scripts/player_mail.gd")
const ProStats = preload("res://scripts/pro_stats.gd")

const ContractData = preload("res://scripts/career_contract_data.gd")

const Data = preload("res://scripts/game_data.gd")
const Pro = preload("res://scripts/pro_career.gd")
const Market = preload("res://scripts/club_market.gd")
const Sim = preload("res://scripts/match_simulator.gd")
const World = preload("res://scripts/faceit_world.gd")
const Life = preload("res://scripts/living_world.gd")
const Awards = preload("res://scripts/annual_awards.gd")
const MAPS := ["MIRAGE", "INFERNO", "ANCIENT", "NUKE", "ANUBIS"]
const Activity = preload("res://scripts/npc_activity.gd")
const Divisions = preload("res://scripts/club_divisions.gd")
const Schedule = preload("res://scripts/pro_cup_schedule.gd")
const Circuit=Schedule.Circuit
const Outcomes=Circuit.Outcomes
const INTERVAL := Activity.CUP_INTERVAL
const PURSES := [6000, 30000, 120000]
const TITLES := ["Challenger Cup", "Masters Cup", "Premier Cup"]
const PAIRS := [[0, 1], [1, 2], [0, 2]]
const WORLD_RANK_DAYS := 112
const WORLD_RANK_LOWER_CAP := 240
const WORLD_RANK_POINTS_POLICY := 3

static func state(c: Dictionary) -> Dictionary:
	var s: Dictionary = c.get("tournaments", {}) if c.get("tournaments", {}) is Dictionary else {}
	var today := int(c.get("day", 1))
	var defaults := {"next_start": Activity.cup_start_on_or_after(today+2), "last_day": today, "edition": 0, "events": [], "archive": [], "clubs": {}, "player_prize": 0, "player_titles": 0, "pending_series":[], "pending_people":{}}
	for key in defaults:
		var old = s.get(key)
		var fallback = defaults[key]
		if not s.has(key) or (not (old is int or old is float) if fallback is int or fallback is float else typeof(old) != typeof(fallback)):
			s[key] = fallback
	for tier in Data.scene_rosters():
		for t in tier["teams"]:
			var tag := str(t["tag"])
			var entry: Dictionary = s["clubs"].get(tag, {}) if s["clubs"].get(tag, {}) is Dictionary else {}
			for key in ["points", "titles", "series", "wins", "maps_won", "maps_lost", "prize"]:
				if not entry.has(key):
					entry[key] = 0
			s["clubs"][tag] = entry
	s["next_start"]=Activity.LifePhase.cup_start(int(s["next_start"]))
	c["tournaments"] = s
	return s

static func rankings(c: Dictionary,prepared_scene: Array=[]) -> Array:
	var s := state(c)
	var divisions: Array=prepared_scene
	if divisions.is_empty():
		World.ensure_world(c)
		divisions=Life.scene(c,"",true)
	return _rank_rows(s,divisions,_world_points(s.archive,int(c.get("day",1))))

static func _rank_rows(s: Dictionary,divisions: Array,score: Dictionary) -> Array:
	var rows: Array = []
	for tier in divisions:
		for team in tier["teams"]:
			var row: Dictionary = s["clubs"][team["tag"]].duplicate()
			row["tag"] = team["tag"]
			row["name"] = team["name"]
			row["rating"] = team["rating"]
			row["points"] = int(score.get(team["tag"],0))
			rows.append(row)
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["points"]) != int(b["points"]):
			return int(a["points"]) > int(b["points"])
		if int(a["titles"]) != int(b["titles"]):
			return int(a["titles"]) > int(b["titles"])
		if int(a["rating"]) != int(b["rating"]):
			return int(a["rating"]) > int(b["rating"])
		return str(a["tag"]) < str(b["tag"]))
	for i in range(rows.size()):
		rows[i]["rank"] = i + 1
		rows[i]["tier"] = Data.tier_for_rank(i+1)
	return rows

# Refresh career data on simulation boundaries, never on a directory read.
static func refresh_tiers(c: Dictionary,review_day: int) -> void:
	var s:=state(c)
	if c.get("faceit_players",[]).is_empty(): return
	# The old eight-team format uses its original divisions to resolve
	# qualifiers. Keep that draw intact until the last event has closed.
	for e in s.events:
		if e is Dictionary and not Circuit.active(e) and not e.get("finished",false): return
	var scene:=Life.scene(c,Life.UI_ALL_TIERS,true)
	Divisions.apply_ranking(c,s,_rank_rows(s,scene,_world_points(s.archive,review_day)))

# Use only information available at the draw. Later promotions and
# changes to the leaderboard must never reprice an old win.
static func _competitive_points(event: Dictionary,tag: String,base: int,age: int) -> int:
	var quality := 0.0
	for m in event.matches:
		if m.winner!=tag or m.get("forfeit",false) or m.get("maps",[]).is_empty(): continue
		var opponent: String = m.b if m.a==tag else m.a
		var rank := int(event.invite_ranks.get(opponent,48))
		quality += 2.0
		if int(event.get("invite_points",{}).get(opponent,0))>0:
			quality += 6.0*clampf((48.0-rank)/47.0,0.0,1.0)
	if quality==0.0: return 0
	var earnings := Schedule.share(event,tag)*float(event.get("prize",0))
	var freshness := 1.0-0.75*clampf((age-28.0)/(WORLD_RANK_DAYS-28.0),0.0,1.0)
	return roundi((base+quality+minf(12.0,sqrt(maxf(0.0,earnings)/500.0)))*freshness)

# Only completed official archive entries can award rolling world points.
# Count the historical tier even if the club has since been promoted.
static func _world_points(archive: Array,review_day: int) -> Dictionary:
	var t1 := {}
	var lower := {}
	var seen := {}
	var first_day := maxi(1,review_day - WORLD_RANK_DAYS + 1)
	for raw in archive:
		if not raw is Dictionary: continue
		var tier := str(raw.get("tier",""))
		var start := _archive_day(raw.get("start"))
		var edition := _archive_day(raw.get("edition"))
		if tier not in Divisions.TIERS or start<1 or edition<1 or start>review_day: continue
		var day := _archive_final_day(raw,tier,start)
		if day<1 or day>review_day: continue
		# Same identity as the settlement receipt guard, not a mutable name/ID.
		var key := [tier,edition,start]
		if seen.has(key): continue
		seen[key]=true
		if day<first_day: continue
		for tag: String in raw.teams:
			var base := Divisions.cup_points(raw,tag)
			if raw.has("invite_ranks") and Schedule.is_playoff(raw):
				base = _competitive_points(raw,tag,base,review_day-day)
			match tier:
				"T1": t1[tag]=int(t1.get(tag,0))+3*base
				"T2": lower[tag]=int(lower.get(tag,0))+base
				"T3": lower[tag]=int(lower.get(tag,0))+roundi(float(base)*0.5)
	for tag in lower:
		t1[tag]=int(t1.get(tag,0))+mini(WORLD_RANK_LOWER_CAP,int(lower[tag]))
	return t1

# Positive integral JSON dates/editions only. Invalid or partial save rows
# cannot be treated as cup wins; paid walkovers remain official results.
static func _archive_day(raw: Variant) -> int:
	if not (raw is int or raw is float): return 0
	var number := float(raw)
	return int(number) if is_finite(number) and number>=1 and number<=2147483647 and number==floorf(number) else 0

static func _archive_final_day(event: Dictionary,tier: String,start: int) -> int:
	if event.get("finished")!=true or bool(event.get("recovery_blocked",false)) or event.get("status")=="CANCELLED": return 0
	if Circuit.active(event): return int(event.end) if Circuit.valid(event,{}) else 0
	var playoff := Schedule.is_playoff(event)
	if playoff:
		var cycle := _archive_day(event.get("calendar_cycle"))
		if cycle<1 or event.get("status")!="COMPLETE" or event.get("id")!=Schedule.event_id(cycle,tier): return 0
		if start!=int(Schedule.days_for(cycle,tier)[0]): return 0
	elif str(event.get("format","")) not in ["","LEGACY"]: return 0
	var teams: Variant = event.get("teams")
	var matches: Variant = event.get("matches")
	if not teams is Array or teams.size()!=(8 if playoff else 3): return 0
	if not matches is Array or matches.size()!=(7 if playoff else 4): return 0
	var members := {}
	for tag in teams:
		if not tag is String or tag.is_empty() or members.has(tag): return 0
		members[tag]=true
	var champion := str(event.get("champion",""))
	var runner := str(event.get("runner_up",""))
	if champion==runner or not members.has(champion) or (not members.has(runner) and not (playoff and runner=="")): return 0
	var frames:={}
	var special: bool=playoff and matches.any(func(m):return m is Dictionary and (m.get("bye",false) or m.get("winner","")==""))
	if special:
		if not event.get("days") is Array or event.days.size()!=3: return 0
		for box in Schedule.bracket(event): frames[box.id]=box
	var final_day := 0
	var stages := {}
	var played_map := false
	for m in matches:
		if not m is Dictionary or bool(m.get("settlement_rejected",false)): return 0
		var a := str(m.get("a",""))
		var b := str(m.get("b",""))
		var winner := str(m.get("winner",""))
		var final := bool(m.get("final",false))
		if special:
			var slot: Dictionary=frames.get(m.get("id",""),{})
			if slot.is_empty() or m.get("stage")!=slot.stage or m.get("slot")!=slot.slot or m.get("day")!=slot.day: return 0
			frames.erase(slot.id)
			if m.get("bye",false):
				if not Outcomes.valid_bye(m,slot): return 0
			elif a==b or a=="" or b=="" or a not in [slot.a,slot.b] or b not in [slot.a,slot.b] or (winner not in [a,b] and not Outcomes.double_forfeit(m)): return 0
		elif a==b or not members.has(a) or not members.has(b) or (winner!="" and winner!=a and winner!=b): return 0
		if playoff:
			var stage := str(m.get("stage",""))
			if stage not in Schedule.PHASES or final!=(stage=="FINAL") or (winner.is_empty() and not special): return 0
			stages[stage]=int(stages.get(stage,0))+1
			var maps: Variant = m.get("maps")
			if not maps is Array: return 0
			played_map=played_map or not maps.is_empty()
		if not final: continue
		if final_day>0 or winner!=champion or runner!=(b if a==winner else a): return 0
		# Legacy rounds were fixed at start+3; newer postponed brackets
		# record the actual final day in both the issued series and event.
		var expected := _archive_day(event.get("end")) if playoff else start+3
		final_day=_archive_day(m.get("day",0 if playoff else expected))
		if final_day<start+3 or final_day!=expected: return 0
	if playoff and (not played_map or stages!={"QF":4,"SF":2,"FINAL":1}): return 0
	return final_day

# Rotate three entrants through each division without increasing the four-series cup.
static func _entrants(teams: Array, edition: int) -> Array:
	return Activity.entrants(teams,edition)

static func _start(s: Dictionary, day: int,c: Dictionary={}) -> void:
	s["edition"] = int(s["edition"]) + 1
	s["next_start"] = Activity.cup_start_on_or_after(day+INTERVAL)
	s["events"] = []
	var divisions := Data.scene_rosters(c)
	for i in range(divisions.size()):
		var tags := _entrants(divisions[i]["teams"],int(s["edition"]))
		var table := {}
		for tag in tags:
			table[tag] = {"wins": 0, "losses": 0, "round_diff": 0}
		s["events"].append({"name": TITLES[i], "tier": divisions[i]["tier"], "edition": s["edition"], "start": day, "prize": PURSES[i], "teams": tags, "table": table, "matches": [], "finalists": [], "champion": "", "runner_up": "", "finished": false})

static func standings(event: Dictionary) -> Array:
	var tags: Array = event["teams"].duplicate()
	var table: Dictionary = event["table"]
	tags.sort_custom(func(a: String, b: String) -> bool:
		if int(table[a]["wins"]) != int(table[b]["wins"]):
			return int(table[a]["wins"]) > int(table[b]["wins"])
		if int(table[a]["round_diff"]) != int(table[b]["round_diff"]):
			return int(table[a]["round_diff"]) > int(table[b]["round_diff"])
		return a < b)
	return tags

static func _starter(c: Dictionary, a: String, b: String, day: int) -> String:
	if Injuries.blocked(c,day): return ""
	var p := ContractData.state(c)
	var contract: Dictionary = p["contract"]
	var tag := str(contract.get("tag", ""))
	if (tag == a or tag == b) and int(p["bench_since"]) == 0 and day < int(contract.get("end", 0)) and day >= int(contract.get("start", 0)):
		return tag
	return ""

# Retain what was actually observed at the failed map start, separately
# from the result. A reserve may be missing for more than one reason.
static func _shortages(c: Dictionary,day: int,minute: int,live: Array,a: String,b: String,ours: Array,theirs: Array) -> Dictionary:
	var missing: Dictionary={}
	for tag in [a,b]:
		var chosen: Array=ours if tag==a else theirs
		if chosen.size()==5: continue
		var reasons: Dictionary={}
		var club: Dictionary=c.get("club_market",{}).get("clubs",{}).get(tag,{})
		for contract in club.get("roster",[]):
			var person:=Activity.Accounts.owner(c,str(contract.get("id","")))
			var why:=Activity.Presence.fixture_block(c,person,day,minute,live)
			if not why.is_empty(): reasons[why]=int(reasons.get(why,0))+1
		missing[tag]={"ready":chosen.size(),"minute":minute,"blocks":reasons}
	return missing

static func _series(c: Dictionary, event: Dictionary, a: String, b: String, day: int, is_final: bool, allow_player: bool = true,best_of:int=0) -> Dictionary:
	var player_tag := _starter(c, a, b, day) if allow_player else ""
	# Orient the actual engine with the player's club on side A.
	if player_tag == b:
		var swap := a
		a = b
		b = swap
	var first := Pro.team(a, c)
	var second := Pro.team(b, c)
	var ours: Array=[]
	var theirs: Array=[]
	var live:=World.live_ids(c)
	var forfeit:=false
	var shortages: Dictionary={}
	var forfeit_winner: String=""
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%d/%s/%s/%s" % [day, event["tier"], a, b]).hash()
	var wins_a := 0
	var wins_b := 0
	var round_diff := 0
	var maps: Array = []
	var elapsed := 0
	var target := (1+best_of)/2 if best_of>0 else (2 if is_final else 1)
	var human_played := false
	while wins_a < target and wins_b < target:
		var minute:=Schedule.club_time(c,day)+elapsed
		var unavailable:=func(p: Dictionary)->bool: return Activity.fixture_unavailable(c,p,day,minute,live)
		ours=Market.lineup(c,a,not player_tag.is_empty(),unavailable)
		var chosen: Array=ours.map(func(p):return str(p["id"]))
		var enemy_unavailable:=func(p: Dictionary)->bool: return str(p.get("id","")) in chosen or unavailable.call(p)
		theirs=Market.lineup(c,b,false,enemy_unavailable)
		if ours.size()!=5 or theirs.size()!=5:
			forfeit=true
			shortages=_shortages(c,day,minute,live,a,b,ours,theirs)
			forfeit_winner=a if ours.size()==5 else (b if theirs.size()==5 else "")
			break
		var map_name: String = MAPS[(day + maps.size()) % MAPS.size()]
		var lobby := {"ours": ours, "theirs": theirs, "our_avg": Pro.average(ours), "enemy_avg": Pro.average(theirs),"pro_tier":str(event["tier"])}
		if maps.is_empty(): Mail.cup_lineup(c,event,day,minute,a,b,ours,theirs,map_name)
		Market.prepare_lobby(lobby, map_name)
		Chemistry.freeze(c,lobby,day)
		CSMeta.freeze(lobby,day)
		# BO3 maps remain sequential: condition and lineups can change after a map.
		var human_map: bool = ours.any(func(p): return str(p.get("id",""))=="you")
		var result := Sim.new().simulate_match(c if human_map else {}, map_name, int(rng.randi()), lobby)
		var duration:=Activity.LifeTime.map_minutes(result["rounds"].size())
		var kind: String="TEAM MATCH DAY" if bool(event.get("regular",false)) else "IN TOURNAMENT"
		Activity.reserve_roster(c,result["scoreboard"],day,Schedule.club_time(c,day)+elapsed,duration,kind)
		elapsed+=duration
		# End of this map's actual reservation, not the end of the series.
		var map_end:=Activity.LifeTime.stamp(day,Schedule.club_time(c,day)+elapsed)
		if not _settle_map(c,event,a,b,day,is_final,a if human_map else "",str(second["name"]),ours,theirs,result,rng,map_end):
			event["recovery_blocked"]=true
			_quarantine_series(state(c),{"day":day,"a":a,"b":b,"edition":event.get("edition",0),"tier":event["tier"],"result":result,"maps":maps,"reason":"MAP_SETTLEMENT_REJECTED"})
			return {"settlement_rejected":true}
		human_played=human_played or human_map
		var a_score:=int(result["our_score"])
		var b_score:=int(result["enemy_score"])
		wins_a += int(a_score > b_score)
		wins_b += int(b_score > a_score)
		round_diff += a_score - b_score
		maps.append({"map": map_name, "a": a_score, "b": b_score, "engine_version": result["engine_version"], "round_count": result["rounds"].size(), "duration_minutes":duration, "overtime_rules_version":int(result.get("overtime_rules_version",2)), "rating_model_version":int(result.get("rating_model_version",1))})
		if Schedule.is_playoff(event): maps.back()["map_id"] = int(c["pro_stats"]["serial"])
	var winner := forfeit_winner if forfeit else (a if wins_a > wins_b else b)
	var result_row:={"forfeit":forfeit,"day": day, "a": a, "b": b, "a_maps": wins_a, "b_maps": wins_b, "maps": maps, "winner": winner, "round_diff": round_diff, "final": is_final, "player_tag": player_tag if human_played else "", "duration_minutes":elapsed}
	if forfeit: result_row["shortages"]=shortages
	return result_row

# Both clocked and legacy series use exactly the same settlement path.
static func _settle_map(c: Dictionary,event: Dictionary,a: String,b: String,day: int,is_final: bool,player_tag: String,opponent_name: String,ours: Array,theirs: Array,result: Dictionary,rng: RandomNumberGenerator,ended_at: int=-1) -> bool:
	if not result.get("rounds") is Array or result["rounds"].is_empty() or not result.get("scoreboard") is Array or result["scoreboard"].size()!=10: return false
	var replay_a := 0
	var replay_b := 0
	var version := Sim.ScoreRules.version_of(result)
	for entry in result["rounds"]:
		if not entry is Dictionary or Sim.ScoreRules.finished(replay_a,replay_b,version): return false
		match str(entry.get("winner","")):
			"YOU": replay_a+=1
			"OPPONENT": replay_b+=1
			_: return false
		if entry.get("our_score")!=replay_a or entry.get("enemy_score")!=replay_b: return false
	if result.get("our_score")!=replay_a or result.get("enemy_score")!=replay_b or not Sim.ScoreRules.finished(replay_a,replay_b,version) or result.get("won")!=(replay_a>replay_b): return false
	var human_row: Dictionary = {}
	for raw in result["scoreboard"]:
		if not raw is Dictionary: return false
		if raw.get("id")=="you": human_row=raw
	if player_tag.is_empty()!=human_row.is_empty(): return false
	if not human_row.is_empty() and (int(human_row.get("team",-1))!=0 or result["scoreboard"][0].get("id")!="you"): return false
	# Do not credit team, career or award counters for an invalid archive.
	if not ProStats.record(c,result,day,a,b,str(event["tier"]),str(event["name"]),ours,theirs,ended_at): return false
	var map_name:=str(result["map"])
	if not result.get("anticheat_evidence",{}).is_empty():
		var moderation: Script=load("res://scripts/faceit_moderation.gd")
		moderation.observe_anticheat(c,result,day,"pro:%d:%s:%s:%s:%s" % [day,a,b,map_name,str(result.get("our_score",0))+":"+str(result.get("enemy_score",0))])
	Chemistry.record(c,result,day)
	var a_score := int(result["our_score"])
	var b_score := int(result["enemy_score"])
	var board: Array = result["scoreboard"]
	var regular := bool(event.get("regular",false))
	if not player_tag.is_empty():
		result["opponent"] = opponent_name
		result["official_cup"] = not regular
		Pro.record(c, false, result)
		if not regular and (bool(event.get("major",false)) or "major" in str(event.get("name","")).to_lower().split(" ")):
			Memories.unlock(c,"MAJOR",day,str(event["name"]))
		var career_state := ContractData.state(c)
		if not regular: career_state["tournament_maps"] = int(career_state["tournament_maps"])+1
		if not career_state["history"].is_empty():
			career_state["history"][0]["tournament"] = event["name"]
	if not regular: Awards.track_map(event, board, ours, theirs, a, b, a_score > b_score, is_final)
	for row in board:
		row["map"] = map_name
		row["score"] = "%d:%d" % [a_score,b_score] if int(row["team"])==0 else "%d:%d" % [b_score,a_score]
	var form_board: Array = board
	Market.record_map(c,a,form_board,a_score>b_score,int(rng.randi()))
	Market.record_map(c,b,form_board,b_score>a_score,int(rng.randi()))
	var source := "TEAM" if regular else "TOURNAMENT"
	Life.record_pro(c, a, ours, a_score > b_score, board,map_name,source,day,result["rounds"].size())
	Life.record_pro(c, b, theirs, b_score > a_score, board,map_name,source,day,result["rounds"].size())
	return true

# Persist the real engine result for one map at a time. Never precompute
# the next BO3 map before the previous map's condition/chemistry is applied.
static func _clock_event(s: Dictionary,job: Dictionary) -> Dictionary:
	if bool(job["regular"]): return {"name":"Regular club fixture","tier":job["tier"],"regular":true}
	for event in s.get("events",[]):
		if int(event.get("edition",-1))==int(job["edition"]) and str(event.get("tier",""))==str(job["tier"]): return event
	return {}

static func _compact_lineup(lineup: Array) -> Array:
	var result: Array=[]
	for p in lineup:
		var member:={"id":str(p["id"]),"name":str(p.get("name",p["id"])),"development":{"age":int(p.get("development",{}).get("age",0))}}
		var points:=ProStats.lineup_elo(p)
		if points>=100: member["elo"]=points
		result.append(member)
	return result

static func _compact_result(result: Dictionary) -> Dictionary:
	# Preserve actual round evidence and every field used by official settlement.
	# Drop bulky duplicated player profiles from the lobby snapshot.
	var out: Dictionary={}
	for key in ["map","rounds","scoreboard","won","our_score","enemy_score","player_rating","engine_version","overtime_rules_version","rating_model_version","round_balance_model","chemistry_evidence","chemistry_recorded","incidents","anticheat_evidence"]:
		if result.has(key): out[key]=result[key]
	out["lobby"]={"chemistry":result.get("lobby",{}).get("chemistry",{})}
	return out

static func next_finish(c: Dictionary,at: int) -> int:
	var next:=Activity.LifeTime.NONE
	for job in c.get("tournaments",{}).get("pending_series",[]):
		var end:=int(job.get("end",Activity.LifeTime.NONE))
		if end>at and (next==Activity.LifeTime.NONE or end<next): next=end
	return next

static func _clock_complete(c: Dictionary,s: Dictionary,job: Dictionary,event: Dictionary,forfeit: bool=false,winner_override: String="") -> void:
	if bool(event.get("recovery_blocked",false)): return
	if bool(job["regular"]) and str(job.get("qualifier_id","")).is_empty(): return
	var a:=str(job["a"])
	var b:=str(job["b"])
	var winner:=winner_override if forfeit else (a if int(job["wins_a"])>int(job["wins_b"]) else b)
	var match_data: Dictionary={"forfeit":forfeit,"day":int(job["day"]),"a":a,"b":b,"a_maps":int(job["wins_a"]),"b_maps":int(job["wins_b"]),"maps":job["maps"],"winner":winner,"round_diff":int(job["round_diff"]),"final":bool(job["final"]),"player_tag":str(job["player_tag"]) if bool(job["human_played"]) else "","duration_minutes":int(job.get("elapsed",0))}
	if forfeit and job.has("shortages"): match_data["shortages"]=job.shortages
	if bool(job["regular"]):
		if Schedule.settle_qualifier(s,job,match_data,int(c.get("pro_stats",{}).get("serial",0))):
			_seed_results(s,str(job["tier"]))
		return
	if job.has("slot_id"):
		match_data["id"] = job["slot_id"]
		match_data["stage"] = job["stage"]
		match_data["slot"] = job["slot"]
		match_data["best_of"] = 2*int(job.get("target",2 if job.final else 1))-1
	_record(s,event,match_data)
	if bool(job["final"]): _finish(c,s,event,match_data)

static func _live_session(job: Dictionary,event: Dictionary,sim: Sim,map_name: String) -> Dictionary:
	var stage:="Официальный матч"
	if job.has("qualifier_id"): stage="Квалификация"
	elif not job.regular:
		stage=Circuit.STAGES.get(job.get("stage",""),"Финал" if job.final else "Турнир")
	var teams:={}
	for side in 2:
		var tag:=str(job.a if side==0 else job.b)
		teams[str(side)]={"tag":tag,"name":Data.scene_club(tag).get("name",tag)}
	return {
		"simulator":sim,"map":map_name,"official":true,"human_side":0,"team_meta":teams,
		"tier":job.tier if job.regular else event.name,"stage":stage,
		"best_of":2*int(job.target)-1,"map_number":job.maps.size()+1,
		"wins_a":job.wins_a,"wins_b":job.wins_b
	}

static func _clock_map_start(c: Dictionary,s: Dictionary,job: Dictionary,event: Dictionary,at: int,tree: SceneTree=null,broadcast: Callable=Callable()) -> bool:
	var a:=str(job["a"])
	var b:=str(job["b"])
	var day:=floori(float(at)/1440.0)+1
	var minute:=posmod(at,1440)
	var live:=World.live_ids(c)
	var calendar=load("res://scripts/career_calendar.gd")
	var human: bool=not str(job["player_tag"]).is_empty() and str(c.get("pro_career",{}).get("contract",{}).get("tag",""))==a and not Injuries.blocked(c,day) and int(calendar.state(c)["energy"])>=calendar.MATCH_ENERGY and float(Activity.Form.ensure(c)["fatigue"])<calendar.FATIGUE_LIMIT
	var unavailable:=func(p: Dictionary)->bool: return Activity.fixture_unavailable(c,p,day,minute,live)
	var ours:=Market.lineup(c,a,human,unavailable)
	var chosen: Array=ours.map(func(p):return str(p["id"]))
	var enemy_unavailable:=func(p: Dictionary)->bool: return str(p.get("id","")) in chosen or unavailable.call(p)
	var theirs:=Market.lineup(c,b,false,enemy_unavailable)
	if ours.size()!=5 or theirs.size()!=5:
		job["shortages"]=_shortages(c,day,minute,live,a,b,ours,theirs)
		_clock_complete(c,s,job,event,true,a if ours.size()==5 else (b if theirs.size()==5 else ""))
		return false
	for member in ours+theirs:
		var id:=str(member["id"])
		if id=="you": continue
		var person:=Activity.Accounts.owner(c,id)
		Activity.recover_break(person,day,minute)
		member["condition"]=Activity.Form.ensure(person).duplicate(true)
	var rng:=RandomNumberGenerator.new()
	rng.state=int(str(job["rng"]))
	var map_name: String=MAPS[(int(job["day"])+job["maps"].size())%MAPS.size()]
	var lobby: Dictionary={"ours":ours,"theirs":theirs,"our_avg":Pro.average(ours),"enemy_avg":Pro.average(theirs),"pro_tier":str(event["tier"])}
	if not bool(job["regular"]) and job["maps"].is_empty(): Mail.cup_lineup(c,event,day,minute,a,b,ours,theirs,map_name)
	Market.prepare_lobby(lobby,map_name)
	Chemistry.freeze(c,lobby,day)
	CSMeta.freeze(lobby,day)
	# Start the exact same state machine before dispatch. Only the detached
	# engine runs on a worker; no roster, reservation or settlement crosses
	# the thread boundary. Keep this experimental until UI/save parity.
	var sim:=Sim.new()
	var map_seed:=int(rng.randi())
	if human and broadcast.is_valid():
		# Only the simulator is shared with the view. Keep the callback out of
		# saved jobs and settle this same map at its normal calendar boundary.
		sim.start_match(c,map_name,map_seed,lobby)
		await broadcast.call(_live_session(job,event,sim,map_name))
		while not sim.finished: sim.play_round()
	elif tree!=null and OS.get_environment("NR_ENABLE_OFFICIAL_WORKER")=="1":
		sim.start_match(c if human else {},map_name,map_seed,lobby)
		var compute: Script=load("res://scripts/match_compute_group.gd")
		await compute.finish_one_cooperative(sim,tree,0 if human else 1)
	else:
		sim.simulate_match(c if human else {},map_name,map_seed,lobby)
	var result: Dictionary=sim.result
	var duration:=Activity.LifeTime.map_minutes(result["rounds"].size())
	var kind: String="TEAM MATCH DAY" if bool(job["regular"]) else "IN TOURNAMENT"
	Activity.reserve_roster(c,result["scoreboard"],day,minute,duration,kind)
	job["start"]=at
	job["end"]=at+duration
	job["duration"]=duration
	job["elapsed"]=int(job.get("elapsed",0))+duration
	job["rng"]=str(rng.state)
	job["ours"]=_compact_lineup(ours)
	job["theirs"]=_compact_lineup(theirs)
	job["result"]=_compact_result(result)
	job["human_map"]=human
	if human:
		job["human_played"]=true
		calendar.charge_clocked_official(c)
	# At the exact end timestamp the result is still pending until the
	# calendar settles it. Do not let the live queue grab that participant.
	for row in result["scoreboard"]:
		s["pending_people"][str(row["id"])]={"end":at+duration,"kind":kind}
	return true

static func _clock_series(c: Dictionary,s: Dictionary,event: Dictionary,a: String,b: String,day: int,is_final: bool,allow_player: bool,tree: SceneTree=null,box: Dictionary={},broadcast: Callable=Callable()) -> void:
	var player_tag:=_starter(c,a,b,day) if allow_player else ""
	if player_tag==b:
		var swap:=a
		a=b
		b=swap
	var rng:=RandomNumberGenerator.new()
	rng.seed=("%d/%s/%s/%s"%[day,event["tier"],a,b]).hash()
	var job: Dictionary={"a":a,"b":b,"day":day,"edition":int(event.get("edition",0)),"tier":str(event["tier"]),"regular":bool(event.get("regular",false)),"final":is_final,"target":2 if is_final else 1,"player_tag":player_tag,"human_played":false,"wins_a":0,"wins_b":0,"round_diff":0,"maps":[],"elapsed":0,"rng":str(rng.state)}
	if event.has("qualifier_id"): job["qualifier_id"] = event["qualifier_id"]
	if not box.is_empty():
		job["target"]=(1+int(box.best_of))/2
		job["slot_id"] = box.id
		job["stage"] = box.stage
		job["slot"] = box.slot
	if await _clock_map_start(c,s,job,event,Activity.LifeTime.stamp(day,Schedule.club_time(c,day)),tree,broadcast):
		s["pending_series"].append(job)

static func finish_due(c: Dictionary,at: int,tree: SceneTree=null,broadcast: Callable=Callable()) -> void:
	var s: Dictionary=c.get("tournaments",{})
	var jobs: Array=s.get("pending_series",[])
	if jobs.is_empty(): return
	jobs.sort_custom(func(a,b):return int(a["end"])<int(b["end"]))
	var slice_started:=Time.get_ticks_usec()
	while not jobs.is_empty() and int(jobs[0]["end"])<=at:
		var job: Dictionary=jobs[0]
		var event:=_clock_event(s,job)
		if event.is_empty() or bool(event.get("finished",false)) or bool(event.get("recovery_blocked",false)):
			# Preserve unresolved evidence outside the active queue. One orphan
			# must not block every other completed map from settling.
			jobs.pop_front()
			_quarantine_series(s,job)
			continue
		jobs.pop_front()
		var result: Dictionary=job["result"]
		_release_pending_people(s,job)
		var day:=floori(float(int(job["start"]))/1440.0)+1
		var rng:=RandomNumberGenerator.new()
		rng.state=int(str(job["rng"]))
		var a:=str(job["a"])
		var b:=str(job["b"])
		var human: bool=bool(job["human_map"])
		if not _settle_map(c,event,a,b,day,bool(job["final"]),a if human else "",str(Pro.team(b,c).get("name",b)),job["ours"],job["theirs"],result,rng,int(job["end"])):
			job["reason"]="MAP_SETTLEMENT_REJECTED"
			event["recovery_blocked"]=true
			_quarantine_series(s,job)
			continue
		job["rng"]=str(rng.state)
		var a_score:=int(result["our_score"])
		var b_score:=int(result["enemy_score"])
		job["wins_a"]=int(job["wins_a"])+int(a_score>b_score)
		job["wins_b"]=int(job["wins_b"])+int(b_score>a_score)
		job["round_diff"]=int(job["round_diff"])+a_score-b_score
		job["maps"].append({"map":str(result["map"]),"a":a_score,"b":b_score,"engine_version":result["engine_version"],"round_count":result["rounds"].size(),"duration_minutes":int(job["duration"]),"overtime_rules_version":int(result.get("overtime_rules_version",2)),"rating_model_version":int(result.get("rating_model_version",1))})
		if job.has("slot_id"): job["maps"].back()["map_id"] = int(c["pro_stats"]["serial"])
		if human:
			var calendar=load("res://scripts/career_calendar.gd")
			var start: String="%s  %s"%[calendar.date_text(day),calendar.clock_text(posmod(int(job["start"]),1440))]
			calendar.record(c,"OFFICIAL" if bool(job["regular"]) else "CLUB TOURNAMENT",start,"%s · %d:%d"%[str(result["map"]),a_score,b_score],int(job["end"]))
		if maxi(int(job["wins_a"]),int(job["wins_b"]))>=int(job["target"]):
			_clock_complete(c,s,job,event)
		elif await _clock_map_start(c,s,job,event,maxi(at,int(job["end"])),tree,broadcast):
			jobs.append(job)
			jobs.sort_custom(func(x,y):return int(x["end"])<int(y["end"]))
		if tree!=null and Time.get_ticks_usec()-slice_started>=8000:
			await tree.process_frame
			slice_started=Time.get_ticks_usec()

static func _record(s: Dictionary, event: Dictionary, match_data: Dictionary) -> void:
	if bool(match_data.get("settlement_rejected",false)): return
	if Schedule.is_playoff(event):
		var id := str(match_data.get("id",""))
		if id.is_empty() or event["matches"].any(func(m):return str(m.get("id",""))==id): return
	event["matches"].append(match_data)
	if Circuit.active(event): Circuit.reserve(event)
	if match_data.get("bye",false): return
	var a: String = match_data["a"]
	var b: String = match_data["b"]
	var winner: String = match_data["winner"]
	for tag in [a, b]:
		var club: Dictionary = s["clubs"][tag]
		club["series"] = int(club["series"]) + 1
		club["wins"] = int(club["wins"]) + int(tag == winner)
		club["maps_won"] = int(club["maps_won"]) + int(match_data["a_maps"] if tag == a else match_data["b_maps"])
		club["maps_lost"] = int(club["maps_lost"]) + int(match_data["b_maps"] if tag == a else match_data["a_maps"])
		if not bool(match_data["final"]):
			var row: Dictionary = event["table"][tag]
			row["wins"] = int(row["wins"]) + int(tag == winner)
			row["losses"] = int(row["losses"]) + int(tag != winner)
			row["round_diff"] = int(row["round_diff"]) + int(match_data["round_diff"] if tag == a else -int(match_data["round_diff"]))

static func _finish(c: Dictionary, s: Dictionary, e: Dictionary, final_result: Dictionary) -> void:
	if bool(e.get("finished",false)) or bool(e.get("recovery_blocked",false)) or bool(final_result.get("settlement_rejected",false)): return
	# A retained completed edition is authoritative even if a stale event
	# copy reaches the finish path again. Never pay the same cup twice.
	for archived in s.get("archive",[]):
		if archived is Dictionary and bool(archived.get("finished",false)) and int(archived.get("edition",-1))==int(e.get("edition",-2)) and str(archived.get("tier",""))==str(e.get("tier","")) and int(archived.get("start",-1))==int(e.get("start",-2)):
			e["finished"]=true
			e["champion"]=archived.get("champion","")
			e["runner_up"]=archived.get("runner_up","")
			return
	var champion: String = final_result["winner"]
	var runner: String = "" if champion.is_empty() else (final_result["b"] if final_result["a"] == champion else final_result["a"])
	var settled_day := int(final_result.get("day",int(e["start"])+3))
	if Schedule.is_playoff(e):
		if champion.is_empty():
			_cancel_playoff(c,s,e,"NO_FINAL_WINNER",settled_day)
			return
		if final_result.get("bye",false) and not e["matches"].any(func(m):return champion in [m.a,m.b] and not m.get("maps",[]).is_empty()):
			_cancel_playoff(c,s,e,"NO_PLAYED_MAPS",settled_day)
			return
		if not e["matches"].any(func(m):return not m.get("maps",[]).is_empty()):
			_cancel_playoff(c,s,e,"NO_PLAYED_MAPS",settled_day)
			return
	if Schedule.is_playoff(e): e["status"] = "COMPLETE"
	e["champion"] = champion
	e["runner_up"] = runner
	e["finished"] = true
	var tier_weight := Pro.TIERS.find(e["tier"]) + 1
	var played_tags := {}
	for m in e["matches"]:
		if not str(m["player_tag"]).is_empty():
			played_tags[m["player_tag"]] = true
	for tag in e["teams"]:
		var club: Dictionary = s["clubs"][tag]
		var prize := roundi(float(e["prize"]) * Schedule.share(e,tag))
		if prize>0:
			club["prize"] = int(club["prize"]) + prize
			Market.post(c,tag,"prizes",prize,settled_day)
			_pay_npc_prizes(c,e,tag,prize,settled_day)
		club["points"] = int(club["points"]) + Divisions.cup_points(e,tag) * tier_weight
		if tag == champion:
			club["titles"] = int(club["titles"]) + 1
			var morale:=preload("res://scripts/match_controller_rules.gd")
			if played_tags.has(tag): morale.milestone(c,"CHAMPION",settled_day)
			for person in c.get("faceit_players",[]):
				if int(e.get("award_players",{}).get(person["id"],{}).get("clubs",{}).get(tag,0))>0:
					morale.milestone(person,"CHAMPION",settled_day)
		# A player receives one share only if he represented this club in the event.
		if played_tags.has(tag) and prize>0:
			var personal := roundi(prize * 0.15)
			var p := ContractData.state(c)
			p["balance"] = int(p["balance"]) + personal
			Market.post(c,tag,"bonuses",-personal,settled_day)
			var before_income := Memories.income(c)
			s["player_prize"] = int(s["player_prize"]) + personal
			Memories.income_changed(c,before_income)
			s["player_titles"] = int(s["player_titles"]) + int(tag == champion)
			if tag == champion:
				Memories.unlock(c,"FIRST_TROPHY",settled_day,str(e["name"])+" · "+str(tag))
			if tag == champion and e["tier"] == "T1":
				p["t1_titles"] = int(p["t1_titles"])+1
			Pro.note(c, "%s / %s · Призовые $%d." % [e["name"], tag, personal])
	Awards.complete_event(c,e,settled_day)
	_archive_finished(c,s,e,settled_day)

static func _archive_finished(c: Dictionary,s: Dictionary,e: Dictionary,review_day: int) -> void:
	s["archive"].push_front(e.duplicate(true))
	while s["archive"].size() > (54 if Schedule.upgraded(s) else 30):
		s["archive"].pop_back()
	# Catch-up may be processing a completed event earlier than c.day.
	refresh_tiers(c,review_day)

static func _cancel_playoff(c: Dictionary,s: Dictionary,e: Dictionary,reason: String,review_day: int) -> void:
	if bool(e.get("finished",false)): return
	e["finished"] = true
	e["status"] = "CANCELLED"
	e["reason"] = reason
	for q in e.get("qualifiers",[]):
		if q.status=="PENDING": q.status = "VOID"
	_archive_finished(c,s,e,review_day)

# A modest NPC prize pool is paid by the club, weighted by maps played.
# Existing human prize shares are unchanged. Only actual event participants earn.
static func _pay_npc_prizes(c: Dictionary,e: Dictionary,tag: String,amount: int,settled_day: int) -> void:
	var eligible := {}
	var total_maps := 0
	for id in e.get("award_players",{}):
		if str(id)=="you": continue
		var row: Dictionary = e["award_players"][id]
		var count := int(row.get("clubs",{}).get(tag,0))
		if count>0:
			eligible[str(id)] = count
			total_maps += count
	if total_maps<=0: return
	var pool := floori(float(amount)*0.15)
	var event_id := "%s/%d/%d/%s" % [str(e.get("tier","")),int(e.get("edition",0)),int(e.get("start",0)),tag]
	var paid := 0
	for p in c.get("faceit_players",[]):
		var id := str(p["id"])
		if not eligible.has(id): continue
		var share := floori(float(pool)*float(eligible[id])/float(total_maps))
		if Chronicle.prize(p,settled_day,event_id,share): paid += share
	if paid>0: Market.post(c,tag,"bonuses",-paid,settled_day)

static func _seed_results(s: Dictionary,tier: String) -> void:
	if not s.events.is_empty() and Circuit.active(s.events[0]):
		Circuit.resolve(s.events)
		return
	for e in s.get("events",[]):
		if e.get("tier","")==tier and Schedule.is_playoff(e): Schedule.seed(e)

static func _manual_qualifier(c: Dictionary,s: Dictionary,regular: Dictionary,a: String,b: String,day: int) -> void:
	if not regular.has("qualifier_id"): return
	# A human may already have fulfilled this exact pairing. Only one
	# retained official map on the same day/tier/pair can qualify it.
	var found: Dictionary = {}
	var maps: Array = c.get("pro_stats",{}).get("maps",[])
	for index in range(maps.size()-1,-1,-1):
		var m: Dictionary = maps[index]
		if int(m.get("day",0))<day: break
		if int(m.get("day",0))!=day or str(m.get("tier",""))!=str(regular["tier"]) or str(m.get("event","")) not in ["OFFICIAL","Regular club fixture"]: continue
		if not ((m.a==a and m.b==b) or (m.a==b and m.b==a)): continue
		var sa := int(m.get("score_a",0))
		var sb := int(m.get("score_b",0))
		if sa==sb or not Sim.ScoreRules.finished(sa,sb,int(m.get("overtime_rules_version",2))): continue
		if not found.is_empty(): return
		found = m
	if found.is_empty(): return
	var aw := int(int(found.score_a)>int(found.score_b))
	var result := {"a":found.a,"b":found.b,"winner":found.a if aw==1 else found.b,"a_maps":aw,"b_maps":1-aw,"maps":[found.map]}
	if Schedule.settle_qualifier(s,regular,result,int(found.id)): _seed_results(s,str(regular["tier"]))

static func _has_open_event_jobs(s: Dictionary,e: Dictionary) -> bool:
	for job in s.get("pending_series",[]):
		if not bool(job.get("regular",false)) and int(job.get("edition",-1))==int(e["edition"]) and str(job.get("tier",""))==str(e["tier"]): return true
	return false

static func _advance_playoff(c: Dictionary,s: Dictionary,e: Dictionary,day: int,allow_player: bool,tree: SceneTree,clocked: bool,broadcast: Callable=Callable()) -> void:
	var phase := Schedule.phase_on(e,day)
	if phase<0: return
	# Normal matches settle before the following day. If a saved result is
	# still live, defer remaining dates; do not void or duplicate that map.
	if _has_open_event_jobs(s,e):
		for index in range(phase,e.days.size()): e.days[index] = int(e.days[index])+1
		e["end"] = int(e.days.back())
		if Circuit.active(e): Circuit.reserve(e)
		return
	if not Schedule.seed(e):
		_cancel_playoff(c,s,e,"QUALIFIER_INCOMPLETE",day)
		return
	var series := Schedule.series_on(e,day)
	if series.is_empty(): return
	for box in series:
		if box.state=="DONE": continue
		if box.state not in ["READY","BYE"]:
			_cancel_playoff(c,s,e,"PREVIOUS_WINNER_UNAVAILABLE",day)
			return
	var slice_started := Time.get_ticks_usec()
	for box in series:
		if box.state=="DONE" or bool(e.get("recovery_blocked",false)): continue
		var final_round: bool = box.stage=="FINAL"
		if final_round: e["finalists"] = [box.a,box.b].filter(func(tag):return tag!="")
		if box.state=="BYE":
			var administrative:=Outcomes.advance(box)
			_record(s,e,administrative)
			if final_round: _finish(c,s,e,administrative)
			continue
		if tree!=null and Time.get_ticks_usec()-slice_started>=8000:
			await tree.process_frame
			slice_started = Time.get_ticks_usec()
		if clocked:
			await _clock_series(c,s,e,str(box.a),str(box.b),day,final_round,allow_player,tree,box,broadcast)
		else:
			var result := _series(c,e,str(box.a),str(box.b),day,final_round,allow_player,int(box.best_of))
			result["id"] = box.id
			result["stage"] = box.stage
			result["slot"] = box.slot
			result["best_of"] = box.best_of
			_record(s,e,result)
			if final_round: _finish(c,s,e,result)

static func _open_qualifiers(c: Dictionary,s: Dictionary,day: int) -> void:
	if day<int(s["next_start"])-1: return
	if not s["pending_series"].is_empty():
		# Preserve the old job and wait for a genuinely new qualifying date.
		s["next_start"] = Circuit.anchor(maxi(day+2,int(s["next_start"])+7))
		return
	for event in s["events"]:
		if not Schedule.is_playoff(event) or bool(event.get("finished",false)): continue
		if not bool(event.get("recovery_blocked",false)) and day<=int(event.get("end",0))+1:
			s["next_start"] = Circuit.anchor(maxi(day+2,int(s["next_start"])+7))
			return
		_cancel_playoff(c,s,event,"UNRESOLVED_OLDER_EVENT",day)
	if day!=int(s["next_start"])-1:
		s["next_start"] = Circuit.anchor(day+2)
		return
	var draw := _rank_rows(s,Life.scene(c,"",true),_world_points(s.archive,day-1))
	Schedule.create_circuit(s,day+1,draw)
	preload("res://scripts/scrim_slots.gd").release_conflicts(c)
	_draw_mail(c,s.events,day)

static func _draw_mail(c: Dictionary,events: Array,day: int) -> void:
	var deal: Dictionary=c.get("pro_career",{}).get("contract",{})
	var tag := str(deal.get("tag",""))
	if tag.is_empty() or day<int(deal.get("start",0)) or day>=int(deal.get("end",0)): return
	for e in events:
		if not e.get("invite_ranks",{}).has(tag): continue
		if Circuit.active(e) and tag not in e.direct and not e.qualifiers.any(func(q):return tag in [q.a,q.b]): continue
		var terms := {"cup":e.name,"tier":e.tier,"start":e.start,"edition":e.edition,
			"rank":e.invite_ranks[tag],"groups":Circuit.active(e),"direct":tag in e.direct,"slots":(16 if Circuit.active(e) else 8)-e.direct.size()}
		Mail.send(c,"draw:%s:%s"%[e.id,tag],"CAREER",tag,"CUP_DRAW","",tag,0,day,terms)
		return

# Publish the draw before the human attendance and energy check.
static func prepare_draw(c:Dictionary,day:int)->void:
	var s:Dictionary=c.get("tournaments",{})
	if not Schedule.enabled(s) or day!=int(s.get("next_start",0))-1 or int(s.get("last_day",-1))!=day-1: return
	# A final spanning midnight can still settle before the Wednesday kickoff.
	if not s.get("pending_series",[]).is_empty(): return
	for e in s.get("events",[]):
		if not e.get("finished",false): return
	_open_qualifiers(c,state(c),day)

static func advance(c: Dictionary, allow_player: bool = true, tree: SceneTree = null, clocked: bool=false,broadcast: Callable=Callable()) -> void:
	var s := state(c)
	var today := int(c["day"])
	Schedule.activate(s,today)
	if Schedule.enabled(s): s.pro_calendar.circuit_v2=true
	for day in range(int(s["last_day"]) + 1, today + 1):
		if Schedule.enabled(s):
			_open_qualifiers(c,s,day)
		elif day >= int(s["next_start"]) and s["pending_series"].is_empty():
			_start(s, day,c)
		for event in s["events"]:
			if bool(event["finished"]) or bool(event.get("recovery_blocked",false)):
				continue
			if Schedule.is_playoff(event):
				await _advance_playoff(c,s,event,day,allow_player,tree,clocked and day==today,broadcast)
				continue
			var stage: int = int(day) - int(event["start"])
			if stage >= 0 and stage < PAIRS.size():
				var pair: Array = PAIRS[stage]
				if clocked and day==today: await _clock_series(c,s,event,event["teams"][pair[0]],event["teams"][pair[1]],day,false,allow_player,tree,{},broadcast)
				else: _record(s,event,_series(c,event,event["teams"][pair[0]],event["teams"][pair[1]],day,false,allow_player))
			elif stage == 3:
				var ordered := standings(event)
				event["finalists"] = ordered.slice(0, 2)
				if clocked and day==today: await _clock_series(c,s,event,ordered[0],ordered[1],day,true,allow_player,tree,{},broadcast)
				else:
					var result := _series(c,event,ordered[0],ordered[1],day,true,allow_player)
					_record(s,event,result)
					_finish(c,s,event,result)
		var slice_started := Time.get_ticks_usec()
		var human_fixture := Activity.regular_fixture(c,day)
		for fixture in Activity.regular_fixtures(c,day):
			var a := str(fixture["tag"])
			var b := str(fixture["opponent"])
			var regular := {"name":"Regular club fixture","tier":fixture["tier"],"regular":true,"day":day}
			var q := Schedule.qualifier(s,str(fixture["tier"]),day,a,b)
			if not q.is_empty(): regular["qualifier_id"] = q.id
			# A manually completed human fixture must never be replayed.
			if not human_fixture.is_empty() and human_fixture["tag"] in [a,b] and _already_played_regular(c,day,str(human_fixture["tag"])):
				_manual_qualifier(c,s,regular,a,b,day)
				continue
			if tree!=null and Time.get_ticks_usec()-slice_started>=8000:
				await tree.process_frame
				slice_started=Time.get_ticks_usec()
			if clocked and day==today: await _clock_series(c,s,regular,a,b,day,false,allow_player,tree,{},broadcast)
			else:
				var result := _series(c,regular,a,b,day,false,allow_player)
				if Schedule.settle_qualifier(s,regular,result,int(c.get("pro_stats",{}).get("serial",0))):
					_seed_results(s,str(fixture["tier"]))
		s["last_day"] = day
		# Direct catch-up simulations also close old award years, in calendar order.
		Awards.close_before(c, day)

static func upcoming(c: Dictionary) -> int:
	var s := state(c)
	var today := int(c["day"])
	if Schedule.enabled(s):
		var next := int(s["next_start"])-1
		for e in s["events"]:
			if not Schedule.is_playoff(e) or bool(e["finished"]): continue
			for fixture_day in e["days"]:
				if int(fixture_day)>=today: next = mini(next,int(fixture_day))
		return next
	for e in s["events"]:
		if not bool(e["finished"]):
			return today + 1
	return int(s["next_start"])

# Read-only contracts for HLTV and the wider calendar. Never fabricate
# clubs, seed results, or reopen a settled event on page visit.
static func calendar_preview(c: Dictionary,cycles: int=1) -> Array:
	var s: Dictionary = c.get("tournaments",{})
	var rows: Array = []
	if not Schedule.enabled(s): return rows
	for e in s.get("events",[]):
		if Schedule.is_playoff(e): rows.append(e.duplicate(true))
	var first := int(s.get("next_start",0))
	if first<=0: return rows
	for i in clampi(cycles,1,7):
		if i>0: first=Circuit.anchor(first+7) if Schedule.upgraded(s) else Schedule.anchor(first+Schedule.DAYS_BETWEEN)
		for tier: String in Schedule.TIERS:
			var edition:=int(s.get("edition",0))+1+i
			var row := Schedule.circuit_draft(first,edition,tier) if Schedule.upgraded(s) else Schedule.draft(first,edition,tier)
			row.status = "SCHEDULED"
			rows.append(row)
	return rows

static func playoff_slots(e: Dictionary) -> Array:
	return Schedule.bracket(e)

static func calendar_entries(c: Dictionary,day: int) -> Array:
	var s: Dictionary = c.get("tournaments",{})
	var rows: Array = []
	var seen := {}
	var battle=preload("res://scripts/streamers_battle.gd")
	var phase_show:int=battle.stage(day,c)
	if phase_show>=0: rows.append("18:00 · %s · %s"%[battle.TITLE,battle.STAGES[phase_show]])
	var saved_calendar := Schedule.enabled(s)
	for entries in [s.get("events",[]),s.get("archive",[])]:
		for event in entries:
			if not event is Dictionary: continue
			if not Schedule.is_playoff(event):
				if day-int(event.get("start",day+1)) in range(4) and "18:00 · Кубок" not in rows:
					rows.append("18:00 · Кубок")
				continue
			if seen.has(event.id): continue
			seen[event.id] = true
			if day==int(event.qualifier_day) and not event.qualifiers.is_empty() and "18:00 · Квалификация клубов" not in rows:
				rows.append("18:00 · Квалификация клубов")
			var phase := Schedule.phase_on(event,day)
			if phase<0: continue
			if event.status=="CANCELLED" and not event.matches.any(func(m):return int(m.get("day",0))==day): continue
			rows.append("%s · %s · %s" % [Schedule.clock(Schedule.minute(event,day)),event.name,Circuit.LABELS[phase] if Circuit.active(event) else ["1/4","1/2","Финал"][phase]])
	if not saved_calendar:
		var next := int(s.get("next_start",0))
		if next>0 and day>=next and (day-next)%INTERVAL<4 and rows.is_empty(): rows.append("18:00 · Кубок")
		return rows
	var first := Schedule.active_anchor(s,day)
	if first==0 or first<int(s.get("next_start",0)): return rows
	if day==first-1: return ["18:00 · Квалификация клубов"]
	for tier: String in Schedule.TIERS:
		if Schedule.upgraded(s):
			var upcoming_edition:=int(s.edition)+1
			var start:=int(s.next_start)
			while start<first:
				upcoming_edition+=1
				start=Circuit.anchor(start+7)
			var forecast:=Schedule.circuit_draft(first,upcoming_edition,tier)
			var step:=day-first
			if step in range(6): rows.append("%s · %s · %s"%[Schedule.clock(Schedule.minute(forecast,day)),forecast.name,Circuit.LABELS[step]])
			continue
		var times := Schedule.days_for(first,tier)
		if day in times: rows.append("%s · %s · %s" % [Schedule.clock(Schedule.times_for(first,tier)[times.find(day)]),Schedule.title(first,tier),["1/4","1/2","Финал"][times.find(day)]])
	return rows

# A manual official map on this day fulfills the regular commitment.
# The shared last_day cursor makes scheduled results idempotent on reload.
static func _already_played_regular(c: Dictionary,day: int,tag: String) -> bool:
	for row in ContractData.state(c)["history"]:
		if int(row.get("day",0))==day and not bool(row.get("trial",false)) and str(row.get("tag",""))==tag:
			return true
	return false

static func player_reserve(c: Dictionary, day: int) -> int:
	var ps := ContractData.state(c)
	var deal: Dictionary = ps["contract"]
	var tag := str(deal.get("tag", ""))
	if tag.is_empty() or int(ps["bench_since"]) > 0 or day >= int(deal.get("end", 0)):
		return 0
	var s := state(c)
	if day <= int(s["last_day"]):
		return 0
	if Schedule.enabled(s):
		for e in s["events"]:
			if Schedule.is_playoff(e) and not bool(e["finished"]) and not bool(e.get("recovery_blocked",false)):
				var maps := Schedule.maps_on(e,tag,day)
				if maps>0: return maps
		var official := Activity.regular_fixture(c,day)
		return 1 if not official.is_empty() and not _already_played_regular(c,day,tag) else 0
	if day == int(s["next_start"]):
		for tier in Data.scene_rosters(c):
			var entrants := _entrants(tier["teams"],int(s["edition"])+1)
			if tag in entrants.slice(0,2):
				return 1
	for event in s["events"]:
		if bool(event["finished"]) or not event["teams"].has(tag):
			continue
		var stage := day - int(event["start"])
		if stage >= 0 and stage < PAIRS.size():
			var pair: Array = PAIRS[stage]
			return 1 if tag in [event["teams"][pair[0]], event["teams"][pair[1]]] else 0
		if stage == 3:
			return 3 if tag in standings(event).slice(0, 2) else 0
	var regular := Activity.regular_fixture(c,day)
	return 1 if not regular.is_empty() and not _already_played_regular(c,day,tag) else 0


# Only clear reservations whose end belongs to this completed job and that
# no other queued map still references. Preserve unrelated newer reservations.
static func _release_pending_people(s: Dictionary,job: Dictionary) -> void:
	var result: Variant=job.get("result",{})
	if not result is Dictionary or not result.get("scoreboard") is Array: return
	var pending: Dictionary=s.get("pending_people",{})
	var end:=int(job.get("end",-1))
	if end<0: return
	for row in result["scoreboard"]:
		if not row is Dictionary: continue
		var id:=str(row.get("id",""))
		var reservation: Variant=pending.get(id,{})
		if id.is_empty() or not reservation is Dictionary or int(reservation.get("end",-2))!=end: continue
		var still_reserved:=false
		for other in s.get("pending_series",[]):
			if not other is Dictionary or int(other.get("end",-1))!=end: continue
			var other_result: Variant=other.get("result",{})
			if not other_result is Dictionary or not other_result.get("scoreboard") is Array: continue
			for member in other_result["scoreboard"]:
				if member is Dictionary and str(member.get("id",""))==id:
					still_reserved=true
					break
			if still_reserved: break
		if not still_reserved: pending.erase(id)

static func _quarantine_series(s: Dictionary,job: Dictionary) -> void:
	var recovery: Array=s.get("recovery_series",[]) if s.get("recovery_series",[]) is Array else []
	if not recovery.has(job): recovery.append(job.duplicate(true))
	s["recovery_series"]=recovery
	_release_pending_people(s,job)
	push_warning("Unresolved official map retained for review; no result or prize awarded.")
