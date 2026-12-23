extends "res://scripts/aim_hub/common.gd"

const Duel = preload("res://scripts/aim_hub/duel.gd")
const Rewards = preload("res://scripts/aim_hub/rewards.gd")

static func prepare_cup_session(c: Dictionary) -> Dictionary:
	if Injuries.blocked(c,int(c.get("day",1))): return {}
	var cup: Dictionary = state(c)["cup"]
	if cup.get("status","")!="ACTIVE" or cup.get("awaiting_round",false): return {}
	var stage := int(cup["stage"])
	var a_id := ""
	var b_id := ""
	var seed_value := 0
	var map_index := 0
	if is_final(cup,stage):
		var series := Duel.final_series(cup)
		if series.is_empty(): return {"session_kind":"CUP_AUTO"}
		var wins: Array = series["wins"]
		if maxi(int(wins[0]),int(wins[1]))>=2: return {"session_kind":"CUP_AUTO"}
		a_id = str(series["a"])
		b_id = str(series["b"])
		map_index=int(series["maps"].size())
		seed_value = int(cup["seed"])+stage*100+map_index*1009
	else:
		var remaining: Array = cup.get("remaining",[])
		for i in range(0,remaining.size(),2):
			if i+1>=remaining.size(): continue
			var candidate_a := str(remaining[i])
			var candidate_b := str(remaining[i+1])
			if candidate_a=="you" or candidate_b=="you":
				a_id = candidate_a
				b_id = candidate_b
				if a_id.is_empty() or b_id.is_empty(): return {"session_kind":"CUP_BYE"}
				seed_value = int(cup["seed"])+stage*100+i
				break
	if a_id.is_empty() or b_id.is_empty(): return {}
	var a: Dictionary = c if a_id=="you" else World.profile(c,a_id)
	var b: Dictionary = c if b_id=="you" else World.profile(c,b_id)
	if a.is_empty() or b.is_empty(): return {"session_kind":"CUP_AUTO"}
	var session: Dictionary = Duel.create_duel_session(a,b,str(cup["mode"]),seed_value)
	if session.is_empty(): return {"session_kind":"CUP_AUTO"}
	session["session_kind"] = "CUP"
	session["cup_a"] = a_id
	session["cup_b"] = b_id
	session["cup_stage"] = stage
	session["cup_seed"] = int(cup["seed"])
	session["cup_map"] = map_index
	return session

# A completed live duel is valid only for the exact saved bracket/map.
# Never reuse a previous final map simply because the opponents are the same.
static func _prepared_cup_valid(cup: Dictionary,result: Dictionary) -> bool:
	if result.is_empty(): return true
	var stage := int(cup["stage"])
	if int(result.get("cup_seed",-1))!=int(cup["seed"]) or int(result.get("cup_stage",-1))!=stage: return false
	var a := str(result.get("a",""))
	var b := str(result.get("b",""))
	if a!="you" and b!="you": return false
	if str(result.get("mode",""))!=str(cup["mode"]): return false
	var rounds: Variant = result.get("rounds")
	if not rounds is Array: return false
	var counts := [0,0]
	for raw in rounds:
		if raw not in [0,1] or maxi(counts[0],counts[1])>=13: return false
		counts[int(raw)]+=1
	if maxi(counts[0],counts[1])!=13 or result.get("our_score")!=counts[0] or result.get("enemy_score")!=counts[1] or result.get("won")!=(counts[0]>counts[1]): return false
	if is_final(cup,stage):
		var series := Duel.final_series(cup)
		return not series.is_empty() and int(result.get("cup_map",-1))==series["maps"].size() and series["a"]==a and series["b"]==b
	if int(result.get("cup_map",-1))!=0: return false
	var remaining: Array = cup.get("remaining",[])
	for i in range(0,remaining.size()-1,2):
		if remaining[i]==a and remaining[i+1]==b: return true
	return false

# Count only played maps, never a bracket walkover. Cup maps are unranked.
static func _record_cup_map(c: Dictionary,p: Dictionary,result: Dictionary,side_a: bool) -> void:
	_record_npc(c,p,bool(result["won"])==side_a,0,result,side_a)
	_cup_load(p,result,side_a,int(result.get("day",c["day"])))

# Physical NPCs cannot join FACEIT, DM or another AIM session while committed
# to an active evening cup. These holds never count as played duels.
static func _hold_participants(c: Dictionary,cup: Dictionary,ids: Array,until: int) -> void:
	for raw in ids:
		var id := str(raw)
		if id.is_empty() or id=="you": continue
		var p := Accounts.owner(c,id)
		if p.is_empty(): continue
		var ledger := Activity.ledger(p)
		ledger["aim_cup_id"]=str(cup["id"])
		ledger["aim_cup_start"]=_stamp(c)
		ledger["aim_cup_until"]=until

# The unattended bracket uses the existing real duel engine. Reserve the
# time represented by completed maps, without inventing matches for BYEs.
static func _reserve_completed_rounds(c: Dictionary,cup: Dictionary,from_stage: int,start: int) -> void:
	var ends := {}
	for result in cup.get("results",[]):
		var stage := int(result.get("stage",-1))
		if stage<from_stage or bool(result.get("bye",false)) or bool(result.get("forfeit",false)): continue
		var maps: int = result.get("maps",[]).size() if int(result.get("best_of",1))==3 else 1
		var until := start+(stage-from_stage+maps)*15
		for id in [str(result.get("a","")),str(result.get("b",""))]:
			if id.is_empty() or id=="you": continue
			ends[id]=maxi(int(ends.get(id,0)),until)
	for id in ends:
		_hold_participants(c,cup,[id],int(ends[id]))

# A vacant slot is not a duel, never generates rounds, and never changes
# stats, fatigue, Elo or the random stream of actual maps.
static func _record_bye(cup: Dictionary,a_id: String,b_id: String,stage: int) -> String:
	var winner := b_id if a_id.is_empty() else a_id
	cup["results"].append({"stage":stage,"a":a_id,"b":b_id,"score":"—:—","winner":winner,"bye":true,"best_of":1,"rounds":[]})
	return winner

# Resolve the whole round when the human has a free pass. The player does
# not spend energy/time clicking an empty opponent. NPC pairs still play.
static func _advance_human_byes(c: Dictionary,cup: Dictionary) -> void:
	if int(cup.get("format_version",0))!=EVENING_VERSION: return
	while cup.get("status","")=="ACTIVE" and next_opponent(cup).is_empty() and cup["remaining"].size()>1:
		var remaining: Array=cup["remaining"]
		var stage := int(cup["stage"])
		var winners: Array=[]
		for i in range(0,remaining.size(),2):
			var a_id := str(remaining[i])
			var b_id := str(remaining[i+1])
			winners.append(_record_bye(cup,a_id,b_id,stage) if a_id.is_empty() or b_id.is_empty() else _npc_cup_pair(c,cup,a_id,b_id,stage,i))
		cup["remaining"]=winners
		cup["stage"]=stage+1
		_release_participants(c,cup,winners,_stamp(c)+15)
		if winners.size()==1:
			cup["champion"]=winners[0]
			Rewards._finish_cup(c,"CHAMPION",prize_for(cup,true))

static func _npc_cup_pair(c: Dictionary, cup: Dictionary, a_id: String, b_id: String, stage: int, index: int) -> String:
	if a_id.is_empty() or b_id.is_empty(): return _record_bye(cup,a_id,b_id,stage)
	var a := World.profile(c, a_id)
	var b := World.profile(c, b_id)
	if is_final(cup,stage):
		var maps: Array = []
		var wins := [0,0]
		var missing := a.is_empty() or b.is_empty()
		if missing:
			wins[1 if a.is_empty() else 0] = 2
		else:
			while maxi(wins[0],wins[1])<2:
				var played := Duel._series_map(a,b,cup,stage,index,maps.size())
				played["a_name"] = str(a.get("name",a_id))
				played["ranked"] = false
				maps.append(played)
				wins[0 if played["won"] else 1] += 1
				_record_cup_map(c,a,played,true)
				_record_cup_map(c,b,played,false)
		var champion := a_id if wins[0]==2 else b_id
		cup["results"].append({"stage":stage,"a":a_id,"b":b_id,"score":"%d:%d"%wins,"winner":champion,"best_of":3,"maps":maps,"forfeit":missing})
		return champion
	# Archived or missing contestants cannot crash an unattended bracket.
	var result := Duel.simulate(a,b,str(cup["mode"]),int(cup["seed"])+stage*100+index) if not a.is_empty() and not b.is_empty() else {"won":not a.is_empty(),"our_score":13 if not a.is_empty() else 0,"enemy_score":0 if not a.is_empty() else 13}
	if not a.is_empty() and not b.is_empty():
		result["a_name"] = str(a.get("name",a_id))
		result["ranked"] = false
		_record_cup_map(c,a,result,true)
		_record_cup_map(c,b,result,false)
	var winner := a_id if result["won"] else b_id
	cup["results"].append({"stage": stage, "a": a_id, "b": b_id, "score": "%d:%d" % [result["our_score"], result["enemy_score"]], "winner": winner,"best_of":1,"rounds":result.get("rounds",[]).duplicate(),"forfeit":a.is_empty() or b.is_empty()})
	return winner

static func _finish_npc_bracket(c: Dictionary, cup: Dictionary, winners: Array) -> void:
	while winners.size() > 1:
		var next: Array = []
		for i in range(0, winners.size(), 2):
			next.append(_npc_cup_pair(c, cup, str(winners[i]), str(winners[i+1]), int(cup["stage"]), i))
		winners = next
		cup["stage"] = int(cup["stage"]) + 1
	cup["remaining"] = winners
	if winners.size() == 1:
		cup["champion"] = winners[0]
