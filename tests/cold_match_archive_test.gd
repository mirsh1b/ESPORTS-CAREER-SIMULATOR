extends SceneTree
# Stored cards only. No NPC world generation, calendar, RNG or combat engine.
const Cold = preload("res://scripts/cold_match_archive.gd")
const Archive = preload("res://scripts/profile_match_archive.gd")
const Save = preload("res://scripts/save_manager.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var nested: Dictionary={}
	for i in 32: nested={"node":nested}
	assert(Cold._json_tree(nested))
	assert(not Cold._json_tree({"node":nested}))
	assert(not Cold._json_tree({"score":{"rating":INF}}))
	assert(not Cold._json_tree({"score":[{"rating":NAN}]}))
	assert(not Cold._json_tree({"score":{"unknown":Vector2.ZERO}}))
	assert(not Cold._json_tree({"score":{42:true}}))
	var frozen:={"card":{"board":[{"name":"test","rating":1.0}]}}
	Cold._freeze(frozen)
	assert(frozen.is_read_only() and frozen.card.is_read_only() and frozen.card.board.is_read_only() and frozen.card.board[0].is_read_only())
	var board: Array=[]
	for i in range(10):
		board.append({"id":"npc_%d"%i,"name":"Probe%d"%i,"team":int(i>=5),"kills":17,"deaths":10,"assists":4})
	var card := {"day":1,"map":"MIRAGE","our_score":16,"enemy_score":14,"scoreboard":board}
	var hot: Dictionary={}
	for i in range(1,101): hot[str(i)]=card.duplicate(true)
	var career := {"player_name":"Probe","elo":650,"day":1,"history":[{"profile_match_id":"100"}],"profile_match_archive":{"serial":100,"maps":hot,"identity_by_match":{"1":{"npc_0":{"account_uid":"original"}}},"dialogue_by_match":{"1":[[0,1,1,"CALM"]]}}}
	var storage: Dictionary=career["profile_match_archive"]
	Archive.prune(career)
	assert(hot.size()==1 and hot.has("100"))
	var state := Cold.live_state(career)
	assert(state["index"].size()==99 and state["pages"].size()==4)
	assert(Cold.record_for(storage,"1")["identity"]["npc_0"]["account_uid"]=="original")
	assert(Cold.record_for(storage,"1")["dialogue"]==[[0,1,1,"CALM"]])
	assert(Archive.resolve(career,"npc_0",{"profile_match_id":"1","map":"MIRAGE","score":"16:14","kills":17})==card)
	var before := career.duplicate(true)
	Archive.prune(career)
	assert(career==before,"Archiving must be idempotent")
	var manager := Save.new()
	root.add_child(manager)
	var snap := manager._career_snapshot(career)
	var page_id: String=state["index"]["1"]
	assert(is_same(Cold.live_state(snap)["pages"][page_id],state["pages"][page_id]))
	assert(is_same(Cold.live_state(snap)["index"],state["index"]) and state["index"].is_read_only())
	assert(is_same(Cold.live_state(snap)["pages"],state["pages"]) and state["pages"].is_read_only())
	var path := ProjectSettings.globalize_path("user://qa_cold_archive_%d.json"%Time.get_ticks_usec())
	manager.save_path=path
	assert(manager.queue_autosave(career))
	assert(await manager.flush_queued_saves())
	assert(state["pages"][page_id].has("zstd") and not state["pages"][page_id].has("records"))
	Cold.clear_cache()
	assert(Cold.card(storage,"1")==card)
	var first_metrics := Cold.cache_metrics()
	assert(first_metrics["pages"]==1 and first_metrics["misses"]==1)
	var detached := Cold.record_for(storage,"1")
	detached["card"]["map"]="MUTATED"
	assert(Cold.card(storage,"1")==card and Cold.cache_metrics()["hits"]>=2)
	for id in ["33","65","97"]:
		assert(not Cold.card(storage,id).is_empty())
	assert(Cold.cache_metrics()["pages"]<=Cold.CACHE_MAX_PAGES and Cold.cache_metrics()["raw_bytes"]<=Cold.CACHE_MAX_RAW)
	Cold.clear_cache()
	assert(Cold.cache_metrics()["pages"]==0)
	var restored := manager._read(path)
	assert(Cold.live_state(restored)["index"].size()==99)
	assert(Cold.card(restored["profile_match_archive"],"1")==card)
	var corrupted: Dictionary=restored.duplicate(true)
	var damaged: Dictionary=Cold.live_state(corrupted)["pages"][page_id]
	damaged["digest"]="0".repeat(64)
	assert(Cold.card(corrupted["profile_match_archive"],"1").is_empty())
	assert(Cold.card(restored["profile_match_archive"],"1")==card)
	# New pages must detach shared directories without altering older snapshots.
	var prior_index: Dictionary=state["index"]
	var prior_pages: Dictionary=state["pages"]
	prior_index.make_read_only()
	prior_pages.make_read_only()
	hot["101"]=card.duplicate(true)
	storage["serial"]=101
	Archive.prune(career)
	assert(not prior_index.has("101") and state["index"].has("101"))
	assert(not is_same(prior_pages,state["pages"]) and Cold.card(storage,"101")==card)
	career["day"]=2
	assert(manager.save_career(career))
	var latest:=manager._read(path)
	assert(int(latest["day"])==2 and not FileAccess.file_exists(path+".bak"))
	assert(Cold.live_state(latest)["index"].size()==state["index"].size())
	assert(Cold.card(latest["profile_match_archive"],"101")==card)
	for suffix in ["",".bak",".tmp",".bak.tmp",".pre_compression.bak"]:
		DirAccess.remove_absolute(path+suffix)
	manager.free()
	print("PASS: cold-page retention, private evidence, lazy match lookup, worker acknowledgement, standalone history")
	quit()
