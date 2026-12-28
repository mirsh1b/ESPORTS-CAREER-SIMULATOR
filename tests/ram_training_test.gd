extends SceneTree
# Fixed observations only. Dates are fixture values, no calendar or match runs.
const Training=preload("res://scripts/npc_training_plan.gd")
const Snapshot=preload("res://scripts/profile_history_snapshot.gd")
const Rows=preload("res://scripts/career_row_codec.gd")

func _entry(i: int) -> Dictionary:
	return {"profile_match_id":"map_%d"%i,"rounds":21,"won":i%3!=0,"rating":0.915+i*0.000123456789,
		"kills":14,"deaths":11,"opening_win":2,"opening_loss":1}

func _fixture(i: int) -> Dictionary:
	var player:={"id":"npc_%04d"%i}
	for n in 96: Training.observe(player,_entry(n),n+1)
	return player

func _isolation() -> bool:
	var player:=_fixture(0)
	var live: Dictionary=player.adaptive_training
	var captured:=Snapshot.profile(player)
	var saved: Dictionary=captured.adaptive_training
	assert(player==captured and live.matches.size()==96 and live.recent_matches.size()==30)
	assert(not is_same(live.matches,saved.matches) and not is_same(live.recent_matches,saved.recent_matches))
	assert(not is_same(live.match_ids,saved.match_ids) and not is_same(live.plan,saved.plan))
	assert(is_same(live.matches[0],saved.matches[0]) and saved.matches[0].is_read_only())
	assert(is_same(live.matches.back(),saved.recent_matches.back()))
	var before:=var_to_bytes(captured)
	Training.observe(player,_entry(96),97)
	Training.observe(player,_entry(96),97)
	assert(live.matches.size()==97 and live.recent_matches.front().day==68)
	live.plan["future"]={"minutes":4}
	live.matches[0]={}
	live.recent_matches.clear()
	assert(before==var_to_bytes(captured))
	print("RAM_TRAINING live and delayed snapshot OK")
	return true

func _loaded() -> bool:
	var player:=_fixture(1)
	var decoded: Array=[JSON.parse_string(Rows.encode(Rows.PLAYERS,player))]
	if not Rows.restore(Rows.PLAYERS,decoded): return false
	var restored: Dictionary=decoded[0]
	var expected: Dictionary=JSON.parse_string(JSON.stringify(player,"",true,true))
	assert(restored==expected)
	var recent: Array=restored.adaptive_training.recent_matches
	recent[0].rating+=0.1
	expected.adaptive_training.recent_matches[0].rating+=0.1
	var before:=var_to_bytes(restored)
	Snapshot.Restore.seal_loaded(restored)
	assert(before==var_to_bytes(restored))
	var matches: Array=restored.adaptive_training.matches
	assert(not is_same(matches[-30],recent[0]) and is_same(matches.back(),recent.back()))
	assert(matches.front().is_read_only() and recent[0].is_read_only())
	var captured:=Snapshot.profile(restored)
	assert(is_same(captured.adaptive_training.matches[0],matches[0]))
	for p in [restored,expected]:
		Training.observe(p,_entry(97),92)
		Training.observe(p,_entry(0),100)
	assert(restored==expected and before==var_to_bytes(captured))
	print("RAM_TRAINING round trip, late result and duplicate OK")
	return true

func _imports() -> bool:
	var mutable: Dictionary=_fixture(2).adaptive_training.matches.back().duplicate()
	var unknown: Dictionary[String,Variant]={}
	unknown.assign(mutable)
	unknown["rating"]=[{"value":1}]
	unknown.make_read_only()
	var custom:={"future":{"value":3}}
	var player:={"adaptive_training":{"matches":[mutable,unknown,custom],"recent_matches":[unknown,["old"]]}}
	var saved:=Snapshot.profile(player)
	var before:=var_to_bytes(saved)
	mutable.rating+=0.1
	unknown.rating[0].value=2
	custom.future.value=4
	player.adaptive_training.recent_matches[1][0]="new"
	assert(before==var_to_bytes(saved) and not mutable.is_read_only())
	var parsed: Dictionary=JSON.parse_string(JSON.stringify(player))
	Snapshot.Restore.seal_loaded(parsed)
	assert(parsed.adaptive_training.matches[0].is_read_only())
	assert(not parsed.adaptive_training.matches[1].is_read_only())
	assert(not parsed.adaptive_training.matches[2].is_read_only())
	print("RAM_TRAINING mutable imports and nested extensions OK")
	return true

func _memory() -> bool:
	var career:={"faceit_players":[]}
	for i in 128: career.faceit_players.append(_fixture(i))
	var start:=OS.get_static_memory_usage()
	var ordinary:=career.duplicate(true)
	var baseline:=OS.get_static_memory_usage()-start
	print("RAM_TRAINING phase=before profiles=128 observations=12288 snapshot_bytes=",baseline)
	ordinary.clear()
	start=OS.get_static_memory_usage()
	var shared:=Snapshot.career(career)
	var used:=OS.get_static_memory_usage()-start
	print("RAM_TRAINING phase=after profiles=128 observations=12288 snapshot_bytes=",used)
	assert(shared==career)
	if baseline>0: assert(used<baseline)
	return true

func _initialize() -> void:
	var ok:=_isolation() and _loaded() and _imports() and _memory()
	if ok: print("PASS RAM_TRAINING")
	quit(0 if ok else 1)
