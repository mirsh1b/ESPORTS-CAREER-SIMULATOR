extends SceneTree
# File-only regression fixture. No world generation, NPC time or matches.
const Cold = preload("res://scripts/cold_match_archive.gd")
const Archive = preload("res://scripts/profile_match_archive.gd")
const Save = preload("res://scripts/save_manager.gd")
const Stream = preload("res://scripts/career_checkpoint_stream.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var env_key: String="NR_ENABLE_DISK_COLD_PAGES"
	var prior_env:=OS.get_environment(env_key)
	var had_env:=OS.has_environment(env_key)
	OS.set_environment(env_key,"1")
	var base:=ProjectSettings.globalize_path("user://qa_disk_cold_%d.json"%Time.get_ticks_usec())
	var manager:=Save.new()
	root.add_child(manager)
	manager.save_path=base
	var board: Array=[]
	for i in range(10):
		board.append({"id":"npc_%d"%i,"name":"Probe%d"%i,"team":int(i>=5),"kills":17,"deaths":10,"assists":4})
	var card: Dictionary={"day":1,"map":"MIRAGE","our_score":16,"enemy_score":14,"scoreboard":board}
	var hot: Dictionary={}
	for i in range(1,161): hot[str(i)]=card.duplicate(true)
	var career: Dictionary={"player_name":"DiskProbe","elo":650,"day":1,"profile_match_archive":{"serial":160,"maps":hot,"identity_by_match":{"1":{"npc_0":{"account_uid":"original"}}},"dialogue_by_match":{"1":[[0,1,1,"CALM"]]}}}
	Archive.prune(career)
	var storage: Dictionary=career["profile_match_archive"]
	var cold:=Cold.live_state(career)
	var id: String=cold["index"]["1"]
	assert(manager.save_career(career))
	var original: Dictionary=cold["pages"][id]
	assert(Cold.is_disk_page(original) and not original.has("zstd"))
	assert(not Cold.has_disk_pages(manager._read(base)))
	Cold.clear_cache()
	assert(Cold.card(storage,"1")==card)
	assert(Cold.record_for(storage,"1")["identity"]["npc_0"]["account_uid"]=="original")
	assert(Cold.record_for(storage,"1")["dialogue"]==[[0,1,1,"CALM"]])
	# Multiple saves rebase the current locator; an older owned snapshot
	# remains readable through the shared locator in the current file.
	var snap:=manager._career_snapshot(career)
	career["day"]=2
	assert(manager.save_career(career))
	assert(not is_same(original,cold["pages"][id]))
	Cold.clear_cache()
	assert(Cold.card(snap["profile_match_archive"],"1")==card)
	assert(Cold.card(storage,"1")==card)
	career["day"]=3
	assert(manager.save_career(career))
	assert(Cold.card(manager._read(base)["profile_match_archive"],"1")==card)
	assert(not FileAccess.file_exists(base+".bak"))
	Cold.clear_cache()
	assert(Cold.card(snap["profile_match_archive"],"1")==card)
	# Bad shapes must not trigger the generic JSON Object fallback.
	storage[123]="legacy"
	assert(Stream.new().write_checkpoint(base+".bad",career).is_empty())
	storage.erase(123)
	# If the backing file disappears, the writer must refuse to commit a
	# placeholder instead of history, even on the ordinary fallback path.
	assert(DirAccess.rename_absolute(base,base+".hold")==OK)
	Cold.clear_cache()
	assert(not manager.save_career(career))
	assert(not FileAccess.file_exists(base))
	assert(DirAccess.rename_absolute(base+".hold",base)==OK)
	assert(Cold.card(storage,"1")==card)
	if had_env: OS.set_environment(env_key,prior_env)
	else: OS.unset_environment(env_key)
	Cold.clear_cache()
	for suffix in ["",".bak",".tmp",".bak.tmp",".bad",".archive-index.json",".size-report.json",".launcher-profile.json",".pre_compression.bak"]:
		DirAccess.remove_absolute(base+suffix)
	manager.free()
	print("PASS: disk cold locators, portable checkpoints, rebase, snapshot continuity, private evidence and failed-write safety")
	quit()
