extends SceneTree

const Batch = preload("res://scripts/npc_match_batch.gd")
const Save = preload("res://scripts/save_manager.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var players: Array = []
	for i in range(10):
		players.append({"id":"fixture_%02d"%i,"name":"Probe%d"%i,"elo":1300+i*10,"skill":45.0+i})
	var jobs: Array = []
	for seed_value in range(12):
		jobs.append(Batch.job(players.slice(0,5),players.slice(5,10),"MIRAGE",7120+seed_value))
	var sync_batch := Batch.new()
	var serial: Array = sync_batch.run(jobs,false,true)
	var async_batch := Batch.new()
	var smooth: Array = await async_batch.run_cooperative(jobs,self,true)
	assert(serial.size()==12 and smooth==serial,"Yielding and worker order must not alter any round.")
	var rounds := 0
	for result in smooth:
		assert(int(result["our_score"])+int(result["enemy_score"])==result["rounds"].size())
		for entry in result["rounds"]:
			assert(entry["events"] is Array and not entry["events"].is_empty())
			rounds += 1
	var save := Save.new()
	var path := "user://smooth_save_probe_%d.json"%Time.get_ticks_usec()
	save.save_path = path
	var career := {"player_name":"Probe","elo":650,"probe":{"value":1}}
	assert(save.queue_autosave(career))
	career["probe"]["value"] = 2
	assert(save._finish_autosave(true))
	assert(int(save._read(path)["probe"]["value"])==1,"Worker must own an immutable snapshot.")
	assert(save.queue_autosave(career))
	career["probe"]["value"] = 3
	assert(save.save_career(career),"Explicit save must serialize after pending autosave.")
	assert(int(save._read(path)["probe"]["value"])==3)
	assert(not FileAccess.file_exists(path+".bak"))
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	save.free()
	print("PASS: identical full round ledgers across cooperative scheduling, ",rounds," rounds; isolated ordered autosaves")
	quit(0)
