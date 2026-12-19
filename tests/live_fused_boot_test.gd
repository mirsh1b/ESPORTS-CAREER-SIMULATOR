extends SceneTree

const Live := preload("res://scripts/live_faceit.gd")
const Match := preload("res://scripts/match_simulator.gd")
const Attributes := preload("res://scripts/player_attributes.gd")
const DAY := 33

var checks := 0
var failures := 0

func _initialize() -> void: call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("LIVE FUSED BOOT FAIL ",label)

func _room(n: int, elapsed: int, model: int) -> Dictionary:
	var rows: Array=[]
	for i in range(10):
		var player: Dictionary={"id":"npc_%04d"%(n*10+i),"name":"Cold %d/%d"%[n,i],
			"elo":983+i*97,"skill":37.0+i*4.3,"preferred_role":["AWP","IGL","ENTRY","RIFLER","SUPPORT"][i%5]}
		var dev:=Attributes.ensure(player)
		var age:=23.125 if i==0 else 34.375+float(i)*0.25
		dev["age"]=floori(age)
		dev["age_exact"]=age
		dev["birth_day"]=DAY-roundi(age*Attributes.YEAR_DAYS)
		dev["age_day"]=DAY
		dev["peak_age"]=23
		dev.erase("history_v1")
		dev.erase("history_version")
		if i in [3,7]: Attributes.record_history(player,DAY-3)
		rows.append(player)
	return {"id":"coldboot/%d"%n,"seed":397143+n*11,"rounds":elapsed,"finished":false,
		"career_input":{"day":DAY,"calendar":{"minute":1178}},
		"lobby":{"map":["MIRAGE","INFERNO","ANCIENT","NUKE","ANUBIS"][n%5],"round_balance_model":model,
			"rating_model_version":Match.RatingV2.CURRENT,"overtime_rules_version":Match.ScoreRules.CURRENT,
			"ours":rows.slice(0,5),"theirs":rows.slice(5,10),"our_avg":1177.0,"enemy_avg":1630.0,"auto_role_seed":493}}

func _state(sim: Match) -> Array:
	return [sim.result,sim.players,sim.score,sim.cohesion,sim.morale,sim.rng.state,sim.starts_ct,sim.finished,
		sim.pair_opportunities,sim.pair_trades,sim.pair_assists,sim.incident_history]

func _run() -> void:
	var mode:int=Live.Cuda.mode
	Live.Cuda.mode=0
	var mixed_legacy:=_room(6,0,7)
	mixed_legacy["lobby"]["rating_model_version"]=Match.RatingV2.LEGACY
	mixed_legacy["lobby"]["overtime_rules_version"]=Match.ScoreRules.LEGACY
	var rooms: Array=[_room(1,0,6),_room(2,0,7),_room(3,3,7),_room(4,0,5),_room(5,0,7),mixed_legacy]
	var before_bytes:=var_to_bytes(rooms)
	var ref:=Live.new()
	var candidate:=Live.new()
	ref.fuse_zero_round_boot=false
	candidate.fuse_zero_round_boot=true
	var worker_ready: Dictionary={}
	var expected_ready: Dictionary={}
	var baseline: Array=await ref._prepare_round_group_cooperative(rooms,0,rooms.size(),4,self,expected_ready)
	var optimized: Array=await candidate._prepare_round_group_cooperative(rooms,0,rooms.size(),4,self,worker_ready)
	_check(expected_ready.is_empty() and worker_ready.keys()==[rooms[0]["id"],rooms[1]["id"],rooms[4]["id"]],"only modern zero-round reservations fused in order")
	_check(candidate.fused_boot_round_count()==3,"three real first rounds executed on restore workers")
	_check(var_to_bytes(rooms)==before_bytes,"worker did not commit any persisted room field")
	for i in range(rooms.size()):
		var kind: Dictionary=rooms[i]
		var expected_sim: Match=baseline[i]
		var actual_sim: Match=optimized[i]
		if worker_ready.has(kind["id"]):
			_check(actual_sim.result["rounds"].size()==1,"exactly one private new round exists before publication")
			_check(candidate.cached_score_summary(kind)["round_count"]==0,"visible score remains the old settled one")
			var view:=candidate.cached_match_result(kind)
			# The old in-flight view moves the detached rounds Array to the
			# end of the dictionary. Compare the same public UI API, not the
			# internals of an engine which has not staged a view yet.
			ref._stage_view(str(kind["id"]),expected_sim)
			var expected_view:=ref.cached_match_result(kind)
			ref._release_view(str(kind["id"]))
			_check(var_to_bytes(view)==var_to_bytes(expected_view),"exact original in-flight view field order and content")
			_check(var_to_bytes(view["lobby"])==var_to_bytes(expected_sim.result["lobby"]),"coordinator-corrected history must still match raw serial lobby")
			view["lobby"]["ours"][0]["name"]="not an input"
			_check(actual_sim.result["lobby"]["ours"][0]["name"]!="not an input","visible lobby is detached")
		else:
			_check(var_to_bytes(_state(actual_sim))==var_to_bytes(_state(expected_sim)),"legacy/nonzero restore retains original path")
	await ref._play_round_group_cooperative(rooms,0,baseline,4,self,expected_ready)
	await candidate._play_round_group_cooperative(rooms,0,optimized,4,self,worker_ready)
	for i in range(rooms.size()):
		_check(var_to_bytes(_state(baseline[i]))==var_to_bytes(_state(optimized[i])),"joined trace, players and RNG are byte-exact")
		_check(candidate.cached_score_summary(rooms[i])["round_count"]==int(rooms[i]["rounds"])+1,"new round appears only after join")
	var overlap: Array=rooms.duplicate(true)
	# Same physical operator, different visible account slot.
	overlap[1]["lobby"]["ours"][0]["id"]="npc_alt_0010_1"
	_check(not Live._unique_cold_boot_reservations(overlap),"shared alias owner cannot fuse even across groups")
	var overlap_ready: Dictionary={}
	await Live.new()._prepare_round_group_cooperative(overlap,0,2,4,self,overlap_ready)
	_check(overlap_ready.is_empty(),"actual restore path did not preplay overlapping reservations")
	Live.Cuda.mode=mode
	print("LIVE FUSED BOOT ",checks," checks; ",failures," failures")
	quit(0 if failures==0 else 1)
