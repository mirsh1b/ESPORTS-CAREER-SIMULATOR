extends SceneTree
const WorldDigest=preload("res://tests/world_json_digest.gd")
# Fixed dated records. No simulation or personal slots.
const Pages=preload("res://scripts/daily_stat_pages.gd")
const Daily=preload("res://scripts/mode_daily_stats.gd")
const Save=preload("res://scripts/save_manager.gd")
const Career=preload("res://scripts/dm_career.gd")
const Profile=preload("res://scripts/dm_profile_view.gd")
const Period=preload("res://scripts/dm_period_view.gd")
const ID:="npc_0000"

func _initialize() -> void:
	_run.call_deferred()

func _records(c: Dictionary,id: String) -> void:
	for n in range(1,92,3):
		Daily.dm(c.cybershoke,id,n,"AK-47",[5,4,3],15)
		Daily.dm_best(c.cybershoke,id,n,{"id":id,"name":"Игрок","weapon":"AK-47","map":"Dust2",
			"elo":900,"k":5,"d":4,"hs":3,"day":n,"combat_version":2})
		Daily.duel(c.aim_hub,id,n,"AWP",true,1500)
		Daily.cup(c.aim_hub,id,n,n%2==1,120)

func _readers(c: Dictionary) -> Array:
	return [Daily.report(c.aim_hub,ID,91,365),Daily.report(c.cybershoke,ID,91,365),
		Career.dm_window(c.cybershoke,ID,91,365),Profile.detail(c.cybershoke,ID,91),
		Period.daily(c.cybershoke,ID,91,365)]

func _run() -> void:
	var c:={"player_name":"Проба","elo":850,"day":91,"faceit_players":[],"identity_knowledge_v1":{},
		"cybershoke":{},"aim_hub":{}}
	for i in 260:
		var id:="npc_%04d"%i
		c.faceit_players.append({"id":id})
		_records(c,id)
	_records(c,"you")
	var dm: Dictionary=c.cybershoke.profile_days[ID]
	dm.days["1"]["arena_best"]={"k":9,"name":"Ω","weight":0.123456789012345}
	dm.days["4"]["future"]=[{"active":true}]
	dm.days["007"]={"weapons":{"future":[3,2,1,1]}}
	var original:=var_to_bytes(dm)
	var raw:=JSON.stringify(c,"",true,true)
	var before:=_readers(c)
	var start:=OS.get_static_memory_usage()
	for mode in Pages.MODES: Pages.compact_mode(c[mode])
	print("RAM_DAILY bytes_freed=",start-OS.get_static_memory_usage())
	assert(dm.days["1"] is Pages.Day and dm.days["61"] is Pages.Day)
	assert(dm.days["64"] is Dictionary and dm.days["4"] is Dictionary and dm.days["007"] is Dictionary)
	assert(c.cybershoke.profile_days.you.days["1"] is Dictionary)
	assert(var_to_bytes(Pages.portable_book(dm))==original)
	assert(before==_readers(c) and Save.StreamCheckpoint.fallback_json(c)==raw)
	assert(WorldDigest.calculate(c)==raw.sha256_text())
	var report:=Daily.report(c.cybershoke,ID,91,365)
	report.days["1"].weapons["AK-47"][0]=-1
	assert(var_to_bytes(Pages.portable_book(dm))==original)
	var save:=Save.new()
	root.add_child(save)
	var path:="user://daily_%d_%d.nrz"%[OS.get_process_id(),Time.get_ticks_usec()]
	save.save_path=path
	assert(save.queue_autosave(c))
	Daily.dm(c.cybershoke,ID,1,"AK-47",[2,0,1],10)
	Daily.duel(c.aim_hub,ID,1,"AWP",false,1600)
	assert(dm.days["1"].weapons["AK-47"]==[25,7,4,4])
	assert(c.aim_hub.profile_days[ID].days["1"].modes.AWP==[2,1])
	assert(await save.flush_queued_saves())
	assert(Save.Codec.read_dictionary(path)==JSON.parse_string(raw))
	var opened:=save._prepare_scene_slot(path,"")
	assert(opened.data.cybershoke.profile_days[ID].days["1"] is Pages.Day)
	assert(Pages.portable(opened.data)==JSON.parse_string(raw))
	print("PASS daily reports, independent views, private slot and in-flight late results")
	var snapshot:=save._autosave_snapshot(c)
	Pages.compact_person(c,ID,91)
	assert(snapshot.cybershoke.profile_days[ID].days["1"] is Dictionary and dm.days["1"] is Pages.Day)
	Daily.dm(c.cybershoke,ID,367,"AK-47",[5,4,3],15)
	assert(not dm.days.has("1") and snapshot.cybershoke.profile_days[ID].days.has("1"))
	var expected:=JSON.parse_string(JSON.stringify(Pages.portable(c),"",true,true)) as Dictionary
	paused=true
	assert(await save.queue_settled_save(c))
	assert(await save.flush_queued_saves())
	paused=false
	assert(Save.Codec.read_dictionary(path)==expected)
	c.erase("identity_knowledge_v1")
	expected.erase("identity_knowledge_v1")
	assert(save.save_career(c))
	assert(Save.Codec.read_dictionary(path)==expected)
	save.free()
	for suffix in ["",".archive-index.json",".size-report.json",".launcher-profile.json"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	print("PASS daily expiry, sealed directory, exit, NRZ2 and NRZ3")
	quit()
