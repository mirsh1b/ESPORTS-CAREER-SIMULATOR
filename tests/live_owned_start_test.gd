extends SceneTree

const Live := preload("res://scripts/live_faceit.gd")
const Match := preload("res://scripts/match_simulator.gd")
const DAY := 49
const AT := (DAY-1)*1440+1160

var checks := 0
var failures := 0

func _initialize() -> void: call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("LIVE OWNED START FAIL ",label)

func _room(n: int) -> Dictionary:
	var teams: Array=[[],[]]
	for i in range(10):
		var profile: Dictionary={"id":"npc_%04d"%(17+n*10+i),"name":"Boot %d/%d"%[n,i],
			"elo":845+i*154,"skill":31.0+i*5.8,"preferred_role":["RIFLER","IGL","SUPPORT","AWP","ENTRY"][i%5],
			"condition":{"form":37.0+i*5.1,"fatigue":10.5+i*4.25,"confidence":70.0-i*4.5,"sleep_debt":float(i),
				"dm_warmup":{"end":AT-12,"day":DAY,"minutes":21,"combat":18}},
			"ranked_psychology":{"reaction":["CHASE","REST","TRAIN","",""][i%5],"until":DAY+2,"losses":3+i%5},
			"dynamic_career":{"motivation":22.5+i*6.9},"role_skills":{"AWP":41.5+i*5.7},"matches":22+i*101}
		if i in [3,6]:
			var dev:=Match.Attributes.ensure(profile)
			dev["age_exact"]=36.375
			dev["peak_age"]=23
			dev.erase("history_v1")
			if i==3: Match.Attributes.record_history(profile,DAY-2)
		teams[int(i>=5)].append(profile)
	var id_map: Array=["MIRAGE","INFERNO","ANCIENT","NUKE","ANUBIS"]
	var lobby: Dictionary={"map":id_map[n%5],"ours":teams[0],"theirs":teams[1],"auto_role_seed":4231+n,
		"our_avg":1153.0,"enemy_avg":1824.0,"match_start":AT,"simulation_day":DAY,"warmup_policy":1+n%3,
		"round_balance_model":6+n%2,"rating_model_version":Match.RatingV2.CURRENT,
		"overtime_rules_version":Match.ScoreRules.CURRENT,"party_groups":[[teams[0][0]["id"],teams[0][1]["id"]]]}
	if n%3==0: Match.CSMeta.freeze(lobby,DAY)
	return lobby

func _state(sim: Match) -> Array:
	return [sim.result,sim.players,sim.score,sim.starts_ct,sim.rng.state,sim.cohesion,sim.morale,sim.grief_plan,sim.match_chat_state]

func _run() -> void:
	var warmups := 0
	var tilted := 0
	var career: Dictionary={"player_name":"A disconnected human","day":DAY,"calendar":{"minute":1195},"elo":2459,"skill":97.2,
		"preferred_role":"AWP","role_skills":{"AWP":95.9},"condition":{"form":100.0,"fatigue":56.0},
		"dynamic_career":{"motivation":100.0},"ranked_psychology":{"reaction":"CHASE","until":DAY+4}}
	var original_career:=var_to_bytes(career)
	for n in range(10):
		var lobby:=_room(n)
		var snap:=var_to_bytes(lobby)
		var reference:=Match.new()
		var candidate:=Match.new()
		reference.native_round_enabled=false
		candidate.native_round_enabled=false
		candidate.owned_live_context=Live._has_owned_live_context(lobby)
		candidate.compact_owned_live_start=true
		reference.start_match(career.duplicate(true),lobby["map"],601778+n,lobby)
		candidate.start_owned_match(career.duplicate(true),lobby["map"],601778+n,lobby.duplicate(true))
		_check(candidate.used_compact_live_start,"actual owned route used")
		_check(var_to_bytes(_state(reference))==var_to_bytes(_state(candidate)),"identical frozen start, attrs, roster, form and RNG")
		_check(var_to_bytes(lobby)==snap and var_to_bytes(career)==original_career,"no persisted input was writable through either engine")
		for row in candidate.result["scoreboard"]:
			warmups+=int(float(row["dm_warmup"])>0.0)
			tilted+=int(float(row["tilt_strength"])>0.0)
		for i in range(6):
			_check(var_to_bytes(reference.play_round())==var_to_bytes(candidate.play_round()),"same accepted round event and economy trace")
			_check(var_to_bytes(_state(reference))==var_to_bytes(_state(candidate)),"same engine after round and RNG advance")
	_check(warmups>0 and tilted>0,"fixture exercises actual warmup and rank psychology, not default-only values")
	var invalid:=_room(6)
	invalid["ours"][0]["id"]="you"
	_check(not Live._has_owned_live_context(invalid),"human never qualifies")
	invalid["ours"][0]["id"]=invalid["theirs"][0]["id"]
	_check(not Live._has_owned_live_context(invalid),"duplicate raw role keys never qualify")
	var preplanned:=_room(9)
	Match.RoleSystem.prepare(preplanned,"",false,"",preplanned["map"])
	var legacy_snapshot:=Match.new()
	legacy_snapshot.owned_live_context=true
	legacy_snapshot.compact_owned_live_start=true
	legacy_snapshot.start_owned_match(career.duplicate(true),preplanned["map"],441,preplanned)
	_check(not legacy_snapshot.used_compact_live_start,"already planned lobby keeps original startup path")
	print("LIVE OWNED START ",checks," checks; ",failures," failures; warmups=",warmups," tilted=",tilted)
	quit(0 if failures==0 else 1)
