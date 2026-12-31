extends SceneTree

# Static historical columns only. No calendar ticks or simulated matches.
const Save=preload("res://scripts/save_manager.gd")
const Pages=preload("res://scripts/npc_history_pages.gd")
const Daily=preload("res://scripts/mode_daily_stats.gd")
const COUNT:=1495
const DAYS:=320

func _initialize() -> void:
	_run.call_deferred()

func _roster() -> Array:
	var history: Array=[]
	for i in DAYS:
		history.append({"day":i+1,"ovr":50,"age":19,"potential":80,"consistency":55,
			"age_ceiling":29,"peak_age":24,"peak_ovr":67,"training_sessions":i,
			"training_pace":1.0,"pro_game_xp":2*i,"attributes":{"aim":50+i/512.0},
			"maps":{"MIRAGE":55.+i/1024.}})
	var development:={"history_v1":history}
	Pages.roll(development,"history_v1")
	var roster: Array=[]
	for i in COUNT:
		var person:={"id":"npc_%04d"%i,"elo":800+i,"development":development.duplicate(true)}
		Pages.seal_snapshot_pages(person)
		roster.append(person)
	return roster

func _run() -> void:
	var manager:=Save.new()
	root.add_child(manager)
	var folder:=ProjectSettings.globalize_path("user://late_exit_%d_%d"%[OS.get_process_id(),Time.get_ticks_usec()])
	assert(DirAccess.make_dir_recursive_absolute(folder)==OK)
	manager.slot_directory=folder
	var path:=manager.slot_path(1)
	manager.save_path=path
	var c:={"day":DAYS,"elo":1150,"player_name":"Проверка","faceit_players":_roster(),"identity_knowledge_v1":{}}
	c["cybershoke"]={"profile_days":{}}
	c["aim_hub"]={"profile_days":{}}
	for i in 256:
		var id:="npc_%04d"%i
		var dates:Dictionary={}
		for d in DAYS:
			dates[str(d+1)]={"weapons":{"AK-47":[d,2,1,1]},"played":d}
		c.cybershoke.profile_days[id]={"days":dates,"last":DAYS}
		Save.StreamCheckpoint.DailyPages.compact_book(c.cybershoke.profile_days[id],DAYS)
	Daily.duel(c.aim_hub,"npc_0000",DAYS,"AWP",true,1500)
	print("EXIT_HISTORY profiles=",COUNT," history_days=",DAYS)
	assert(manager.queue_autosave(c))
	assert(await manager.flush_queued_saves())
	var original:=FileAccess.get_sha256(path)
	assert(not original.is_empty())
	print("EXIT_HISTORY autosave verified")
	paused=true
	var start:=Time.get_ticks_msec()
	assert(await manager.queue_settled_save(c))
	var captured:=Time.get_ticks_msec()
	assert(await manager.flush_queued_saves())
	var saved:=Time.get_ticks_msec()
	assert(FileAccess.get_sha256(path)==original)
	print("EXIT_HISTORY capture_ms=",captured-start," total_ms=",saved-start)
	# Same length correction inside a packed field and one hot row edit.
	var page:Dictionary=c.faceit_players[24].development[Pages.FIELD][0]
	var aim:PackedFloat64Array=page.attributes.aim
	aim[1]=42.5
	c.faceit_players[-1].elo=3333
	c.cybershoke.profile_days.npc_0000.last=321
	Daily.dm(c.cybershoke,"npc_0001",DAYS,"AK-47",[5,4,3],15)
	Daily.duel(c.aim_hub,"npc_0000",DAYS,"AWP",false,1550)
	start=Time.get_ticks_msec()
	assert(await manager.queue_settled_save(c))
	assert(await manager.flush_queued_saves())
	print("EXIT_HISTORY changed_ms=",Time.get_ticks_msec()-start)
	paused=false
	var reopened:=manager._prepare_primary_load(path,true).data as Dictionary
	assert(reopened.day==DAYS and reopened.faceit_players.size()==COUNT)
	assert(reopened.faceit_players[-1].elo==3333)
	assert(reopened.cybershoke.profile_days.npc_0000.last==321)
	assert(reopened.cybershoke.profile_days.npc_0001.days["320"].weapons["AK-47"]==[334.0,7.0,5.0,4.0])
	assert(reopened.aim_hub.profile_days.npc_0000.days["320"].modes.AWP==[2.0,1.0])
	var corrected:=Pages.portable_profile(reopened.faceit_players[24])
	assert(corrected.development.history_v1.size()==DAYS)
	assert(corrected.development.history_v1[0].attributes.aim==42.5)
	assert(Pages.growth_at(reopened.faceit_players[25].development,1).attributes.aim==50.)
	manager.free()
	for file in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	print("PASS EXIT_HISTORY unchanged checkpoint and same-length corrections")
	quit()
