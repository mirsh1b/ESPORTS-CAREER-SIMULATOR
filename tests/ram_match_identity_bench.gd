extends SceneTree
# Fixed archived rosters, no simulation. Use this same file on both revisions.
const Save=preload("res://scripts/save_manager.gd")
const MATCHES:=3200
const PLAYERS:=1495

func _initialize() -> void:
	_run.call_deferred()

func _fixture() -> Dictionary:
	var matches: Dictionary={}
	for i in MATCHES:
		var team: Dictionary={}
		for j in 10:
			var number:=(10*i+j)%PLAYERS
			var id:="npc_%04d"%number
			team[id]={"account_uid":"faceit_primary_"+id,"operator_id":id,"owner_id":id,
				"slot":id,"nick":"Игрок %d"%number}
		matches[str(i+1)]=team
		if (i+1)%800==0: print("RAM_MATCH_BATCH ",i+1,"/",MATCHES)
	var people: Array=[]
	for i in PLAYERS: people.append({"id":"npc_%04d"%i})
	return {"player_name":"Проверка","elo":850,"day":1,"faceit_players":people,
		"identity_knowledge_v1":{},"profile_match_archive":{"maps":{},"identity_by_match":matches}}

func _hash(c: Dictionary) -> String:
	return JSON.stringify(c.profile_match_archive,"",true,true).sha256_text()

func _mark(stage: String,t: int) -> void:
	print("RAM_MATCH_ID ",JSON.stringify({"phase":OS.get_environment("SAVE_BENCH_PHASE"),
		"stage":stage,"elapsed_us":Time.get_ticks_usec()-t,"matches":MATCHES,
		"memory_bytes":OS.get_static_memory_usage(),"peak_bytes":OS.get_static_memory_peak_usage()}))

func _check() -> bool:
	var path:=ProjectSettings.globalize_path("user://ram_stamps_%d_%d.nrz"%[OS.get_process_id(),Time.get_ticks_usec()])
	var save:=Save.new()
	root.add_child(save)
	save.save_path=path
	var t:=Time.get_ticks_usec()
	var c:=_fixture()
	_mark("fixture",t)
	t=Time.get_ticks_usec()
	var snapshot:=save._autosave_snapshot(c)
	_mark("snapshot",t)
	assert(snapshot==c)
	var digest:=_hash(c)
	c.profile_match_archive.identity_by_match["1"].npc_0000.nick="Новый ник"
	c.profile_match_archive.identity_by_match.erase("2")
	assert(_hash(snapshot)==digest and _hash(c)!=digest)
	if not save._write_disk(path,snapshot): return false
	print("RAM_MATCH_FILE ",FileAccess.get_sha256(path))
	c.clear()
	snapshot.clear()
	save.free()
	save=Save.new()
	root.add_child(save)
	t=Time.get_ticks_usec()
	var loaded: Dictionary=save._prepare_primary_load(path,true).data
	_mark("loaded",t)
	t=Time.get_ticks_usec()
	var again:=save._autosave_snapshot(loaded)
	_mark("loaded_snapshot",t)
	assert(_hash(loaded)==digest and _hash(again)==digest)
	again.clear()
	t=Time.get_ticks_usec()
	again=save._autosave_snapshot(loaded)
	_mark("repeat",t)
	loaded.profile_match_archive.identity_by_match.erase("1")
	assert(_hash(again)==digest)
	print("RAM_MATCH_DIGEST ",digest)
	save.free()
	if DirAccess.remove_absolute(path)!=OK: return false
	print("PASS RAM_MATCH_ID")
	return true

func _run() -> void:
	quit(0 if _check() else 1)
