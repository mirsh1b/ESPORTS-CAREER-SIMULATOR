extends "res://scripts/aim_hub/common.gd"

const CupMatches = preload("res://scripts/aim_hub/cup_matches.gd")
const Duel = preload("res://scripts/aim_hub/duel.gd")
const Motivation = preload("res://scripts/aim_hub/motivation.gd")
const Results = preload("res://scripts/aim_hub/results.gd")
const Rewards = preload("res://scripts/aim_hub/rewards.gd")

static func set_cup_match_in_progress(value: bool) -> void:
	_cup_match_in_progress = value

static func expire(c: Dictionary) -> void:
	_expire_normalized(c,state(c))

# A no-op expiry preserves the already normalized ledger. An actual expiry
# can settle matches and mutate the bracket; callers keep the second repair
# pass on that branch, including legacy and in-progress clocked cups.
static func _expire_normalized(c: Dictionary,s: Dictionary) -> bool:
	var cup: Dictionary = s["cup"]
	if cup.get("status", "") == "ACTIVE" and not _cup_match_in_progress and _stamp(c)>=deadline_stamp(cup):
		if cup.get("clocked",false):
			if not cup.get("awaiting_round",false): _clock_human(c,cup,{},true)
			return true
		var remaining: Array = cup["remaining"]
		var stage := int(cup["stage"])
		# Mark the human out before recording NPC maps: state() validates active brackets.
		cup["status"] = "EXPIRED"
		# The absent player forfeits; NPC opponents still finish their bracket.
		var winners: Array = []
		for i in range(0, remaining.size(), 2):
			var a_id := str(remaining[i])
			var b_id := str(remaining[i+1])
			if a_id == "you" or b_id == "you":
				var winner := b_id if a_id=="you" else a_id
				var record := {"stage":stage,"a":a_id,"b":b_id,"score":"0:13" if a_id=="you" else "13:0","winner":winner,"forfeit":true}
				if is_final(cup,stage):
					var series := Duel.final_series(cup)
					var wins: Array = series["wins"]
					wins[1 if a_id=="you" else 0] = 2
					record["score"] = "%d:%d" % wins
					record["best_of"] = 3
					record["maps"] = series["maps"]
					cup.erase("final_series")
				cup["results"].append(record)
				winners.append(winner)
			else:
				winners.append(CupMatches._npc_cup_pair(c, cup, a_id, b_id, stage, i))
		cup["stage"] = stage + 1
		CupMatches._finish_npc_bracket(c, cup, winners)
		Rewards._finish_cup(c, "EXPIRED", 0)
		if int(cup.get("format_version",0))==EVENING_VERSION:
			CupMatches._reserve_completed_rounds(c,cup,stage,_stamp(c))
		return true
	return false

# Three fixed evening events. The prize fund includes both paid places.
# Candidate recruitment begins when registration opens, not at midnight.
static func _new_registration(_c: Dictionary, day: int, index: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = day*7919+3659+index*1723
	var first: int = [8,40,160][index]
	var at := (day-1)*1440+int(EVENING_STARTS[index])
	return {"id":"%d-evening-%d"%[day,index],"format_version":EVENING_VERSION,"eligibility_band":"ROOKIE" if index==0 else "OPEN","rookie_filter_version":ROOKIE_FILTER_VERSION,"day":day,"week":floori(float(day-1)/7.0),"capacity":int(EVENING_CAPACITIES[index]),"entry_fee":[0,2,5][index],"max_elo":0,"first_prize":int(first),"second_prize":int(EVENING_FUNDS[index])-int(first),"open":at-120,"close":at,"deadline_stamp":at+120,"seed":rng.randi(),"mode":MODES[(day+index-1)%MODES.size()],"status":"PENDING","roster":[],"queue":[],"slots":[],"queue_ready":false,"bracket":{}}

static func _recruit_evening(c: Dictionary,reg: Dictionary) -> void:
	if int(reg.get("format_version",0))!=EVENING_VERSION or bool(reg.get("queue_ready",false)): return
	reg["queue_ready"]=true
	var rng := RandomNumberGenerator.new()
	rng.seed=int(reg["seed"])+137
	var capacity := int(reg["capacity"])
	# No artificial refill at closing time. The initially interested, eligible
	# candidates can register; withdrawals leave actual vacant slots.
	reg["interest_version"]=6
	# More people may consider registering than there are seats. They are
	# private intentions, not entrants; a full cup closes their attempts.
	var queue := Motivation._cup_candidates(c,rng,c.get("faceit_players",[]).size(),[],recruitment_prize(reg),int(reg.get("max_elo",0)),capacity==64,reg,true)
	var slots: Array=[]
	var arrivals: Array=[]
	var opens := int(reg["open"])
	var day := int(reg.get("day",1))
	var salt := "cup-arrival/"+str(reg["id"]) if not queue.is_empty() else ""
	var window := maxi(1,int(reg["close"])-opens)
	for raw in queue:
		var id := str(raw)
		var offset := Activity.life_roll({"id":id},day,salt,window)
		arrivals.append({"id":id,"at":opens+offset})
	arrivals.sort_custom(func(x:Dictionary,y:Dictionary)->bool: return int(x["at"])<int(y["at"]) if x["at"]!=y["at"] else str(x["id"])<str(y["id"]))
	queue.clear()
	for arrival in arrivals:
		queue.append(arrival["id"])
		slots.append(arrival["at"])
	reg["queue"]=queue
	reg["slots"]=slots

# Each confirmed entrant keeps their slot, even if somebody withdraws.
static func draw_slots(reg: Dictionary) -> Array:
	var capacity := int(reg.get("capacity",8))
	var roster: Array = reg["roster"]
	var draw: Array = reg.get("draw",[]) if reg.get("draw",[]) is Array else []
	if draw.size()!=capacity:
		draw = []
		draw.resize(capacity)
		draw.fill("")
	var seen := {}
	for i in range(draw.size()):
		var id := str(draw[i])
		if id.is_empty() or not roster.has(id) or seen.has(id):
			draw[i] = ""
		else:
			seen[id] = true
	var order: Array = draw_order(capacity) if int(reg.get("format_version",0))==EVENING_VERSION else range(capacity)
	for id in roster:
		if not seen.has(id):
			for slot in order:
				if str(draw[slot]).is_empty():
					draw[slot] = id
					seen[id] = true
					break
	reg["draw"] = draw
	return draw

static func preview_bracket(reg: Dictionary) -> Dictionary:
	# The candidate queue is private scheduling intent, not a confirmed draw.
	# Registration never exposes seeded opponents.
	return {"capacity":int(reg.get("capacity",8)),"roster":[],"results":[],"projected":[]}

static func _confirmed_draw(reg: Dictionary) -> Array:
	if int(reg.get("format_version",0))!=EVENING_VERSION: return draw_slots(reg).duplicate()
	var entrants: Array=reg["roster"].duplicate()
	var capacity:=2
	while capacity<entrants.size(): capacity*=2
	var rng:=RandomNumberGenerator.new()
	rng.seed=int(reg["seed"])+6229
	# Deterministic shuffle performed once on confirmed participants only.
	for i in range(entrants.size()-1,0,-1):
		var j:=rng.randi_range(0,i)
		var tmp: Variant=entrants[i]
		entrants[i]=entrants[j]
		entrants[j]=tmp
	var draw: Array=[]
	draw.resize(capacity)
	draw.fill("")
	var order:=draw_order(capacity)
	for i in range(entrants.size()): draw[order[i]]=entrants[i]
	return draw

static func cup_start_block(c: Dictionary,cup: Dictionary) -> String:
	if cup.get("status","")!="ACTIVE": return "Кубок уже завершён."
	var now:=_stamp(c)
	if bool(cup.get("awaiting_round",false)): return "Дождись завершения остальных матчей раунда."
	if not cup.get("clocked",false):
		return "Для старта карты нужен запас в %d мин."%Activity.AIM_RESERVE if now+Activity.AIM_RESERVE>deadline_stamp(cup) else ""
	if now>=deadline_stamp(cup): return "Время на выход к игре истекло."
	if _human_occupied(c): return "Сначала заверши текущую активность."
	var opponent:=next_opponent(cup)
	if not opponent.is_empty() and _map_conflict(c,opponent,now):
		return "Соперник занят. Дождись его освобождения."
	return ""

static func begin_cup_map(c: Dictionary) -> void:
	var cup: Dictionary=state(c)["cup"]
	if cup.get("clocked",false):
		# This is a real clock reservation, not the check-in deadline.
		# Keep the rest of the live bracket seated until the slowest pair
		# is done. Only the two actual players receive an activity interval.
		cup["checked_in"]=true
		CupMatches._hold_participants(c,cup,cup["remaining"],maxi(deadline_stamp(cup),_stamp(c)+Activity.AIM_RESERVE))
	_cup_match_in_progress=true

static func _map_conflict(c: Dictionary,id: String,at: int) -> bool:
	var p:=Accounts.owner(c,id)
	if p.is_empty() or p.has("retired_day"): return true
	var day:=floori(float(at)/1440.0)+1
	var minute:=posmod(at,1440)
	if Injuries.blocked(p,day) or Activity.faceit_busy(c,id) or Activity.dm_busy(c,id,day,minute): return true
	var end:=at+Activity.AIM_RESERVE
	for span in Activity.LifeTime.entries(p):
		if not span is Dictionary: continue
		if at<int(span.get("end",0)) and int(span.get("start",0))<end: return true
	if Activity.Athlete.is_athlete(p):
		for tick in range(at,end):
			if not Activity.Athlete.duty(p,tick/1440+1,tick%1440).is_empty(): return true
	# Do not reserve a real fixture's participants for another map.
	for d in range(day,floori(float(end-1)/1440.0)+2):
		var origin: int=(d-1)*1440
		var work:=Activity.work_window(p,d)
		if work!=Vector2i.ZERO and at<origin+work.y and origin+work.x<end: return true
		for block in Activity._pending_blocks(c,p,d):
			if block["kind"] in ["TRAINING","SLEEPING"]: continue
			var span: Vector2i=block["span"]
			if at<origin+span.y and origin+span.x<end: return true
	return false

# Persist sealed engine results separately from the visible bracket.
# The same warm-up and round lengths apply to both sides of every pair.
# Only the due boundary may credit a map, expose its score or start another.
static func _stage_clock(c: Dictionary,cup: Dictionary,at: int) -> void:
	var ids: Array=cup["remaining"]
	var stage:=int(cup["stage"])
	var tasks: Array=[]
	var slots: Array=[]
	var human:=ids.has("you")
	cup["awaiting_round"]=false
	var next_map:=0
	if is_final(cup): next_map=Duel.final_series(cup).get("maps",[]).size()
	if human:
		if stage>0 or next_map>0:
			var first_deadline:=int(cup["checkin_deadline"]) if not cup.get("checked_in",false) else 0
			cup["deadline_stamp"]=maxi(first_deadline,at+NEXT_MAP_WINDOW)
		CupMatches._hold_participants(c,cup,ids,maxi(deadline_stamp(cup),at+Activity.AIM_RESERVE))
	else:
		CupMatches._hold_participants(c,cup,ids,at+Activity.AIM_RESERVE)
	for i in range(0,ids.size(),2):
		var left:=str(ids[i])
		var right:=str(ids[i+1])
		if left.is_empty() or right.is_empty():
			var winner:=right if left.is_empty() else left
			slots.append({"stage":stage,"a":left,"b":right,"score":"—:—","winner":winner,"bye":true,"best_of":1,"rounds":[]})
			if winner=="you": cup["awaiting_round"]=true
			continue
		if left=="you" or right=="you":
			slots.append({})
			continue
		var unavailable_a:=_map_conflict(c,left,at)
		var unavailable_b:=_map_conflict(c,right,at)
		if unavailable_a or unavailable_b:
			var winner:="" if unavailable_a and unavailable_b else (right if unavailable_a else left)
			var walkover:={"stage":stage,"a":left,"b":right,"score":"—:—","winner":winner,"forfeit":true}
			if is_final(cup):
				walkover["best_of"]=3
				walkover["maps"]=Duel.final_series(cup).get("maps",[])
			slots.append(walkover)
			continue
		var a:=World.profile(c,left)
		var b:=World.profile(c,right)
		var played:=Duel._series_map(a,b,cup,stage,i,next_map)
		played["a_name"]=str(a.get("name",left))
		played["ranked"]=false
		var length: int=Activity.AIM_WARMUP+played["rounds"].size()*Activity.AIM_ROUND
		played["start_stamp"]=at
		played["end_stamp"]=at+length
		for id in [left,right]:
			Activity.reserve_aim(Accounts.owner(c,id),floori(float(at)/1440.0)+1,posmod(at,1440),length)
		tasks.append({"slot":i>>1,"at":at+length,"map":played})
		slots.append({})
	tasks.sort_custom(func(a: Dictionary,b: Dictionary)->bool: return int(a["at"])<int(b["at"]) if int(a["at"])!=int(b["at"]) else int(a["slot"])<int(b["slot"]))
	cup["clock_tasks"]=tasks
	cup["clock_slots"]=slots
	cup.erase("next_round_at")
	if not tasks.is_empty(): cup["next_round_at"]=tasks[0]["at"]

static func _clock_record(c: Dictionary,cup: Dictionary,task: Dictionary) -> void:
	var played: Dictionary=task["map"]
	var at:=int(task["at"])
	var a:=str(played["a"])
	var b:=str(played["b"])
	played["day"]=floori(float(at)/1440.0)+1
	CupMatches._record_cup_map(c,Accounts.owner(c,a),played,true)
	CupMatches._record_cup_map(c,Accounts.owner(c,b),played,false)
	var row:={"stage":int(cup["stage"]),"a":a,"b":b,"start_stamp":int(played["start_stamp"]),"end_stamp":at,"winner":a if played["won"] else b}
	if is_final(cup):
		var series:=Duel.final_series(cup)
		var wins: Array=series["wins"]
		series["maps"].append(played)
		wins[0 if played["won"] else 1]+=1
		cup["final_series"]=series
		if maxi(wins[0],wins[1])<2:
			_stage_clock(c,cup,at)
			return
		row["best_of"]=3
		row["maps"]=series["maps"]
		row["start_stamp"]=series["maps"][0]["start_stamp"]
		row["score"]="%d:%d"%wins
		cup.erase("final_series")
	else:
		row["best_of"]=1
		row["rounds"]=played["rounds"]
		row["score"]="%d:%d"%[int(played["our_score"]),int(played["enemy_score"])]
	cup["clock_slots"][int(task["slot"])]=row

static func _clock_finish(c: Dictionary,cup: Dictionary,reg: Dictionary,at: int) -> void:
	var winner:=str(cup["remaining"][0])
	cup["champion"]=winner
	cup.erase("final_series")
	if not cup.get("human_settled",false) and "you" in cup["roster"]:
		if winner=="you": Rewards._finish_cup(c,"CHAMPION",prize_for(cup,true))
		else: Rewards._finish_cup(c,"EXPIRED",0)
		return
	_release_participants(c,cup,[],at)
	cup["status"]="FINISHED" if not winner.is_empty() else "CANCELLED"
	reg["status"]=cup["status"]
	if winner.is_empty():
		for id in reg["roster"]: _refund_entry(c,reg,str(id))
		reg["locked_pool"]=0
		cup["locked_pool"]=0
		return
	Rewards._award_npc_cup(c,cup)
	var s:=state(c)
	if cup.get("human_settled",false):
		# The eliminated player may already be registered elsewhere.
		for copy in s["cups"]+[s["cup"]]:
			if copy.get("id","")!=cup["id"]: continue
			var own_status:=str(copy["status"])
			copy.merge(cup.duplicate(true),true)
			copy["status"]=own_status
	else:
		s["npc_cups"].push_front(cup.duplicate(true))
		while s["npc_cups"].size()>24: s["npc_cups"].pop_back()

# A human loss releases the player, never auto-finishes the remaining
# matches. The event, not the player's current cup, owns those timers.
static func _handoff_bracket(c: Dictionary,cup: Dictionary,reg: Dictionary,status: String) -> void:
	var continuation:=cup.duplicate(true)
	for key in ["clock_tasks","clock_slots","next_round_at","awaiting_round"]: cup.erase(key)
	Rewards._finish_cup(c,status,0,true)
	continuation["human_settled"]=true
	continuation["prize"]=0
	reg["bracket"]=continuation
	reg["status"]="STARTED"

static func _clock_update(c: Dictionary,cup: Dictionary,reg: Dictionary,now: int) -> void:
	var at:=now
	while cup.get("status","")=="ACTIVE" and cup.has("clock_slots"):
		var tasks: Array=cup["clock_tasks"]
		if not tasks.is_empty():
			var due:=int(tasks[0]["at"])
			cup["next_round_at"]=due
			if due>now: return
			at=due
			_clock_record(c,cup,tasks.pop_front())
			continue
		cup.erase("next_round_at")
		var slots: Array=cup["clock_slots"]
		if slots.any(func(row): return row.is_empty()): return
		var winners: Array=[]
		for row in slots:
			winners.append(row["winner"])
			at=maxi(at,int(row.get("end_stamp",0)))
		cup["results"].append_array(slots)
		cup.erase("clock_slots")
		cup.erase("clock_tasks")
		cup.erase("awaiting_round")
		cup["remaining"]=winners
		cup["stage"]=int(cup["stage"])+1
		_release_participants(c,cup,winners,at)
		if winners.size()==1:
			_clock_finish(c,cup,reg,at)
			return
		_stage_clock(c,cup,at)

static func _cup_event(c: Dictionary,cup: Dictionary) -> Dictionary:
	for reg in c.get("aim_hub",{}).get("daily_cups",[]):
		if reg.get("id","")==cup.get("id",""): return reg
	return {}

static func _clock_human(c: Dictionary,cup: Dictionary,result: Dictionary,expired: bool=false) -> Dictionary:
	var reg:=_cup_event(c,cup)
	var ids: Array=cup["remaining"]
	var index:=ids.find("you")
	if index<0 or reg.is_empty() or cup.get("awaiting_round",false): return {}
	var other:=str(ids[index^1])
	var a_id:=str(ids[index & ~1])
	var b_id:=str(ids[index | 1])
	var row:={"stage":int(cup["stage"]),"a":a_id,"b":b_id,"score":"—:—","winner":other,"forfeit":expired}
	var own: Dictionary={}
	if expired:
		row["end_stamp"]=mini(_stamp(c),deadline_stamp(cup))
		if is_final(cup):
			var series:=Duel.final_series(cup)
			var wins: Array=series["wins"]
			wins[1 if a_id=="you" else 0]=2
			row["score"]="%d:%d"%wins
			row["best_of"]=3
			row["maps"]=series["maps"]
			cup.erase("final_series")
	else:
		if result.is_empty(): return {}
		var played:=result.duplicate(true)
		played["a_name"]=str(c.get("player_name","Игрок") if a_id=="you" else World.profile(c,a_id).get("name",a_id))
		played["ranked"]=false
		played["end_stamp"]=_stamp(c)
		played["start_stamp"]=_stamp(c)-Activity.AIM_WARMUP-played["rounds"].size()*Activity.AIM_ROUND
		own=_own_result(played,c if a_id=="you" else World.profile(c,a_id),a_id,b_id)
		Results._remember(c,own,false)
		CupMatches._record_cup_map(c,Accounts.owner(c,other),played,a_id!="you")
		row["winner"]=a_id if played["won"] else b_id
		row["best_of"]=1
		row["score"]="%d:%d"%[int(played["our_score"]),int(played["enemy_score"])]
		for key in ["start_stamp","end_stamp","rounds"]: row[key]=played[key]
	cup["clock_slots"][index>>1]=row
	cup["awaiting_round"]=true
	if row["winner"]!="you" and not is_final(cup):
		_handoff_bracket(c,cup,reg,"EXPIRED" if expired else "ELIMINATED")
		_clock_update(c,reg["bracket"],reg,_stamp(c))
	else:
		_clock_update(c,cup,reg,_stamp(c))
	return own

# Saved pre-clock events retain their original per-stage timers.
# Persist next_round_at so a save/reload cannot award or replay a round.
static func _advance_unattended(c: Dictionary,reg: Dictionary,now: int) -> void:
	var cup: Dictionary=reg.get("bracket",{})
	if cup.get("status","")!="ACTIVE" or not cup.has("next_round_at"): return
	while cup.get("status","")=="ACTIVE" and now>=int(cup["next_round_at"]):
		var at:=int(cup["next_round_at"])
		var remaining: Array=cup["remaining"]
		if remaining.size()<2: return
		var stage:=int(cup["stage"])
		var winners: Array=[]
		if is_final(cup) and not str(remaining[0]).is_empty() and not str(remaining[1]).is_empty():
			var a_id:=str(remaining[0])
			var b_id:=str(remaining[1])
			var a:=World.profile(c,a_id)
			var b:=World.profile(c,b_id)
			if not a.is_empty() and not b.is_empty():
				var series:=Duel.final_series(cup)
				var maps: Array=series["maps"]
				var wins: Array=series["wins"]
				if maxi(wins[0],wins[1])<2:
					var played:=Duel._series_map(a,b,cup,stage,0,maps.size())
					played["a_name"]=str(a.get("name",a_id))
					played["ranked"]=false
					maps.append(played)
					wins[0 if played["won"] else 1]+=1
					CupMatches._record_cup_map(c,a,played,true)
					CupMatches._record_cup_map(c,b,played,false)
					cup["final_series"]=series
				if maxi(wins[0],wins[1])<2:
					cup["next_round_at"]=at+15
					continue
				var winner:=a_id if int(wins[0])==2 else b_id
				cup["results"].append({"stage":stage,"a":a_id,"b":b_id,"score":"%d:%d"%wins,"winner":winner,"best_of":3,"maps":maps.duplicate(true)})
				cup.erase("final_series")
				winners.append(winner)
			else:
				winners.append(CupMatches._npc_cup_pair(c,cup,a_id,b_id,stage,0))
		else:
			for i in range(0,remaining.size(),2):
				winners.append(CupMatches._npc_cup_pair(c,cup,str(remaining[i]),str(remaining[i+1]),stage,i))
		cup["remaining"]=winners
		cup["stage"]=stage+1
		_release_participants(c,cup,winners,at)
		if winners.size()==1:
			cup["champion"]=winners[0]
			cup["status"]="FINISHED"
			reg["status"]="FINISHED"
			_release_participants(c,cup,[],at)
			Rewards._award_npc_cup(c,cup)
			var s:=state(c)
			s["npc_cups"].push_front(cup.duplicate(true))
			while s["npc_cups"].size()>24: s["npc_cups"].pop_back()
		else:
			cup["next_round_at"]=at+15

static func _start_registered_cup(c: Dictionary, reg: Dictionary) -> void:
	var s := state(c)
	var roster: Array = reg["roster"]
	var capacity := int(reg.get("capacity",8))
	var modern := int(reg.get("format_version",0))==EVENING_VERSION
	if pooled_prizes(reg): reg["pooled_prizes"]=true
	if (modern and roster.size()<2) or (not modern and roster.size()!=capacity):
		for id in roster: _refund_entry(c,reg,str(id))
		if pooled_prizes(reg): reg["locked_pool"]=0
		reg["status"] = "CANCELLED"
		return
	if pooled_prizes(reg): reg["locked_pool"]=collected_fees(reg)
	var human := roster.has("you")
	var draw := _confirmed_draw(reg)
	capacity=draw.size()
	var start_day := floori(float(reg["close"])/1440.0)+1
	var bracket := {"format_version":int(reg.get("format_version",0)),"entrant_count":roster.size(),"entry_fee":entry_fee(reg),"id":str(reg.get("id","legacy")),"status":"ACTIVE","mode":reg["mode"],"capacity":capacity,"first_prize":prize_for(reg,true),"second_prize":prize_for(reg,false),"roster":draw.duplicate(),"remaining":draw.duplicate(),"stage":0,"results":[],"start":start_day,"deadline":start_day+4,"deadline_stamp":int(reg.get("deadline_stamp",(start_day+4)*1440)),"seed":reg["seed"]}
	if pooled_prizes(reg):
		bracket["pooled_prizes"]=true
		bracket["locked_pool"]=int(reg["locked_pool"])
	reg["status"] = "STARTED"
	if modern:
		# Preserve real paid amounts even when registration is pruned.
		bracket["cup_entry_snapshot"]=reg.get("entry_paid",{}).duplicate()
		bracket["clocked"]=true
		bracket["checkin_deadline"]=deadline_stamp(bracket)
		if human: s["cup"]=bracket
		else: reg["bracket"]=bracket
		_stage_clock(c,bracket,int(reg["close"]))
		_clock_update(c,bracket,reg,_stamp(c))
	elif human:
		s["cup"] = bracket
		CupMatches._advance_human_byes(c,bracket)
	else:
		CupMatches._finish_npc_bracket(c,bracket,draw.duplicate())
		bracket["status"] = "FINISHED"
		Rewards._award_npc_cup(c,bracket)
		reg["status"] = "FINISHED"
		reg["bracket"] = bracket
		s["npc_cups"].push_front(bracket.duplicate(true))
		while s["npc_cups"].size()>24:
			s["npc_cups"].pop_back()

static func _migrate_rookie_registration(c: Dictionary,reg: Dictionary) -> void:
	if not str(reg.get("id","")).ends_with("-evening-0"): return
	reg["eligibility_band"]="ROOKIE"
	if int(reg.get("rookie_filter_version",0))>=ROOKIE_FILTER_VERSION: return
	reg["rookie_filter_version"]=ROOKIE_FILTER_VERSION
	# Never rewrite a started or finished bracket. Recheck pending/open cups
	# once with the versioned rare-exception policy, preserving legitimate signups.
	if str(reg.get("status","")) not in ["PENDING","OPEN"]: return
	var kept: Array=[]
	for raw in reg.get("roster",[]):
		var id:=str(raw)
		if id=="you":
			if Motivation.novice_cup_eligible(c,c): kept.append(id)
			continue
		var profile:=World.profile(c,id)
		if not profile.is_empty() and Motivation._rookie_cup_npc_allowed(c,profile,reg): kept.append(id)
	reg["roster"]=kept
	reg["queue"]=[]
	reg["slots"]=[]
	reg["attempted"]={}
	reg["queue_ready"]=false

static func _before_evening_open(event: Dictionary,now: int) -> bool:
	if event.get("status")!="PENDING" or not Schema.compatible(event.get("open"),0) or now>=int(event["open"]): return false
	if not Schema.compatible(event.get("format_version"),0) or int(event["format_version"])!=EVENING_VERSION: return false
	return not str(event["id"]).ends_with("-evening-0") or (event.get("eligibility_band")=="ROOKIE" and int(event.get("rookie_filter_version",0))>=ROOKIE_FILTER_VERSION)

static func daily_events(c: Dictionary) -> Array:
	var s:=state(c)
	if _expire_normalized(c,s): s=state(c)
	var now := _stamp(c)
	var day := int(c.get("day",1))
	var events: Array = s["daily_cups"]
	events = events.filter(func(e): return e is Dictionary and _valid_registration(e) and not str(e.get("id","")).is_empty())
	s["daily_cups"] = events
	# Overnight the current plans are often all waiting for registration.
	# After validating every row and expiring the human cup above, a pending
	# plan before opening has no work. Keep migration, active/legacy brackets,
	# rollover and the exact opening minute on the full path.
	if int(s["daily_cup_day"])==day and not events.is_empty() and s["cup"].get("status","")!="ACTIVE":
		var dormant:=true
		for event in events:
			if not _before_evening_open(event,now):
				dormant=false
				break
		if dormant: return events
	if int(s["daily_cup_day"])!=day or events.is_empty():
		# Preserve a registered legacy weekly event instead of silently dropping it.
		var old: Dictionary = s["registration"]
		if int(s["daily_cup_day"])==0 and not old.is_empty() and old.get("roster",[]).has("you") and old.get("status","") in ["OPEN","PENDING","STARTED"]:
			old["id"] = "legacy"
			old["capacity"] = 8
			if old["status"]=="STARTED" and s["cup"].get("status","")=="ACTIVE":
				s["cup"]["id"] = "legacy"
			events.append(old)
		for event in events:
			if event is Dictionary and _valid_registration(event):
				_update_registration(c,event,now)
				expire(c)
		events = events.filter(func(e): return e is Dictionary and _valid_registration(e) and ((e.get("roster",[]).has("you") and e.get("status","") in ["OPEN","PENDING","STARTED"]) or (e.get("status","")=="STARTED" and e.get("bracket",{}).get("status","")=="ACTIVE")))
		# Older active saves without a registration still keep their own bracket.
		var active: Dictionary = s["cup"]
		if active.get("status","")=="ACTIVE" and events.is_empty():
			active["id"] = str(active.get("id","legacy"))
			events.append({"id":active["id"],"week":0,"open":(int(active.get("start",day))-1)*1440,"close":(int(active.get("start",day))-1)*1440+1,"seed":active["seed"],"capacity":int(active.get("capacity",8)),"mode":active["mode"],"status":"STARTED","roster":active.get("roster",active["remaining"]).duplicate(),"queue":[],"slots":[],"bracket":{}})
		for index in range(EVENING_STARTS.size()):
			events.append(_new_registration(c,day,index))
		s["daily_cups"] = events
		s["daily_cup_day"] = day
		s["next_cup_day"] = day+1
	for event in events:
		if event is Dictionary and _valid_registration(event):
			_migrate_rookie_registration(c,event)
			_update_registration(c,event,now)
			expire(c)
	return events

# Common calendar case before the first registration: no round can expire
# and no signup can arrive. Check the live rows each call, then preserve the
# usual shallow array replacement. Nothing is cached across a minute or save.
static func _preopening_rows(c: Dictionary) -> Array:
	var raw: Variant=c.get("aim_hub")
	if not raw is Dictionary: return []
	var day: Variant=raw.get("daily_cup_day")
	if not Schema.compatible(day,0) or int(day)!=int(c.get("day",1)): return []
	var cup: Variant=raw.get("cup")
	if not cup is Dictionary or cup.get("status","")=="ACTIVE": return []
	var events: Variant=raw.get("daily_cups")
	if not events is Array or events.is_empty() or events.is_typed(): return []
	var now:=_stamp(c)
	for event in events:
		if not event is Dictionary or not event.get("id") is String or event["id"].is_empty(): return []
		if not Schema.compatible(event.get("capacity",8),0) or not Schema.compatible(event.get("interest_version",0),0): return []
		if event["id"].ends_with("-evening-0") and not Schema.compatible(event.get("rookie_filter_version",0),0): return []
		if not _before_evening_open(event,now) or not _valid_registration(event): return []
	return events.duplicate()

static func sync_cups(c: Dictionary, event_id: String = "") -> Dictionary:
	var events:=_preopening_rows(c)
	var normalized: Dictionary={}
	if events.is_empty():
		events=daily_events(c)
	else:
		# expire() would only normalize this state. No event mutation follows
		# until an exact opening/deadline, so one normalization is sufficient.
		normalized=state(c)
		normalized["daily_cups"]=events
	var selected: Dictionary = {}
	for event in events:
		if str(event.get("id",""))==event_id and not event_id.is_empty():
			selected = event
			break
	if selected.is_empty() and event_id.is_empty():
		for event in events:
			if event.get("roster",[]).has("you") and event.get("status","") in ["OPEN","STARTED"] and not event.get("bracket",{}).get("human_settled",false):
				selected = event
				break
		if selected.is_empty():
			for event in events:
				if event.get("status","") in ["OPEN","PENDING"]:
					selected = event
					break
		if selected.is_empty() and not events.is_empty():
			selected = events.back()
	if event_id.is_empty() and not selected.is_empty():
		if normalized.is_empty(): normalized=state(c)
		normalized["registration"] = selected
	return selected

static func _charge_entry(c: Dictionary,reg: Dictionary,id: String) -> bool:
	var fee := entry_fee(reg)
	if fee==0: return true
	var paid: Dictionary = reg.get("entry_paid",{})
	if paid.has(id): return true
	var wallet := _cup_wallet(c,id)
	if int(wallet.get("balance",0))<fee: return false
	wallet["balance"] = int(wallet["balance"])-fee
	if id!="you": wallet["goals_spent"] = int(wallet.get("goals_spent",0))+fee
	paid[id] = fee
	reg["entry_paid"] = paid
	return true

# Register an intent once at the candidate's actual visit. A busy person
# can return to the same decision; only a free, paid seat enters the draw.
static func _signup_visits(c: Dictionary,reg: Dictionary,now: int) -> void:
	var roster: Array=reg["roster"]
	var capacity:=int(reg["capacity"])
	if now>=int(reg["close"]) or roster.size()>=capacity: return
	if int(reg.get("visited_at",-1))==now and int(reg.get("visited_size",-1))==roster.size(): return
	var queue: Array=reg["queue"]
	var slots: Array=reg["slots"]
	var cursor:=clampi(int(reg.get("cursor",0)),0,queue.size())
	var waiting: Array=reg.get("waiting",[]) if reg.get("waiting") is Array else []
	var next_try:=int(reg.get("next_try",0))
	var retry:=not waiting.is_empty() and (now>=next_try or now==int(reg["close"])-1)
	var arrivals: Array=[]
	while cursor<slots.size():
		if not queue[cursor] is String or not Schema.compatible(slots[cursor],0):
			cursor+=1
			continue
		var arrival:=int(slots[cursor])
		if arrival>now: break
		if arrival>=int(reg["open"]): arrivals.append(cursor)
		cursor+=1
	reg["cursor"]=cursor
	if arrivals.is_empty() and not retry: return
	var busy:=Activity.faceit_busy_index(c)
	var day:=int(c.get("day",1))
	var minute:=posmod(now,1440)
	var due: Array=waiting.duplicate() if retry else []
	if retry: waiting.clear()
	if retry or next_try<=now: reg["next_try"]=now+5
	var fresh:=due.size()
	due.append_array(arrivals)
	var field:=-1.0
	for k in range(due.size()):
		var i:=int(due[k])
		if i<0 or i>=slots.size() or not queue[i] is String: continue
		var id:=str(queue[i])
		if id in roster or id.is_empty() or id=="you" or id.begins_with("npc_alt_"): continue
		if roster.size()>=capacity:
			if k<fresh: waiting.append(i)
			else:
				# Unvisited arrivals keep their original slot if a seat reopens.
				reg["cursor"]=i
				break
			continue
		var p:=Accounts.owner(c,id)
		if p.is_empty() or p.has("retired_day") or bool(p.get("retired",false)) or Moderation.banned(c,id,day) or Injuries.blocked(p,day): continue
		if k>=fresh:
			var at:=int(slots[i])
			if field<0.0: field=Motivation._cup_public_field(c,reg)
			var willingness:=Motivation.cup_willingness(c,p,reg,day,at,false,field)
			var choice:=float(Activity.life_roll(p,day,"cup-choice/"+str(reg["id"]),10000))/10000.0
			if choice>=willingness: continue
			var rare:=str(reg.get("eligibility_band",""))=="ROOKIE" and Motivation.rookie_cup_special_chance(c,p)>0.0
			if not rare and Motivation._prefers_later_cup(c,p,reg,day,at,willingness): continue
		if Motivation._cup_entry_conflict(c,id,reg) or not Activity.can_train_aim(c,p,day,minute,busy,0):
			waiting.append(i)
			continue
		if str(reg.get("eligibility_band",""))=="ROOKIE" and not Motivation._rookie_cup_npc_allowed(c,p,reg): continue
		var cap:=int(reg.get("max_elo",0))
		if cap>0 and Motivation.cup_rating(c,p)>cap: continue
		if Motivation.activity_weight(c,p,true,day,recruitment_prize(reg))<=0.0 or not _charge_entry(c,reg,id): continue
		roster.append(id)
		Activity.ledger(p)["cup_checkin"]=int(reg["close"])
		field=-1.0
	reg["waiting"]=waiting
	reg["visited_at"]=now
	reg["visited_size"]=roster.size()

static func _update_registration(c: Dictionary, reg: Dictionary, now: int) -> void:
	if reg["status"]=="STARTED":
		var bracket: Dictionary=reg.get("bracket",{})
		if bracket.is_empty() and "you" in reg["roster"]:
			bracket=c.get("aim_hub",{}).get("cup",{})
		if bracket.get("clocked",false) and bracket.get("id","")==reg["id"]:
			if bracket.has("next_round_at") and now>=int(bracket["next_round_at"]):
				_clock_update(c,bracket,reg,now)
			return
		_advance_unattended(c,reg,now)
		return
	if not reg["status"] in ["PENDING","OPEN"]:
		return
	if now<int(reg["open"]):
		return
	_recruit_evening(c,reg)
	reg["status"] = "OPEN"
	var current:=int(reg.get("interest_version",0))>=6
	if current:
		_signup_visits(c,reg,now)
	else:
		_legacy_signup_visits(c,reg,now)
	if now>=int(reg["close"]):
		if current:
			# The private waitlist expires. Do not recruit replacements at draw.
			reg["queue"]=[]
			reg["slots"]=[]
			reg.erase("waiting")
			reg.erase("cursor")
		_close_registration(c,reg)

static func _legacy_signup_visits(c: Dictionary,reg: Dictionary,now: int) -> void:
	var roster: Array=reg["roster"]
	var capacity:=int(reg.get("capacity",8))
	var modern_registration:=int(reg.get("format_version",0))==EVENING_VERSION
	var attempted: Dictionary=reg.get("attempted",{}) if reg.get("attempted",{}) is Dictionary else {}
	var registration_busy: Dictionary={}
	var registration_busy_ready:=false
	var day_at:=int(c.get("day",1))
	var minute_at:=int(c.get("calendar",{}).get("minute",480))
	for i in range(reg["queue"].size()):
		var id: String = reg["queue"][i]
		var arrival := int(reg["slots"][i])
		# Catch up only registration attempts scheduled within the actual window.
		if arrival<int(reg["open"]) or arrival>=int(reg["close"]) or arrival>now or roster.has(id) or (modern_registration and attempted.has(id)): continue
		# Each NPC has one registration attempt, not a fresh roll on every UI tick.
		if modern_registration: attempted[id]=true
		if roster.size()>=capacity: continue
		var p := World.profile(c,id)
		if p.is_empty() or p.has("retired_day") or Moderation.banned(c,id): continue
		if modern_registration:
			if not registration_busy_ready:
				registration_busy=Activity.faceit_busy_index(c)
				registration_busy_ready=true
			if Injuries.blocked(p,day_at) or Activity.faceit_busy(c,id,registration_busy) or Activity.dm_busy(c,id,day_at,minute_at) or Activity.aim_busy(p,day_at,minute_at) or not Activity.commitment(c,p,day_at,minute_at).is_empty() or Motivation.activity_weight(c,p,true,day_at,recruitment_prize(reg))<=0.0: continue
		if modern_registration and int(reg.get("interest_version",0))>=2:
			if not Activity.can_train_aim(c,p,day_at,minute_at,registration_busy): continue
		if (not modern_registration or int(reg.get("interest_version",0))<3) and preload("res://scripts/scrim_slots.gd").blocks_aim(c,id,int(reg["close"])): continue
		if modern_registration and int(reg.get("interest_version",0))>=3:
			if Motivation._cup_entry_conflict(c,id,reg): continue
			var decision_day := floori(float(arrival)/1440.0)+1
			var willingness := Motivation.cup_willingness(c,p,reg,decision_day,arrival)
			var roll := float(Activity.life_roll(p,decision_day,"cup-choice/"+str(reg.get("id","")),10000))/10000.0
			if roll>=willingness: continue
			var special_rookie := str(reg.get("eligibility_band",""))=="ROOKIE" and Motivation.rookie_cup_special_chance(c,p)>0.0
			if not special_rookie and Motivation._prefers_later_cup(c,p,reg,decision_day,arrival,willingness): continue
		elif modern_registration and int(reg.get("interest_version",0))>=1:
			# Preserve the previous rules for already-created registration queues.
			if not Motivation._wants_evening_cup(c,p,reg,floori(float(arrival)/1440.0)+1,arrival): continue
		if _charge_entry(c,reg,id):
			roster.append(id)
			if not modern_registration: draw_slots(reg)
	if modern_registration: reg["attempted"]=attempted

static func _close_registration(c: Dictionary,reg: Dictionary) -> void:
	var roster: Array=reg["roster"]
	var capacity:=int(reg.get("capacity",8))
	# New cups retain real vacancies. Legacy paid/old brackets keep their
	# original refund and replacement rules.
	var modern := int(reg.get("format_version",0))==EVENING_VERSION
	var busy_index := Activity.faceit_busy_index(c) if modern else {}
	var day_now := int(c.get("day",1))
	var minute_now := int(c.get("calendar",{}).get("minute",480))
	for id in roster.duplicate():
		if id=="you":
			# Match the UI's normal eligibility at the draw too. In
			# particular, don't charge for a clash with an official game.
			if modern and (_human_occupied(c) or not load("res://scripts/career_calendar.gd").reason(c,"AIM_DUEL",true).is_empty()):
				_refund_entry(c,reg,"you")
				roster.erase("you")
			continue
		if modern:
			var owner:=Accounts.owner(c,str(id))
			if not owner.is_empty() and int(owner.get("npc_activity",{}).get("cup_checkin",-1))==int(reg["close"]):
				Activity.ledger(owner).erase("cup_checkin")
		var entrant := World.profile(c,str(id))
		var special_busy := false
		if Special.is_identity(str(id)):
			var day := int(c.get("day",1))
			var minute := int(c.get("calendar",{}).get("minute",480))
			special_busy = str(id) in World.live_ids(c) or Activity.dm_busy(c,str(id),day,minute)
		var occupied := modern and not entrant.is_empty() and (Activity.faceit_busy(c,str(id),busy_index) or Activity.dm_busy(c,str(id),day_now,minute_now) or Activity.aim_busy(entrant,day_now,minute_now) or not Activity.commitment(c,entrant,day_now,minute_now).is_empty())
		var unavailable := false
		if modern and int(reg.get("interest_version",0))>=3 and not entrant.is_empty() and not occupied:
			# Check actual starting availability, not merely the absence of
			# another live match. A real-life errand or work can intervene.
			unavailable=not Activity.can_train_aim(c,entrant,day_now,minute_now,busy_index,0)
			if not unavailable: unavailable=_map_conflict(c,str(id),_stamp(c))
		if entrant.is_empty() or Moderation.banned(c,str(id)) or Injuries.blocked(entrant,day_now) or Motivation.activity_weight(c,entrant,true,-1,recruitment_prize(reg))<=0.0 or special_busy or occupied or unavailable:
			_refund_entry(c,reg,str(id))
			roster.erase(id)
	if not modern and roster.size()<capacity:
		var rng := RandomNumberGenerator.new()
		rng.seed = int(reg["seed"])+9871
		if entry_fee(reg)==0:
			roster.append_array(Motivation._cup_candidates(c,rng,capacity-roster.size(),roster,prize_for(reg,true),int(reg.get("max_elo",0))))
	_start_registered_cup(c,reg)
