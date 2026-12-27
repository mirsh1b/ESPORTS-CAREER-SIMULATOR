extends SceneTree
# Fixed records only. Dates are fixture values, no calendar or match runs.
const Attributes=preload("res://scripts/player_attributes.gd")
const Pages=preload("res://scripts/npc_history_pages.gd")
const Save=preload("res://scripts/save_manager.gd")
const COUNT:=512
const SAMPLES:=90
const BRANCH:="_ranked_familiar_baseline"

func _initialize() -> void:
	_run.call_deferred()

func _measure(stage: String,started: int) -> int:
	var now:=Time.get_ticks_usec()
	print("RAM_CAREER ",JSON.stringify({"phase":OS.get_environment("SAVE_BENCH_PHASE"),
		"stage":stage,"elapsed_us":now-started,"memory_bytes":OS.get_static_memory_usage(),
		"peak_bytes":OS.get_static_memory_peak_usage(),"profiles":COUNT,"samples_per_profile":SAMPLES}))
	return now

func _person(i: int) -> Dictionary:
	var p:={"id":"npc_%04d"%i,"skill":45.0+i%20}
	var data:=Attributes.ensure(p,p.id)
	var events: Array=[]
	for j in SAMPLES:
		data.attributes.aim+=0.000123456789*(1+(i+j)%4)
		if j%4==0: data.maps.MIRAGE+=0.0123456789
		data.age_day=j+1
		Attributes.record_history(p,j+1)
		events.append({"day":j+1,"action":"REST","confidence":50.0,"strain":0.0,"form":j*0.1,"fatigue":0.5})
	p["condition"]={"history":events}
	return p

func _observer(i: int) -> Dictionary:
	var ledger: Dictionary={}
	for j in 12:
		var days: Dictionary={}
		var events: Dictionary={}
		for n in 8:
			var key:=str(1+i*96+j*8+n)
			var row:={"day":n+1,"event":key,"map":"NUKE","rating":1.25,"rating_model_version":2,
				"role":"RIFLER","kills":10+n,"headshots":n}
			days[str(n+1)]=row
			events[key]=row
		ledger["uid_"+str(j)]={"last_day":8,"days":days,"events":events}
	return {BRANCH:ledger}

func _digest(c: Dictionary,normalize: bool=false) -> String:
	var ctx:=HashingContext.new()
	assert(ctx.start(HashingContext.HASH_SHA256)==OK)
	for p in c.faceit_players:
		var pair:=[Pages.portable_profile(p),c.identity_knowledge_v1[p.id]]
		# Compare to the ordinary full-precision JSON reader (numbers as floats).
		if normalize: pair=JSON.parse_string(JSON.stringify(pair,"",true,true))
		assert(ctx.update(JSON.stringify(pair,"",true,true).to_utf8_buffer())==OK)
	return ctx.finish().hex_encode()

func _run() -> void:
	var save:=Save.new()
	root.add_child(save)
	var path:=ProjectSettings.globalize_path("user://ram_%d_%d.nrz"%[OS.get_process_id(),Time.get_ticks_usec()])
	save.save_path=path
	var c:={"player_name":"Проверка","elo":850,"day":SAMPLES,"faceit_players":[],"identity_knowledge_v1":{}}
	var start:=_measure("start",Time.get_ticks_usec())
	for i in COUNT:
		var p:=_person(i)
		c.faceit_players.append(p)
		c.identity_knowledge_v1[p.id]=_observer(i)
		if (i+1)%128==0: print("RAM_BATCH ",i+1,"/",COUNT," memory_bytes=",OS.get_static_memory_usage())
	start=_measure("fixture",start)
	# Apply the real archive policy on a detached roster, as on private load.
	var before:=_digest(c,true)
	start=Time.get_ticks_usec()
	var restore:=Save.HistorySnapshot.Restore.new()
	restore.compact=true
	restore.finish(c)
	start=_measure("roster",start)
	assert(before==_digest(c,true))
	start=Time.get_ticks_usec()
	var snapshot:=save._autosave_snapshot(c,save._roster_cache(c))
	start=_measure("snapshot",start)
	assert(snapshot==c)
	assert(save._write_disk(path,snapshot))
	snapshot.clear()
	start=_measure("saved",start)
	var file:=FileAccess.open(path,FileAccess.READ)
	print("RAM_FILE bytes=",file.get_length())
	file.close()
	c.clear()
	save.free()
	save=Save.new()
	root.add_child(save)
	start=_measure("released",start)
	var loaded: Dictionary=save._prepare_primary_load(path,true).data
	_measure("loaded",start)
	assert(loaded.faceit_players.size()==COUNT and loaded.identity_knowledge_v1.size()==COUNT)
	var digest:=_digest(loaded)
	print("RAM_DIGEST source=",before," readback=",digest)
	assert(before==digest)
	for i in COUNT:
		var actual: Dictionary=loaded.faceit_players[i]
		assert(Pages.portable_profile(actual)==JSON.parse_string(JSON.stringify(_person(i),"",true,true)))
		assert(loaded.identity_knowledge_v1[actual.id]==JSON.parse_string(JSON.stringify(_observer(i),"",true,true)))
	save.free()
	assert(DirAccess.remove_absolute(path)==OK)
	print("PASS RAM_CAREER")
	quit()
