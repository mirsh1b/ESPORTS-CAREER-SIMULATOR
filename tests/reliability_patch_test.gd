extends SceneTree
const H = preload("res://scripts/npc_career_history.gd")
const Save = preload("res://scripts/save_manager.gd")
const Schema = preload("res://scripts/save_schema.gd")
var events: Array = []
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var s := Save.new()
	root.add_child(s)
	s.save_finished.connect(func(path: String, ok: bool): events.append([path,ok]))
	var base := "user://failure_probe_%d" % Time.get_ticks_usec()
	var f := FileAccess.open(base, FileAccess.WRITE)
	assert(f!=null)
	f.store_string("block directory")
	f.close()
	s.save_path = base.path_join("save.json")
	var c := {"player_name":"Probe", "elo":1000, "day":1}
	assert(s.queue_autosave(c))
	assert(not s._finish_autosave(true))
	assert(s.has_save_failure() and not s.retry_due())
	assert(events==[[s.save_path,false]])
	assert(DirAccess.remove_absolute(ProjectSettings.globalize_path(base))==OK)
	# Wait on the same monotonic wall clock as the save retry gate, not simulation delta.
	var retry_deadline := Time.get_ticks_msec() + Save.RETRY_DELAY_MS + 5000
	while not s.retry_due() and Time.get_ticks_msec() < retry_deadline:
		await process_frame
	assert(s.retry_due(),"Save retry did not become available after its real backoff")
	c["day"]=2
	assert(s.queue_autosave(c))
	assert(s._finish_autosave(true))
	assert(not s.has_save_failure() and events[-1]==[s.save_path,true])
	assert(int(s._read(s.save_path)["day"])==2)
	c["day"]=3
	assert(s.save_career(c))
	assert(int(s._read(s.save_path)["day"])==3 and not FileAccess.file_exists(s.save_path+".bak"))
	assert(Save.Codec.write_text(s.save_path+".bak",JSON.stringify({"player_name":"Probe","elo":1000,"day":2})))
	assert(DirAccess.remove_absolute(ProjectSettings.globalize_path(s.save_path))==OK)
	assert(int(s._read_recoverable(s.save_path)["day"])==2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(s.save_path+".bak"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(base))
	s.queue_free()
	print("PASS save failure notification, backoff, latest snapshot retry, backup recovery")
	var p := {"id":"npc_0","elo":1000,"skill":35.0,"career_chronicle":{"version":1,"since":1,"samples":[[1,900,300],[8,950,320]],"wages":450,"prizes":50,"teams":[[1,"A"]],"phases":[[1,"NORMAL"]],"best":[],"paid_day":8,"prize_events":{}}}
	var before := H.report({"day":8},p)
	H.pack_existing(p)
	assert(p["career_chronicle"]["samples"] is PackedInt32Array)
	assert(H.report({"day":8},p)==before)
	var snapshot := p.duplicate(true)
	H.sample(p,15)
	assert(snapshot["career_chronicle"]["samples"].size()==6)
	var restored: Dictionary = JSON.parse_string(JSON.stringify(p))
	H.pack_existing(restored)
	var restored_report := H.report({"day":15},restored)
	var original_report := H.report({"day":15},p)
	assert(restored_report["samples"]==original_report["samples"])
	assert(int(restored_report["teams"][0][0])==1 and restored_report["teams"][0][1]=="A" and restored_report["wages"]==450 and restored_report["prizes"]==50 and restored_report["phases"][0][1]=="NORMAL")
	var legacy_save := {"player_name":"Legacy", "elo":1000, "day":8,"faceit_players":[snapshot],"npc_generations":{"retired":{"npc_0":snapshot.duplicate(true)}}}
	var migrated := Schema.normalize(legacy_save)
	assert(migrated["faceit_players"][0]["career_chronicle"]["samples"] is PackedInt32Array)
	assert(migrated["npc_generations"]["retired"]["npc_0"]["career_chronicle"]["samples"].size()==6)
	var a := {"day":10,"world_prehistory":{"maps":[{"day":-2,"rows":[{"id":"npc_0","elo_before":800,"elo_after":810,"rating":1.0,"kills":20}]}]}}
	var b := {"day":10,"world_prehistory":{"maps":[{"day":-2,"rows":[{"id":"npc_0","elo_before":1200,"elo_after":1210,"rating":1.0,"kills":20}]}]}}
	assert(H.report(a,p)["samples"][0][1]==800)
	assert(H.report(b,p)["samples"][0][1]==1200)
	assert(H.report(a,p)["samples"][0][1]==800)
	print("PASS legacy migration, packed snapshot isolation, JSON roundtrip, retired data, cache isolation")
	quit()
