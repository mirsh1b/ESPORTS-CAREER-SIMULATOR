extends "res://scripts/aim_hub/common.gd"

# A player final advances one map per action, so the existing calendar charges
# exactly one duel's time and energy and persists the series between maps.
static func final_series(cup: Dictionary) -> Dictionary:
	var series: Dictionary = cup.get("final_series",{}) if cup.get("final_series",{}) is Dictionary else {}
	var remaining: Array = cup.get("remaining",[])
	if remaining.size()!=2:
		return {}
	var maps: Array = series.get("maps",[]) if series.get("maps",[]) is Array else []
	var score := [0,0]
	var valid: Array = []
	if str(series.get("a",""))==str(remaining[0]) and str(series.get("b",""))==str(remaining[1]):
		for map_result in maps:
			if not map_result is Dictionary or valid.size()>=3 or maxi(score[0],score[1])>=2:
				break
			var a_score := int(map_result.get("our_score",-1))
			var b_score := int(map_result.get("enemy_score",-1))
			var timeline = map_result.get("rounds",[])
			if mini(a_score,b_score)<0 or maxi(a_score,b_score)!=13 or mini(a_score,b_score)>=13 or not timeline is Array or timeline.size()!=a_score+b_score:
				break
			# JSON loads numeric array entries as floats. Validate their values,
			# then restore integer round IDs before counting or replaying maps.
			var normalized: Array = []
			for round_winner in timeline:
				if not Schema.compatible(round_winner,0) or (float(round_winner)!=0.0 and float(round_winner)!=1.0):
					break
				normalized.append(int(round_winner))
			if normalized.size()!=timeline.size() or normalized.count(0)!=a_score or normalized.count(1)!=b_score:
				break
			var restored: Dictionary = map_result.duplicate(true)
			restored["rounds"] = normalized
			score[0 if a_score>b_score else 1] += 1
			valid.append(restored)
	return {"a":str(remaining[0]),"b":str(remaining[1]),"wins":score,"maps":valid}

static func _series_map(a: Dictionary,b: Dictionary,cup: Dictionary,stage: int,index: int,map_index: int) -> Dictionary:
	return simulate(a,b,str(cup["mode"]),int(cup["seed"])+stage*100+index+map_index*1009)

# A worker owns one task, including its RNG and result. Resolve attributes
# and form on the coordinator in pairing order before releasing the profiles.
class DuelTask:
	var sa: float
	var sb: float
	var av: float
	var bv: float
	var seed_value: int
	var a: String
	var b: String
	var name: String
	var mode: String
	var result: Dictionary={}

static func _prepare_duel(a: Dictionary,b: Dictionary,mode: String,seed_value: int) -> DuelTask:
	if a.is_empty() or b.is_empty() or not mode in MODES: return null
	var task:=DuelTask.new()
	var prior_a: Variant=a.get("development")
	var prior_b: Variant=b.get("development")
	var reuse_a: bool=not a.has("day") and prior_a is Dictionary and prior_a.get("history_version")==1
	var reuse_b: bool=not b.has("day") and prior_b is Dictionary and prior_b.get("history_version")==1
	task.sa=power(a,mode)+Form.modifier(Form.ensure(a))*0.65
	task.sb=power(b,mode)+Form.modifier(Form.ensure(b))*0.65
	# power() has already normalized each development ledger. No yield,
	# practice or roster publication can intervene before these reads.
	# Fresh, legacy and player-owned profiles keep the second age/history pass.
	task.av=float((a.development if reuse_a else Attributes.ensure(a)).get("consistency",50.0))
	task.bv=float((b.development if reuse_b else Attributes.ensure(b)).get("consistency",50.0))
	task.a=str(a.get("id","you"))
	task.b=str(b.get("id","you"))
	task.name=str(b.get("name",b.get("player_name","")))
	task.mode=mode
	task.seed_value=seed_value
	return task

static func _seed_duel(task: DuelTask) -> Dictionary:
	if task==null: return {}
	var rng:=RandomNumberGenerator.new()
	rng.seed=task.seed_value
	var sa:=task.sa+rng.randfn(0.0,5.0-task.av*0.035)
	var sb:=task.sb+rng.randfn(0.0,5.0-task.bv*0.035)
	return {"rng":rng,"seed":task.seed_value,"sa":sa,"sb":sb,"score":[0,0],"rounds":[],"momentum":0.0,"a":task.a,"b":task.b,"name":task.name,"mode":task.mode,"map":map_for_mode(task.mode,task.seed_value)}

static func create_duel_session(a: Dictionary,b: Dictionary,mode: String,seed_value: int) -> Dictionary:
	return _seed_duel(_prepare_duel(a,b,mode,seed_value))

# Only for fresh NPC duels. Interactive rounds can be paused, restored
# or request cosmetic events, and keep the full per-round validation.
static func _run_duel_task(task: DuelTask) -> void:
	if task==null: return
	var session:=_seed_duel(task)
	var rng: RandomNumberGenerator=session.rng
	var difference:=float(session.sa)-float(session.sb)
	var momentum:=0.0
	var score: Array=session.score
	var rounds: Array=session.rounds
	while score[0]<13 and score[1]<13:
		var winner:=_duel_winner(rng,difference,momentum)
		score[winner]+=1
		momentum=_duel_momentum(momentum,winner)
		rounds.append(winner)
	session.momentum=momentum
	task.result=duel_result(session)

static func _duel_winner(rng: RandomNumberGenerator,difference: float,momentum: float) -> int:
	var chance:=1.0/(1.0+exp(-(difference+momentum)/22.0))
	return 0 if rng.randf()<clampf(chance,0.08,0.92) else 1

static func _duel_momentum(momentum: float,winner: int) -> float:
	return clampf(momentum*0.6+(1.2 if winner==0 else -1.2),-3.0,3.0)

# Cosmetic kill-cam details use an independent seed. They never consume the
# match RNG, so scores, Elo and every existing duel outcome remain unchanged.
static func _duel_visual_damage(weapon: String, zone: String) -> int:
	var weapon_damage: Dictionary = DUEL_DAMAGE_PER_SHOT.get(weapon,DUEL_DAMAGE_PER_SHOT["RIFLE"])
	var damage := maxi(1,int(weapon_damage.get(zone,weapon_damage.get("BODY",27))))
	# A leg hit is never lethal in one bullet. AWP body hits also need a follow-up.
	if zone == "LEGS" or (weapon == "AWP" and zone == "BODY"):
		damage = mini(damage,DUEL_TARGET_HP-1)
	return damage

static func _duel_round_visual_event(session: Dictionary, winner: int) -> Dictionary:
	var rounds: Array = session.get("rounds", [])
	var round_number := rounds.size()
	var mode := str(session.get("mode", "RIFLE"))
	var event_rng := RandomNumberGenerator.new()
	var event_seed := posmod(int(session.get("seed", 1)) * 104729 + round_number * 13007 + 7919, 2147483647) + 1
	event_rng.seed = event_seed
	# The lobby has exactly three duel classes; never invent individual gun models.
	var weapon := mode if mode in MODES else "RIFLE"
	var zone_roll := event_rng.randf()
	var zone := "BODY"
	if mode == "AWP":
		zone = "HEAD" if zone_roll < 0.62 else ("BODY" if zone_roll < 0.92 else "LEGS")
	elif mode == "PISTOL":
		zone = "HEAD" if zone_roll < 0.28 else ("BODY" if zone_roll < 0.93 else "LEGS")
	else:
		zone = "HEAD" if zone_roll < 0.31 else ("BODY" if zone_roll < 0.93 else "LEGS")
	var damage_per_shot := _duel_visual_damage(weapon,zone)
	var shots := maxi(1,ceili(float(DUEL_TARGET_HP)/float(damage_per_shot)))
	var total_damage := mini(DUEL_TARGET_HP,damage_per_shot*shots)
	return {"round":round_number,"winner":winner,"loser":1-winner,"mode":mode,"weapon":weapon,"zone":zone,"shots":shots,"damage_per_shot":damage_per_shot,"total_damage":total_damage,"target_hp":DUEL_TARGET_HP,"reaction_ms":event_rng.randi_range(145,285)}

# A single shared round engine keeps live duels and background NPC matches deterministic.
static func play_duel_round(session: Dictionary) -> int:
	if session.is_empty(): return -1
	var rng_value: Variant = session.get("rng")
	if not rng_value is RandomNumberGenerator: return -1
	var score: Array = session.get("score",[])
	if score.size()!=2 or maxi(int(score[0]),int(score[1]))>=13: return -1
	var rng: RandomNumberGenerator = rng_value
	var sa := float(session.get("sa",0.0))
	var sb := float(session.get("sb",0.0))
	var momentum := float(session.get("momentum",0.0))
	var winner:=_duel_winner(rng,sa-sb,momentum)
	score[winner] = int(score[winner])+1
	momentum=_duel_momentum(momentum,winner)
	var timeline: Array = session.get("rounds",[])
	timeline.append(winner)
	session["score"] = score
	session["rounds"] = timeline
	session["momentum"] = momentum
	if bool(session.get("visual_events_enabled", false)):
		session["last_event"] = _duel_round_visual_event(session, winner)
	return winner

static func duel_finished(session: Dictionary) -> bool:
	var score: Array = session.get("score",[])
	return score.size()==2 and maxi(int(score[0]),int(score[1]))>=13

static func duel_result(session: Dictionary) -> Dictionary:
	if not duel_finished(session): return {}
	var score: Array = session.get("score",[])
	var timeline: Array = session.get("rounds",[])
	var counted := [0,0]
	for raw in timeline:
		if raw not in [0,1] or maxi(counted[0],counted[1])>=13: return {}
		counted[int(raw)]+=1
	if counted[0]!=int(score[0]) or counted[1]!=int(score[1]) or maxi(counted[0],counted[1])!=13: return {}
	var result := {"a":str(session.get("a","you")),"b":str(session.get("b","you")),"name":str(session.get("name","")),"mode":str(session.get("mode","RIFLE")),"map":str(session.get("map",map_for_mode(str(session.get("mode","RIFLE")),0))),"our_score":int(score[0]),"enemy_score":int(score[1]),"won":int(score[0])>int(score[1]),"rounds":timeline.duplicate()}
	if str(session.get("session_kind",""))=="CUP":
		for key in ["cup_seed","cup_stage","cup_map"]: result[key]=session.get(key,-1)
	return result

static func _play_session_to_end(session: Dictionary) -> Dictionary:
	if session.is_empty(): return {}
	while not duel_finished(session):
		if play_duel_round(session)<0: break
	return duel_result(session)

static func simulate(a: Dictionary,b: Dictionary,mode: String,seed_value: int) -> Dictionary:
	return _play_session_to_end(create_duel_session(a,b,mode,seed_value))
