extends SceneTree
# Fixed storage fixture only. No world creation, calendar or matches.
const Save=preload("res://scripts/save_manager.gd")
const COUNT:=1495

func _initialize() -> void:
	_run.call_deferred()

func _fixture() -> Dictionary:
	var c:={"player_name":"Проба","elo":850,"day":120,"combat_history_recovery_v1":1,
		"faceit_players":[],"identity_knowledge_v1":{},"profile_match_archive":{"maps":{}}}
	for i in COUNT:
		var id:="npc_%04d"%i
		var history: Array=[]
		for n in 48:
			history.append({"day":n+1,"action":"Матч","form":float((i+n)%19)/32.0,
				"fatigue":float(n)/64.0,"strain":0.0,"confidence":0.5})
		c.faceit_players.append({"id":id,"elo":800+i,"condition":{"history":history}})
		var ledger: Dictionary={}
		for j in 8:
			var events: Dictionary={}
			var days: Dictionary={}
			for n in 16:
				var event:="match_%d_%d_%d"%[i,j,n]
				var sample:={"day":n+1,"event":event,"map":"Dust2","rating":float(i+n)/1024.0,
					"rating_model_version":3,"role":"RIFLER","kills":n+5,"headshots":n}
				events[event]=sample
				days[str(n+1)]=sample
			ledger["uid_%d"%j]={"last_day":16,"events":events,"days":days}
		# Include legacy and divergent entries, including a non-event day.
		var reply:={"day":1,"event":"ответ","kind":"COOPERATIVE"}
		var short:={"day":2,"event":"m","map":"Dust2","rating":1.5,"rating_model_version":3,"role":"AWP"}
		var replies:={"last_day":3,"events":{"ответ":reply,"m":short},
			"days":{"1":reply.duplicate(),"2":short,"3":{"day":3,"future":[i]}}}
		c.identity_knowledge_v1[id]={"_ranked_familiar_baseline":ledger,"_ranked_reply_baseline":{"known":replies}}
		c.profile_match_archive.maps[id]={"id":id,"score":[13,i%12],"notes":"Карта\n".repeat(90)}
	if OS.get_environment("SAVE_BENCH_ARCHIVE")=="1":
		var maps: Array=[]
		for i in 4096:
			var board: Array=[]
			for j in 10:
				board.append({"id":"npc_%04d"%((i*10+j)%COUNT),"team":j%2,"elo_before":800+i+j,
					"elo_after":810+i+j,"kills":i%20+j,"deaths":i%10+j,"assists":j,
					"rating":float(i+j)/2048.0,"headshots":j,"nickname":"Игрок %d"%j})
			maps.append({"map":"MIRAGE","day":i%120+1,"scoreboard":board,"id":str(i+1),"our_score":13,"enemy_score":i%12})
		c["world_prehistory"]={"version":2,"match_count":maps.size(),"maps":maps}
	return c

func _run() -> void:
	var phase:=OS.get_environment("SAVE_BENCH_PHASE")
	var named:=OS.get_environment("SAVE_BENCH_NAMED")=="1"
	var dir:=ProjectSettings.globalize_path("user://slot_bench_%d_%d"%[OS.get_process_id(),Time.get_ticks_usec()])
	assert(not DirAccess.dir_exists_absolute(dir))
	assert(DirAccess.make_dir_recursive_absolute(dir)==OK)
	var save:=Save.new()
	root.add_child(save)
	save.slot_directory=dir
	var path:=save.slot_path(1)
	var original:=dir.path_join("original.json")
	print("SLOT BENCH ",phase," building profiles=",COUNT," named=",named," archive=",OS.get_environment("SAVE_BENCH_ARCHIVE")=="1")
	var fixture:=_fixture()
	var receipt:=Save.StreamCheckpoint.new().write_checkpoint(original,fixture)
	assert(not receipt.is_empty() and Save.Codec.verify_digest(original,receipt.digest))
	print("SLOT BENCH ",phase," raw=",receipt.raw_bytes," bytes=",FileAccess.open(original,FileAccess.READ).get_length()," digest=",receipt.digest)
	fixture.clear()
	var output_digest:=""
	var loads: Array[int]=[]
	var exits: Array[int]=[]
	for trial in 6:
		assert(DirAccess.copy_absolute(original,path)==OK)
		var start:=Time.get_ticks_usec()
		assert(await save.open_slot_for_load(1))
		var ctx:=save._prepare_career_restore()
		var c: Dictionary=ctx.parsed
		# The full restore seals this archive before handing over the career.
		if c.has("world_prehistory"): save._prepare_prehistory(c)
		var loaded:=Time.get_ticks_usec()
		assert(c.faceit_players.size()==COUNT and c.identity_knowledge_v1.size()==COUNT)
		assert(c.faceit_players[-1].condition.history.size()==48)
		var book: Dictionary=c.identity_knowledge_v1.npc_1494._ranked_familiar_baseline.uid_7
		assert(is_same(book.days["16"],book.events["match_1494_7_15"]))
		var replies: Dictionary=c.identity_knowledge_v1.npc_1494._ranked_reply_baseline.known
		assert(is_same(replies.days["1"],replies.events["ответ"]) and replies.days["3"].future==[1494.0])
		if c.has("world_prehistory"):
			assert(c.world_prehistory.maps.size()==4096 and c.world_prehistory.maps[-1].scoreboard[-1].is_read_only())
		if named: c[&"world_seed"]="seed"
		c.elo=851.0
		book.days["16"].kills=99.0
		paused=true
		var exit_start:=Time.get_ticks_usec()
		assert(await save.queue_settled_save(c))
		assert(await save.flush_queued_saves())
		var finish:=Time.get_ticks_usec()
		paused=false
		var digest:=FileAccess.get_sha256(path)
		print("SLOT RESULT ",phase," trial=",trial," load_us=",loaded-start," exit_us=",finish-exit_start," sha256=",digest)
		if trial>0:
			assert(digest==output_digest)
			loads.append(loaded-start)
			exits.append(finish-exit_start)
		else:
			output_digest=digest
			var reopened:=Save.Codec.read_dictionary(path)
			assert(reopened==Save.StreamCheckpoint.string_root(c) and reopened.elo==851)
		ctx.clear()
		c.clear()
	loads.sort()
	exits.sort()
	print("SLOT MEDIAN ",phase," named=",named," load_us=",loads[2]," exit_us=",exits[2])
	# Outside timings: the private parallel reader must reject a bad digest
	# even after decoding all rows, then open the intact recovery candidate.
	assert(DirAccess.copy_absolute(path,path+".bak")==OK)
	var file:=FileAccess.open(path,FileAccess.READ_WRITE)
	assert(file!=null)
	file.seek(12)
	file.store_8(120)
	file.close()
	var recovery:=save._prepare_primary_load(path,true)
	assert(recovery.get("path")==path+".bak" and recovery.get("digest")==output_digest)
	assert(recovery.data.elo==851 and recovery.data.identity_knowledge_v1.npc_1494._ranked_familiar_baseline.uid_7.days["16"].kills==99)
	print("SLOT RECOVERY ",phase," ok")
	save.free()
	for name in DirAccess.get_files_at(dir): DirAccess.remove_absolute(dir.path_join(name))
	DirAccess.remove_absolute(dir)
	print("PASS slot I/O ",phase)
	quit()
