extends SceneTree
# Fixed file data only. No generated world, match or calendar.
const Attributes=preload("res://scripts/player_attributes.gd")
const Pages=preload("res://scripts/npc_history_pages.gd")
const Manager=preload("res://scripts/save_manager.gd")
const Rows=preload("res://scripts/career_row_codec.gd")
const Codec=preload("res://scripts/career_save_codec.gd")

func _initialize() -> void: _run.call_deferred()

func _fixture() -> Dictionary:
	var p:={"id":"npc_archive","skill":53.0}
	var growth:=Attributes.ensure(p,p.id)
	var events: Array=[]
	for day in range(1,151):
		if day!=18:
			growth.attributes.aim+=0.000123456789
			if day%5==0: growth.maps.MIRAGE+=0.000000000123
			Attributes.record_history(p,day)
		for action in ["REST","TRAIN"]:
			events.append({"day":day,"action":action,"form":50.0+sin(day),"fatigue":0.0,"strain":0.01,"confidence":50})
	p["condition"]={"history":events,"history_schema_version":1}
	var roster: Array=[p]
	for i in 127: roster.append({"id":"npc_%04d"%i})
	return {"player_name":"Проверка","elo":1000,"day":150,"faceit_players":roster,"identity_knowledge_v1":{}}

func _run() -> void:
	var manager:=Manager.new()
	root.add_child(manager)
	var dir:=ProjectSettings.globalize_path("user://npc_archive_%d"%Time.get_ticks_usec())
	assert(DirAccess.make_dir_recursive_absolute(dir)==OK)
	manager.slot_directory=dir
	var path:=manager.slot_path(1)
	manager.save_path=path
	var source:=_fixture()
	var original: Dictionary=JSON.parse_string(JSON.stringify(source,"",true,true))
	var wire: Array=JSON.parse_string(Rows.encode(Rows.PLAYERS,source.faceit_players[0]))
	assert(Rows.validate_players([wire]))
	var bad:=wire.duplicate(true)
	var growth: Array=bad[1]["development.history_v1"][1][0]
	assert(growth[0]==Pages.GROWTH_TAG)
	growth[2][0]=0
	assert(not Rows.validate_players([bad]) and not Rows.restore(Rows.PLAYERS,[bad]))
	# Keep the invalid offset check for the original JSON column format too.
	bad=wire.duplicate(true)
	var legacy:=Pages.read_pages(bad[1]["development.history_v1"][1],true)
	bad[1]["development.history_v1"][1]=JSON.parse_string(JSON.stringify(legacy,"",true,true))
	bad[1]["development.history_v1"][1][0].attributes.aim[2]=0
	assert(not Rows.validate_players([bad]) and not Rows.restore(Rows.PLAYERS,[bad]))
	bad=wire.duplicate(true)
	bad[1]["condition.history"][1][0].action.pop_back()
	assert(not Rows.validate_players([bad]) and not Rows.restore(Rows.PLAYERS,[bad]))
	var imported: Dictionary=original.faceit_players[0].duplicate(true)
	imported.condition.history[0]["extra"]=[{"value":100}]
	Pages.roll_profile(imported)
	assert(not Pages.packed(imported.condition))
	assert(manager._write_disk(path,source))
	assert(not Pages.packed(source.faceit_players[0].development))
	assert(Codec.read_dictionary(path)==original)
	var live: Dictionary=manager._prepare_primary_load(path,true).data
	var p: Dictionary=live.faceit_players[0]
	assert(Pages.packed(p.development) and Pages.packed(p.condition))
	assert(p.development.history_v1.size()==30 and p.condition.history.size()==60)
	assert(Pages.first_day(p.development,18,150)==19)
	assert(Pages.portable_profile(p)==original.faceit_players[0])
	for day in [1,17,18,19,120,121,150]:
		assert(Attributes.history_at(p.development,day)==Attributes.history_at(original.faceit_players[0].development,day))
	var detached:=Attributes.history_at(p.development,10)
	detached.attributes.aim=-100
	assert(Attributes.history_at(p.development,10).attributes.aim>0)
	var snapshot:=manager._career_snapshot(live)
	var short:=live.duplicate()
	short.faceit_players=[p]
	short.npc_generations={"retired":{"old":p}}
	var fallback: Dictionary=JSON.parse_string(Manager.StreamCheckpoint.fallback_json(short))
	assert(fallback.faceit_players[0]==original.faceit_players[0])
	assert(fallback.npc_generations.retired.old==original.faceit_players[0])
	for day in range(151,221): Attributes.record_history(p,day)
	Pages.roll_profile(p)
	assert(p.development[Pages.FIELD].size()==2)
	assert(Attributes.history_at(p.development,143).day==143)
	assert(manager.queue_autosave(live))
	assert(manager._finish_autosave(true))
	var expected:=Pages.portable_profile(p)
	assert(Codec.read_dictionary(path).faceit_players[0]==JSON.parse_string(JSON.stringify(expected,"",true,true)))
	p.development.attributes.aim+=1.0
	Attributes.record_history(p,18)
	Attributes.record_history(p,10)
	assert(Attributes.history_at(p.development,10).attributes.aim==p.development.attributes.aim)
	assert(Attributes.history_at(p.development,18).day==18)
	assert(Attributes.history_at(p.development,19)==Attributes.history_at(original.faceit_players[0].development,19))
	assert(Pages.portable_profile(snapshot.faceit_players[0])==original.faceit_players[0])
	Pages.roll_profile(p)
	expected=Pages.portable_profile(p)
	live["npc_generations"]={"retired":{"old":snapshot.faceit_players[0]}}
	paused=true
	assert(await manager.queue_settled_save(live))
	assert(await manager.flush_queued_saves())
	paused=false
	var restored:=Codec.read_dictionary(path)
	assert(restored.faceit_players[0]==JSON.parse_string(JSON.stringify(expected,"",true,true)))
	assert(restored.npc_generations.retired.old==original.faceit_players[0])
	assert(not Codec.read_identity_receipt(path).is_empty())
	assert(await manager.open_slot_for_load(1))
	assert(Pages.packed(manager._prepared_load.data.faceit_players[0].development))
	manager.free()
	for f in DirAccess.get_files_at(dir): DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)
	print("PASS NPC archive, day lookup, corrections, snapshots, autosave, exit, slot read and invalid pages")
	quit()
