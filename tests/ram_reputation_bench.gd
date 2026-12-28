extends SceneTree
# Fixed records, no matches or calendar ticks. Use the same script in fresh
# debug processes on both revisions with SAVE_BENCH_PHASE=before or after.
const Parties=preload("res://scripts/npc_parties.gd")
const Save=preload("res://scripts/save_manager.gd")
const COUNT:=512
const EVENTS:=128
const FIELD=Parties.REPUTATION_HISTORY

func _initialize() -> void:
	_run.call_deferred()

func _measure(stage: String,start: int) -> int:
	var now:=Time.get_ticks_usec()
	print("RAM_REPUTATION ",JSON.stringify({"phase":OS.get_environment("SAVE_BENCH_PHASE"),
		"stage":stage,"profiles":COUNT,"events_per_profile":EVENTS,"elapsed_us":now-start,
		"memory_bytes":OS.get_static_memory_usage(),"peak_bytes":OS.get_static_memory_peak_usage()}))
	return now

func _player(i: int) -> Dictionary:
	var player:={"id":"npc_%04d"%i}
	for n in EVENTS:
		var date:=1+floori(n*(0.5+(i%101)*0.01))
		if n==32 and i%7==0: Parties.sanction({},player,date,false)
		else: Parties.record_ranked(player,25,date)
	return player

func _run() -> void:
	var save:=Save.new()
	root.add_child(save)
	var path:=ProjectSettings.globalize_path("user://reputation_%d.nrz"%OS.get_process_id())
	save.save_path=path
	var people: Array=[]
	var career:={"player_name":"Проверка","elo":850,"day":201,"faceit_players":people}
	if not OS.get_cmdline_user_args().has("--legacy"): career["identity_knowledge_v1"]={}
	var start:=_measure("start",Time.get_ticks_usec())
	for i in COUNT:
		var player:=_player(i)
		assert(player[FIELD].size()==EVENTS)
		people.append(player)
		if (i+1)%128==0: _measure(str(i+1),start)
	start=Time.get_ticks_usec()
	var snapshot:=save._autosave_snapshot(career,save._roster_cache(career))
	_measure("snapshot",start)
	assert(snapshot==career)
	for player in people: Parties.record_ranked(player,-25,201)
	assert(save._write_disk(path,snapshot))
	print("RAM_REPUTATION file_sha256=",FileAccess.get_sha256(path))
	snapshot.clear()
	people.clear()
	save.free()
	save=Save.new()
	root.add_child(save)
	start=_measure("released",Time.get_ticks_usec())
	var loaded: Dictionary=save._prepare_primary_load(path,true).data
	start=_measure("loaded",start)
	assert(loaded.faceit_players.size()==COUNT)
	var again:=save._autosave_snapshot(loaded,save._roster_cache(loaded))
	_measure("reloaded_snapshot",start)
	assert(again==loaded)
	for i in COUNT:
		var expected: Dictionary=JSON.parse_string(JSON.stringify(_player(i),"",true,true))
		assert(loaded.faceit_players[i]==expected)
	save.free()
	assert(DirAccess.remove_absolute(path)==OK)
	DirAccess.remove_absolute(path+".size-report.json")
	print("PASS RAM_REPUTATION_BENCH")
	quit()
