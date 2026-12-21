extends SceneTree
const Manager=preload("res://scripts/save_manager.gd")
const Writer=preload("res://scripts/career_checkpoint_stream.gd")
const Codec=preload("res://scripts/career_save_codec.gd")
const Index=preload("res://scripts/career_checkpoint_index.gd")
const Cold=preload("res://scripts/cold_match_archive.gd")
const Attributes=preload("res://scripts/player_attributes.gd")
const Form=preload("res://scripts/player_form.gd")
const Snapshot=preload("res://scripts/profile_history_snapshot.gd")

func _initialize() -> void:
	_run.call_deferred()

func _isolation(manager: Node) -> bool:
	var p:={"id":"npc_0001","skill":56.0}
	var data:=Attributes.ensure(p)
	Attributes.record_history(p,3)
	Form.npc_sleep(p,2)
	var legacy:={"day":0,"future":[{"score":1}]}
	legacy.make_read_only()
	p.condition.history.append(legacy)
	var career:={"faceit_players":[p],"npc_generations":{"retired":{"old":p},"news":[{"text":"x"}]}}
	var frozen: Dictionary=manager._career_snapshot(career)
	var before:=JSON.stringify(frozen,"",true,true)
	var copy: Dictionary=frozen.faceit_players[0]
	assert(not is_same(data.history_v1,copy.development.history_v1))
	assert(is_same(data.history_v1[0],copy.development.history_v1[0]))
	assert(is_same(p.condition.history[0],copy.condition.history[0]))
	assert(is_same(data.history_v1[0].maps,data.history_v1[1].maps))
	assert(not is_same(p.condition.history[1].future,copy.condition.history[1].future))
	assert(is_same(data.history_v1[0],frozen.npc_generations.retired.old.development.history_v1[0]))
	var view:=Attributes.history_at(data,1)
	view.maps.MIRAGE=99.0
	data.attributes.aim+=1.0
	Attributes.record_history(p,3)
	Attributes.record_history(p,2)
	Form.npc_sleep(p,3)
	legacy.future[0].score=2
	career.npc_generations.news[0].text="y"
	assert(data.history_v1.size()==3 and data.history_v1[1].day==2)
	assert(copy.development.history_v1.size()==2)
	assert(JSON.stringify(frozen,"",true,true)==before)
	var loaded: Dictionary=JSON.parse_string(before)
	Snapshot.Restore.new().finish(loaded)
	assert(loaded==JSON.parse_string(before))
	assert(loaded.faceit_players[0].development.history_v1[0].maps.is_read_only())
	assert(not loaded.faceit_players[0].condition.history[1].is_read_only())
	assert(not is_same(loaded.faceit_players[0].development.history_v1[0],loaded.npc_generations.retired.old.development.history_v1[0]))
	print("HISTORY_ISOLATION live, retired, late changes, form and unknown rows OK")

	return true

func _index(path: String) -> bool:
	var pages:={}
	var ids:={}
	for page in 128:
		var records:={}
		var name:="archive_%06d"%page
		for i in 32:
			var id:=str(page*32+i)
			ids[id]=name
			records[id]={"card":{"id":id}}
		pages[name]={"records":records}
	var career:={"profile_match_archive":{Cold.FIELD:{"version":1,"index":ids,"pages":pages}}}
	var report:=Writer.new().write_checkpoint(path,career)
	assert(Codec.verify_digest(path,report.digest))
	assert(Index.publish(path,career,report))
	var raw:=FileAccess.get_file_as_bytes(path+Index.SUFFIX)
	var envelope: Dictionary=JSON.parse_string(raw.get_string_from_utf8())
	assert(Index.read_card(path,"4095")=={"id":"4095"})
	if OS.get_environment(Index.PACKED_INDEX_ENV)!="0":
		assert(envelope.version==Index.PACKED_VERSION and raw.size()<=envelope.bytes*0.875)
		print("HISTORY_INDEX matches=",ids.size()," before_bytes=",envelope.bytes," after_bytes=",raw.size())
		envelope.sha256="0".repeat(64)
		var broken:=FileAccess.open(path+Index.SUFFIX,FileAccess.WRITE)
		broken.store_string(JSON.stringify(envelope))
		broken.close()
		assert(Index.read_card(path,"4095").is_empty())
		assert(Codec.read_dictionary(path)==JSON.parse_string(JSON.stringify(career,"",true,true)))

	return true

func _run() -> void:
	var manager:=Manager.new()
	root.add_child(manager)
	assert(_isolation(manager))
	var dir:=ProjectSettings.globalize_path("user://qa_history_%d"%Time.get_ticks_usec())
	assert(DirAccess.make_dir_recursive_absolute(dir)==OK)
	var path:=dir.path_join("save.json")
	manager.save_path=path
	var career:={"player_name":"Тест","elo":900,"faceit_players":[],"identity_knowledge_v1":{}}
	for i in 128: career.faceit_players.append({"id":"npc_%04d"%i})
	for count in [0,1,127]:
		while career.identity_knowledge_v1.size()<count:
			career.identity_knowledge_v1[str(career.identity_knowledge_v1.size())]={"key":"значение"}
		assert(Writer.compact_tables(career))
		var expected: Dictionary=JSON.parse_string(JSON.stringify(career))
		assert(manager.queue_autosave(career))
		career.faceit_players[0].id="changed"
		assert(await manager.flush_queued_saves())
		assert(Codec.read_dictionary(path)==expected)
		career.faceit_players[0].id="npc_0000"
		paused=true
		assert(await manager.queue_settled_save(career))
		assert(await manager.flush_queued_saves())
		paused=false
		assert(Codec.read_dictionary(path)==expected)
		print("HISTORY_ISOLATION autosave and exit observers=",count)
	assert(_index(dir.path_join("archive.json")))
	manager.free()
	for file in DirAccess.get_files_at(dir): DirAccess.remove_absolute(dir.path_join(file))
	DirAccess.remove_absolute(dir)
	print("PASS HISTORY_ISOLATION")
	quit()
