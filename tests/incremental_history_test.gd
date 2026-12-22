extends SceneTree
# Fixed histories only. The uncached script table remains the byte oracle.
const Rows=preload("res://scripts/career_row_codec.gd")
const Growth=preload("res://scripts/player_attributes.gd")
const Manager=preload("res://scripts/save_manager.gd")
const History=preload("res://scripts/profile_history_snapshot.gd")
const Writer=preload("res://scripts/career_checkpoint_stream.gd")
const Codec=preload("res://scripts/career_save_codec.gd")
const Daily=preload("res://scripts/mode_daily_stats.gd")

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var p:={"id":"npc_test","skill":60.0,"day":1}
	var data:=Growth.ensure(p,"npc_test")
	for day in range(1,81):
		if day%7==0: data.attributes.aim+=0.0123456789
		Growth.record_history(p,day)
	var rows: Array=data.history_v1
	var native:=ClassDB.class_exists(&"NRNativeCoreV1") and ClassDB.class_has_method(&"NRNativeCoreV1",&"history_changes_v1")
	if native:
		assert(ClassDB.class_call_static(&"NRNativeCoreV1",&"frozen_history_v1",rows))
		var mixed:=rows.duplicate()
		mixed[12]={"day":13,"maps":{"x":1}}
		assert(not ClassDB.class_call_static(&"NRNativeCoreV1",&"frozen_history_v1",mixed))
		var detached:=History._copy_rows(mixed)
		mixed[12].maps.x=2
		assert(detached[12].maps.x==1)
		assert(Rows._native_columns(rows,rows[0].keys())==Rows._table(rows,false))
		assert(Rows._native_columns([{}],["bad"]).is_empty())
	var prior:=Rows.GrowthIndex.new()
	for change in [0,0,81,81,76,15,82]:
		if change>0:
			data.attributes.aim+=0.123456789
			Growth.record_history(p,change)
		var fresh:=Rows.GrowthIndex.new()
		var actual:=Rows.encode(Rows.PLAYERS,p,prior,fresh)
		var wire: Array=JSON.parse_string(actual)
		assert(not fresh.samples.is_empty())
		assert(JSON.stringify(fresh.table,"",true,true)==JSON.stringify(Rows._table(rows,false),"",true,true))
		assert(Rows.restore(Rows.PLAYERS,[wire]))
		assert(wire[0]==JSON.parse_string(JSON.stringify(p,"",true,true)))
		prior=fresh
	print("CHECK growth append, repeat and corrections native=",native)
	var c:={"player_name":"QA","elo":650,"day":82,"faceit_players":[p],"identity_knowledge_v1":{},"cybershoke":{}}
	for i in range(255): c.faceit_players.append({"id":"npc_%d"%i})
	c[&"world_seed"]="seed"
	assert(not Writer.eligible(c) and Writer.compact_tables(Writer.string_root(c)))
	var save:=Manager.new()
	root.add_child(save)
	var path:="user://incremental_%d.json"%Time.get_ticks_usec()
	save.save_path=path
	for step in range(4):
		if step!=1: Daily.dm(c.cybershoke,p.id,81,"AK-47",[5,4,3],15)
		if step==2:
			data.attributes.aim+=0.25
			Growth.record_history(p,74)
		c[&"revision"]=step
		var expected: Dictionary=JSON.parse_string(JSON.stringify(c,"",true,true))
		assert(save.queue_autosave(c))
		assert(save._finish_autosave(true))
		if step>0 and not save._periodic_roster.previous.is_empty():
			assert(save._periodic_roster.reused==(255 if step==2 else 256))
			print("CHECK reused profiles ",save._periodic_roster.reused)
		assert(FileAccess.open(path,FileAccess.READ).get_buffer(4).get_string_from_ascii()=="NRZ3")
		assert(Codec.read_dictionary(path)==expected)
		assert(not FileAccess.file_exists(path+".bak"))
		var restore:=History.Restore.new()
		var loaded:=Codec.read_dictionary_with_file_digest(path,Callable(),Callable(),restore.submit)
		restore.finish(loaded.data)
		assert(loaded.data==expected)
		var h: Array=loaded.data.faceit_players[0].development.history_v1
		assert(h[0].is_read_only() and h[0].maps.is_read_only() and is_same(h[0].maps,h[1].maps))
		print("CHECK checkpoint ",step)
	save.release_runtime_prehistory(c)
	assert(save._periodic_roster.previous.is_empty())
	save.free()
	for suffix in ["",".bak",".archive-index.json",".size-report.json",".launcher-profile.json"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	print("PASS incremental history storage")
	quit()
