extends SceneTree
# Cold cooperative LIVE restore uses the production replay/snapshot methods.
# This fixture uses synthetic, JSON-round-tripped rooms, never a user slot.
const Live = preload("res://scripts/live_faceit.gd")
const Match = preload("res://scripts/match_simulator.gd")
const Batch = preload("res://scripts/npc_match_batch.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const DAY := 317
const START := (DAY-1)*1440+1110
const MAPS := ["MIRAGE","INFERNO","ANCIENT","NUKE","ANUBIS"]

func _initialize() -> void:
	call_deferred("_run")

func _require(ok: bool, message: String) -> bool:
	if not ok:
		printerr("LIVE_COOP_LEGACY_FAIL ",message)
		quit(1)
	return ok

func _profile(room: int, n: int, supplied_history: bool) -> Dictionary:
	var p: Dictionary={"id":"restore_probe_%02d_%d"%[room,n],"name":"Probe %d/%d"%[room,n],
		"skill":51.0+float(n)*1.75,"elo":1070+n*63,"preferred_role":["RIFLER","AWP","SUPPORT","ENTRY","IGL"][n%5],
		"condition":{"fatigue":float(n*3)}}
	var data:=Attributes.ensure(p)
	# Exercise the nontrivial age-ceiling pow(), between decline start and 40.
	# Also include a young negative control in every room.
	var age:=23.50 if n==2 else 32.375+float((13*room+n)%27)/5.0
	data["age"]=floori(age)
	data["age_exact"]=age
	data["birth_day"]=DAY-roundi(age*Attributes.YEAR_DAYS)
	data["age_day"]=DAY
	data["peak_age"]=24
	data.erase("history_v1")
	data.erase("history_version")
	if supplied_history:
		Attributes.record_history(p,DAY-21)
		Attributes.record_history(p,DAY-7)
	return p

func _fixture() -> Array:
	var rooms: Array=[]
	var models: Array[int]=[0,1,2,3,4,5,6,Match.ROUND_BALANCE_VERSION]
	for room in range(models.size()):
		var people: Array=[]
		for n in range(10): people.append(_profile(room,n,n==1 or n==6))
		var map_name: String=MAPS[room%MAPS.size()]
		var item:=Batch.job(people.slice(0,5),people.slice(5,10),map_name,91200+room)
		var lobby: Dictionary=item["lobby"]
		lobby["map"]=map_name
		lobby["match_start"]=START-3*(7+room%5)
		lobby["simulation_day"]=DAY
		lobby["party_ids"]=[]
		lobby["party_groups"]=[[people[0]["id"],people[1]["id"]]]
		# Normal compact input has no diary. Add representative older saved
		# lobbies that already supplied their own history, and a tilted aged NPC
		# whose private fighter development can be detached from the lobby.
		for n in range(10):
			var member: Dictionary=lobby["ours" if n<5 else "theirs"][n%5]
			if n==1 or n==6:
				member["development"]["history_v1"]=people[n]["development"]["history_v1"].duplicate(true)
				member["development"]["history_version"]=1
			if n==3:
				member["ranked_psychology"]={"reaction":"CHASE","until":DAY+2,"losses":6,"recovery_wins":0}
		if models[room]!=0:
			lobby["round_balance_model"]=models[room]
			lobby["rating_model_version"]=Match.RatingV2.LEGACY if room%2==0 else Match.RatingV2.CURRENT
			lobby["overtime_rules_version"]=Match.ScoreRules.LEGACY if room<4 else Match.ScoreRules.CURRENT
		rooms.append({"id":"legacy/%d"%room,"seed":item["seed"],"rounds":7+room%5,"lobby":lobby,
			"career_input":{"day":DAY,"elo":1259,"skill":48.0,"preferred_role":"RIFLER",
				"calendar":{"minute":1015},"condition":{"fatigue":13.0}}})
	return rooms

func _oracle(room: Dictionary) -> Match:
	# Do not call Live._start_engine(), Live._restore_engine() or the
	# coordinator's development correction from this reference path.
	var lobby: Dictionary=room["lobby"].duplicate(true)
	if not lobby.has("round_balance_model"): lobby["round_balance_model"]=1
	if not lobby.has("rating_model_version"): lobby["rating_model_version"]=Match.RatingV2.LEGACY
	if not lobby.has("overtime_rules_version"): lobby["overtime_rules_version"]=Match.ScoreRules.LEGACY
	var source: Dictionary=room["career_input"].duplicate(true)
	var sim:=Match.new()
	sim.start_match(source,str(lobby["map"]),int(room["seed"]),lobby)
	for _round in range(int(room["rounds"])):
		if sim.finished: break
		sim.play_round()
	return sim

func _digest(value: Variant) -> String:
	return JSON.stringify(value,"",true,true).sha256_text()

func _digest_sim(sim: Match) -> String:
	return _digest([sim.result,sim.players,sim.rng.state,sim.finished,sim.starts_ct])

func _history_probe(room: Dictionary, expected: Match) -> bool:
	var owned: Dictionary=expected.result["lobby"].duplicate(true)
	var rows: Array=owned["ours"]
	var rebuilt: Array=rows[0]["development"]["history_v1"]
	var supplied: Array=rows[1]["development"]["history_v1"]
	var young: Array=rows[2]["development"]["history_v1"]
	if rebuilt.size()!=1 or supplied.size()!=3 or young.size()!=1: return false
	if float(rows[0]["development"]["age_exact"])<=Attributes.AgeModel.decline_start(rows[0]["development"]): return false
	if float(rows[2]["development"]["age_exact"])>=Attributes.AgeModel.decline_start(rows[2]["development"]): return false
	var old_ceiling:=float(rebuilt[0]["age_ceiling"])
	rebuilt[0]["age_ceiling"]=old_ceiling+0.125
	supplied[0]["age_ceiling"]=float(supplied[0]["age_ceiling"])+0.125
	young[0]["age_ceiling"]=float(young[0]["age_ceiling"])+0.125
	var keep_supplied:=_digest(supplied)
	var keep_young:=_digest(young)
	var frozen:=_digest(room["lobby"])
	# Injected discrepancy, not a claim that the Linux host reproduces
	# the Windows rounding issue. Only the derived aged row may be repaired.
	Live.CombatSnapshot.finish_lobby_history(room["lobby"],owned)
	return float(rebuilt[0]["age_ceiling"])==old_ceiling and _digest(supplied)==keep_supplied and _digest(young)==keep_young and _digest(room["lobby"])==frozen

func _run() -> void:
	await process_frame
	var contract:=OS.get_environment("FTL_EXPECT_LIVE_NATIVE")
	var core_ready:=ClassDB.class_exists(&"NRNativeCoreV1")
	var round_ready:=ClassDB.class_exists(&"NRNativeRoundV1")
	var native_ready:=core_ready and round_ready and Live.Activity.native_daily_enabled
	var expected_native:=contract=="1"
	var exact_backend:=core_ready==expected_native and round_ready==expected_native and Live.Activity.native_daily_enabled==expected_native
	if not _require(contract in ["","0","1"] and (contract=="" or exact_backend),"native backend does not match test configuration"): return
	seed(5283917)
	var expected_rng:=randi()
	seed(5283917)
	var decoded: Variant=JSON.parse_string(JSON.stringify(_fixture(),"",true,true))
	if not _require(decoded is Array and decoded.size()==8,"room JSON roundtrip"): return
	var rooms: Array=decoded
	var frozen:=_digest(rooms)
	var serial: Array[Match]=[]
	for index in range(rooms.size()):
		var room: Dictionary=rooms[index]
		var sim:=_oracle(room)
		var model:=int(room["lobby"].get("round_balance_model",1))
		if not _require(sim.result["rounds"].size()==int(room["rounds"]) and not sim.finished and sim.round_balance_model==model and float(sim.result["scoreboard"][3]["tilt_strength"])>0.0,"serial fixture room/model/tilt "+str(index)): return
		serial.append(sim)
	if not _require(_history_probe(rooms[0],serial[0]),"derived history repair or supplied diary isolation"): return
	var live:=Live.new()
	var already_cached:=live.engine(rooms.back())
	if not _require(_digest_sim(already_cached)==_digest_sim(serial.back()),"mixed cache fixture"): return
	var sampled: Dictionary={"hidden":0,"leaks":0}
	var watch:=func() -> void:
		for room in rooms:
			if not live._restoring_ids.has(str(room["id"])): continue
			sampled["hidden"]+=1
			if not live.cached_score_summary(room).is_empty() or not live.cached_match_result(room).is_empty(): sampled["leaks"]+=1
	process_frame.connect(watch)
	var completed_before:=int(Live.Scheduler.metrics()["completed_jobs"])
	var restored:=await live._prepare_round_group_cooperative(rooms,0,rooms.size(),4,self)
	process_frame.disconnect(watch)
	var worker_jobs:=int(Live.Scheduler.metrics()["completed_jobs"])-completed_before
	if not _require(restored.size()==rooms.size() and worker_jobs==rooms.size()-1 and live._restoring_ids.is_empty() and sampled["leaks"]==0 and _digest(rooms)==frozen,"real cooperative cold restore/hidden view/frozen slots"): return
	for index in range(rooms.size()):
		var replayed: Match=restored[index]
		if not _require(is_same(replayed,live.engine(rooms[index])) and _digest_sim(replayed)==_digest_sim(serial[index]),"byte/full round/RNG mismatch at restore "+str(index)): return
	if not _require(is_same(restored.back(),already_cached),"cached room was needlessly replaced"): return

	# A private speculative round may complete before the UI reads it.
	# Until the normal group transition, keep using the last committed result.
	var career: Dictionary={"live_faceit":{"active":rooms},"_calendar_checkpoint_inflight":true}
	live.begin_segment_round(career,START,3)
	var early: Dictionary=live._early_round
	if not _require(not early.is_empty() and not early["rooms"].is_empty(),"early room path not reached"): return
	await Live.Scheduler.finish_cooperative(early["handle"],self)
	for index in range(rooms.size()):
		var visible:=live.match_result(rooms[index])
		if not _require(_digest(visible)==_digest(serial[index].result),"early result escaped before ordered publish "+str(index)): return
	var played:=live._validate_early_round(early,career["live_faceit"],START,3,true)
	live._early_round={}
	if not _require(played.size()==early["rooms"].size(),"early replay lost/duplicated accepted room"): return
	await live._play_round_group_cooperative(rooms,0,restored,4,self,played)
	for index in range(rooms.size()):
		serial[index].play_round()
		var replayed: Match=restored[index]
		if not _require(replayed.result["rounds"].size()==int(rooms[index]["rounds"])+1 and _digest_sim(replayed)==_digest_sim(serial[index]),"once-only next-round trace/RNG mismatch "+str(index)): return
	var duplicated:=rooms.slice(0,2).duplicate(true)
	duplicated[1]["id"]=duplicated[0]["id"]
	var empty:=Live.new()
	var skipped:=await empty._prepare_round_group_cooperative(duplicated,0,duplicated.size(),4,self)
	if not _require(skipped.is_empty() and empty.simulators.is_empty() and empty._restoring_ids.is_empty() and live._round_views.is_empty() and _digest(rooms)==frozen and randi()==expected_rng,"duplicate room or writer/global RNG leak"): return
	print("LIVE_COOP_LEGACY_PASS ",JSON.stringify({"legacy_versions":[1,2,3,4,5],"implicit_legacy":true,
		"modern_versions":[6,Match.ROUND_BALANCE_VERSION],"workers_completed_cold":worker_jobs,
		"rooms":rooms.size(),"speculative_joined":played.size(),"placeholder_samples":sampled["hidden"],
		"synthetic_history_skew_repaired":true,"saved_rooms_sha256":frozen,"native_core_active":native_ready}))
	quit(0)
